class_name Gameplay
extends Node3D
## Raiz de uma partida: mapa, câmera, HUD, jogador e o modo (Carreira, Sandbox
## ou livre). Cria e remove os atores; as regras ficam no GameMode.

const HUD_SCENE := "res://src/ui/hud/hud.tscn"
const MODE_SCRIPTS := {
	Game.Mode.CAREER: "res://src/career/career_mode.gd",
	Game.Mode.SANDBOX: "res://src/sandbox/sandbox_mode.gd",
	Game.Mode.FREE: "res://src/core/game_mode.gd",
}

signal restarted()

var map: GameMap
var camera: CameraRig
var player: Actor
var vehicle: Vehicle
var mode: GameMode
var hud: Control
## Quem recebe a entrada agora: Actor, Vehicle ou null (câmera livre).
var control_target: Node3D
var is_ready := false

## Tudo que é criado durante a partida fica aqui.
var world: Node3D


func _enter_tree() -> void:
	Game.gameplay = self


func _exit_tree() -> void:
	if Game.gameplay == self:
		Game.gameplay = null


func _ready() -> void:
	var def := Catalog.get_def("maps", Game.session.get("map", ""))
	map = (load(def.scene) as PackedScene).instantiate()
	add_child(map)
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	camera = CameraRig.new()
	camera.name = "CameraRig"
	add_child(camera)
	mode = (load(MODE_SCRIPTS[Game.mode]) as GDScript).new()
	mode.name = "Mode"
	mode.game = self
	add_child(mode)
	ScoreSystem.attach(self)
	if ResourceLoader.exists(HUD_SCENE):
		hud = (load(HUD_SCENE) as PackedScene).instantiate()
		add_child(hud)
		if hud.has_method("bind"):
			hud.call("bind", self)
	# O espaço físico só responde a consultas depois do primeiro passo.
	await get_tree().physics_frame
	await get_tree().physics_frame
	mode.begin()
	is_ready = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		Game.set_paused(true)
	elif event.is_action_pressed("restart"):
		restart()
	elif event.is_action_pressed("camera_switch"):
		camera.next_view()


# --- Criação ------------------------------------------------------------------

func spawn_player(xf: Transform3D) -> Actor:
	if is_instance_valid(player):
		player.queue_free()
	player = spawn_actor(xf, Profile.data.look)
	player.is_player = true
	set_control_target(player)
	return player


func spawn_actor(xf: Transform3D, look := {}) -> Actor:
	var actor := Actor.create()
	actor.position = xf.origin     # antes da árvore: não passa um quadro na origem
	world.add_child(actor)
	actor.teleport(xf)
	actor.apply_look(look)
	return actor


## Veículo principal da partida (o do jogador).
func spawn_player_vehicle(id: String, xf: Transform3D) -> Vehicle:
	if is_instance_valid(vehicle):
		vehicle.queue_free()
	vehicle = spawn_vehicle(id, xf, Profile.vehicle_setup(id))
	return vehicle


func spawn_vehicle(id: String, xf: Transform3D, setup := {}) -> Vehicle:
	var v := Vehicle.create(id, setup)
	v.transform = xf
	world.add_child(v)
	v.teleport(xf)
	return v


func spawn_prop(id: String, xf: Transform3D) -> Prop:
	var p := PropFactory.create(id)
	if p:
		p.transform = xf
		world.add_child(p)
		p.teleport(xf)
	return p


# --- Controle -----------------------------------------------------------------

func set_control_target(target: Node3D) -> void:
	control_target = target
	camera.set_target(target)
	Events.control_target_changed.emit(target)


func restart() -> void:
	Engine.time_scale = 1.0
	Controls.release_all()
	mode.restart()
	restarted.emit()
