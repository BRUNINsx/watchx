class_name SandboxMode
extends GameMode
## Entrada do Sandbox: monta os sistemas, lê os comandos de ferramenta e troca
## entre a pé, dirigindo e câmera livre. As regras de cada coisa ficam nos
## arquivos de core/ e tools/.

signal tool_changed(tool: SandboxTool)
## A pé, dirigindo ou voando mudou.
signal control_changed()
## Algo mudou na cena (contagem, estado, salvamento).
signal touched()
signal catalog_requested()

const PANEL := preload("res://src/sandbox/ui/sandbox_panel.gd")

## Grupos da barra: cada botão abre as ferramentas dele.
const GROUPS := [
	{"id": "gun", "label": "Mão", "tools": ["gun"]},
	{"id": "spawn", "label": "Criar", "tools": ["spawn"]},
	{"id": "select", "label": "Marcar", "tools": ["select"]},
	{"id": "move", "label": "Mover", "tools": ["move", "rotate", "scale"]},
	{"id": "duplicate", "label": "Editar", "tools": ["duplicate", "paint", "delete"]},
	{"id": "freeze", "label": "Estado", "tools": ["freeze", "physics", "collision"]},
	{"id": "weld", "label": "Ligar", "tools": ["weld", "rope", "elastic", "hinge", "axle"]},
	{"id": "impulse", "label": "Força", "tools": ["impulse", "explode", "pistol"]},
]

## Ações extras de quem joga com teclado, mouse ou controle.
const EXTRA_ACTIONS := {
	"tool_throw": [KEY_N, JOY_BUTTON_RIGHT_STICK, MOUSE_BUTTON_NONE],
	"tool_far": [KEY_PAGEUP, JOY_BUTTON_INVALID, MOUSE_BUTTON_WHEEL_UP],
	"tool_near": [KEY_PAGEDOWN, JOY_BUTTON_INVALID, MOUSE_BUTTON_WHEEL_DOWN],
}

var world := SandboxWorld.new()
var links := SandboxLinks.new()
var gun := PhysicsGun.new()
var models := SandboxModels.new()
var undo := SandboxUndo.new()
var aim := SandboxAim.new()
var physics := SandboxPhysics.new()
var selection := SandboxSelection.new()
var commands := SandboxCommands.new()
var scene := SandboxScene.new()

var tool: SandboxTool
var tools: Dictionary = {}       # id -> SandboxTool
## Tempo real de jogo, sem o efeito da câmera lenta.
var clock := 0.0
## Uma gaveta está aberta: os botões de ferramenta ficam surdos.
var menu_open := false

var _highlight := SandboxHighlight.new()
var _flying := false
var _resume: Node3D
var _wheel := 0.0


func _ready() -> void:
	# Antes da câmera: ao girar um objeto, o gesto de olhar é dele.
	process_priority = -50
	_add_actions()
	aim.setup(game)
	physics.setup(game)
	world.game = game
	links.world = world
	undo.world = world
	undo.links = links
	selection.world = world
	gun.links = links
	models.world = world
	commands.mode = self
	scene.mode = self
	for n: Node in [world, links, gun, models]:
		add_child(n)
	var beam := GunBeam.new()
	add_child(beam)
	beam.setup(gun, game)
	world.removing.connect(links.remove_of)
	world.changed.connect(selection.prune, CONNECT_DEFERRED)
	Events.control_target_changed.connect(_on_control_target)
	_make_tools()
	select_tool("gun")


func _make_tools() -> void:
	var list: Array[SandboxTool] = [ToolGun.new(), ToolSpawn.new(), ToolSelect.new(), ToolMove.new(), ToolRotate.new(),
		ToolScale.new(), ToolDuplicate.new(), ToolPaint.new(), ToolDelete.new(), ToolFreeze.new(), ToolPhysics.new(),
		ToolCollision.new(), ToolImpulse.new(), ToolExplode.new(), ToolPistol.new()]
	for type: String in SandboxLink.TYPES:
		list.append(ToolLink.new(type))
	for t: SandboxTool in list:
		t.mode = self
		tools[t.id] = t
	(tools["gun"] as ToolGun).gun = gun


func _exit_tree() -> void:
	scene.close()
	physics.reset()
	SandboxPaint.clear_cache()
	# As ferramentas apontam para o modo e vice-versa: solta o ciclo.
	for t: SandboxTool in tools.values():
		t.mode = null
	tools.clear()


# --- Partida ----------------------------------------------------------------------

func begin() -> void:
	var wanted := String(Game.session.get("scene_slot", ""))
	if not wanted.is_empty() and scene.open(wanted):
		return
	take_player(null)
	var id := String(Game.session.get("vehicle", ""))
	if Catalog.has("vehicles", id):
		world.spawn("vehicle", id, game.map.get_spawn(&"vehicle"), {"setup": Profile.vehicle_setup(id)})
	scene.dirty = false


## Reiniciar não apaga a criação: devolve o jogador ao começo e o mundo ao normal.
func restart() -> void:
	tool.cancel()
	physics.reset()
	set_flying(false)
	if is_instance_valid(game.player):
		SandboxActors.stand_at(game.player, game.map.get_spawn(&"player"))


func make_hud_panel() -> Control:
	var panel: Control = PANEL.new()
	panel.call("setup", self)
	return panel


## Passa o jogador para `a`; null cria um no ponto de partida do mapa.
func take_player(a: Actor) -> void:
	if a == null:
		a = game.spawn_player(game.map.get_spawn(&"player"))
		a.set_meta(SandboxActors.LOOK, (Profile.data.look as Dictionary).duplicate(true))
		world.adopt(a)
	elif is_instance_valid(game.player):
		game.player.is_player = false
		NpcBrain.attach(game.player)          # o corpo deixado para trás ganha vida própria
	a.is_player = true
	game.player = a
	_flying = false
	game.camera.free_fly = false
	game.set_control_target(a.vehicle if a.vehicle else a as Node3D)


# --- Controle ---------------------------------------------------------------------

func is_flying() -> bool:
	return _flying


func is_driving() -> bool:
	return is_instance_valid(game.control_target) and game.control_target is Vehicle


func set_flying(on: bool, at: Variant = null) -> void:
	if on == _flying:
		return
	_flying = on
	if on:
		_resume = game.control_target
		game.set_control_target(null)
		game.camera.free_fly = true
		if at is Transform3D:
			if game.camera.has_method("set_view"):
				game.camera.call("set_view", at)
			else:
				game.camera.global_transform = at
	else:
		game.camera.free_fly = false
		game.set_control_target(_resume if is_instance_valid(_resume) and _resume.is_inside_tree() else game.player as Node3D)
	control_changed.emit()


func _on_control_target(target: Node3D) -> void:
	# Quem assume o controle por outro caminho (entrar num carro) encerra o voo.
	if target and _flying:
		_flying = false
		game.camera.free_fly = false
	if is_driving() and tool:
		tool.cancel()
	control_changed.emit()


# --- Ferramentas --------------------------------------------------------------------

func select_tool(id: String) -> void:
	if not tools.has(id) or (tool and tool.id == id):
		return
	if tool:
		tool.exit()
	tool = tools[id]
	tool.enter()
	tool_changed.emit(tool)


## Item escolhido no catálogo: troca para a ferramenta de criar com ele na mira.
func choose_item(item: Dictionary) -> void:
	(tools["spawn"] as ToolSpawn).set_item(item)
	select_tool("spawn")


func tools_active() -> bool:
	return not menu_open and not is_driving()


func undo_last() -> void:
	tool.cancel()
	var label := undo.undo()
	Events.toast.emit("Desfeito: %s" % label.to_lower() if not label.is_empty() else "Nada para desfazer")
	if not label.is_empty():
		Sfx.ui("undo")
		touch()


## A cena mudou: o próximo salvamento automático vale a pena.
func touch() -> void:
	scene.dirty = true
	touched.emit()


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	clock += real
	scene.tick(real)
	if not tools_active():
		return
	if Input.is_action_just_pressed("tool_primary"):
		tool.primary_pressed()
	if Input.is_action_just_released("tool_primary"):
		tool.primary_released()
	if Input.is_action_just_pressed("tool_secondary"):
		tool.secondary_pressed()
	if Input.is_action_just_released("tool_secondary"):
		tool.secondary_released()
	if Input.is_action_just_pressed("tool_throw") and tool is ToolGun:
		tool.action("throw", true)
	if Input.is_action_just_pressed("undo"):
		undo_last()
	if tool.wants_look():
		tool.look(Controls.consume_look())


func _unhandled_input(event: InputEvent) -> void:
	# A roda do mouse aperta e solta no mesmo instante: vira um pulso.
	if event is InputEventMouseButton and event.pressed:
		_wheel += float(event.is_action("tool_far")) - float(event.is_action("tool_near"))


## Aproximar/afastar por teclas, roda do mouse ou gatilhos (a pé, sem uso).
func reel_input() -> float:
	var out := Input.get_axis("tool_near", "tool_far")
	if Controls.using_gamepad and not is_driving():
		out += Input.get_action_strength("veh_accel") - Input.get_action_strength("veh_brake")
	out += clampf(_wheel, -3.0, 3.0) * 4.0
	_wheel = 0.0
	return out


func _physics_process(delta: float) -> void:
	aim.update(tool.aim_skip())
	if tools_active():
		tool.tick(delta)
	_highlight.set_hover(aim.entity if tools_active() else null)
	var marks := {}
	for e: Node3D in selection.items():
		marks[e] = SandboxHighlight.Role.SELECTED
	marks.merge(tool.marks(), true)
	_highlight.set_marks(marks)


## Tira tudo que foi criado e devolve o mapa ao original.
func clear_all() -> void:
	tool.cancel()
	selection.clear()
	_highlight.clear()
	undo.clear()
	links.clear()
	world.clear()
	physics.reset()
	game.map.reset()


func _add_actions() -> void:
	for action: String in EXTRA_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var key := InputEventKey.new()
		key.physical_keycode = EXTRA_ACTIONS[action][0]
		InputMap.action_add_event(action, key)
		if EXTRA_ACTIONS[action][1] != JOY_BUTTON_INVALID:
			var pad := InputEventJoypadButton.new()
			pad.button_index = EXTRA_ACTIONS[action][1]
			pad.device = -1
			InputMap.action_add_event(action, pad)
		if EXTRA_ACTIONS[action][2] != MOUSE_BUTTON_NONE:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = EXTRA_ACTIONS[action][2]
			InputMap.action_add_event(action, wheel)
