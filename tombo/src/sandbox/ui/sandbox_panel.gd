class_name SandboxPanel
extends Control
## Interface do Sandbox, encaixada no HUD por `make_hud_panel()`. Junta a barra,
## os botões da ferramenta, o painel do selecionado e as gavetas.

const HINT_TIME := 3.5

var mode: SandboxMode

var _tools := Control.new()         # some ao dirigir e com gaveta aberta
var _corner := Control.new()        # some só com gaveta aberta
var _fly: SandboxButton
var _undo: SandboxButton
var _scenes: SandboxButton
var _hint: Label
var _hint_tween: Tween
var _drawer: SandboxDrawer


func setup(m: SandboxMode) -> void:
	mode = m


func _ready() -> void:
	# A raiz cobre a tela toda: o toque tem que passar para joystick e câmera.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	for layer: Control in [_tools, _corner]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inspector := SandboxInspector.new()
	inspector.poses_requested.connect(open_poses)
	for part: Control in [SandboxReticle.new(), SandboxToolbar.new(), SandboxActionPad.new(), inspector]:
		part.set("mode", mode)
		_tools.add_child(part)
	_build_corner()
	_build_hint()
	mode.tool_changed.connect(_on_tool)
	mode.control_changed.connect(_refresh)
	mode.touched.connect(_refresh)
	mode.undo.changed.connect(_refresh)
	mode.catalog_requested.connect(open_catalog)
	_refresh()


## Quatro botões na borda esquerda, acima do joystick.
func _build_corner() -> void:
	_undo = _corner_button(0, 0, "undo", "Desfazer", mode.undo_last)
	_fly = _corner_button(1, 0, "fly", "Voar", func() -> void: mode.set_flying(not mode.is_flying()))
	_scenes = _corner_button(0, 1, "scenes", "Cenas", open_scenes)
	_corner_button(1, 1, "world", "Mundo", open_world)


func _corner_button(column: int, line: int, icon: String, text: String, run: Callable) -> SandboxButton:
	var b := SandboxButton.create(icon, text, Vector2(72, 72))
	b.position = Vector2(16 + column * 80, 208 + line * 80)
	b.pressed.connect(func() -> void:
		Sfx.ui()
		run.call())
	_corner.add_child(b)
	return b


func _build_hint() -> void:
	_hint = UiKit.label("", 20, UiKit.PAPER)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color(UiKit.INK, 0.8))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tools.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_left = -300
	_hint.offset_right = 300
	_hint.offset_top = 148
	_on_tool(mode.tool)


func _on_tool(tool: SandboxTool) -> void:
	_hint.text = tool.hint
	# A paleta ocupa a linha da dica.
	_hint.offset_top = 200 if tool.id == "paint" else 148
	if _hint_tween:
		_hint_tween.kill()
	_hint.modulate.a = 1.0
	_hint_tween = create_tween()
	_hint_tween.tween_interval(HINT_TIME)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.4)


func _refresh() -> void:
	_tools.visible = mode.tools_active()
	_corner.visible = _drawer == null
	_fly.set_state("Voar", "", mode.is_flying())
	_undo.disabled = mode.undo.size() == 0
	_undo.queue_redraw()
	_scenes.set_state("Cenas*" if mode.scene.dirty else "Cenas")


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("sandbox_menu"):
		if _drawer:
			_drawer.close()
		else:
			open_catalog()


# --- Gavetas ------------------------------------------------------------------------

func open_catalog() -> void:
	_open(SandboxCatalog)


func open_scenes() -> void:
	_open(SandboxScenes)


func open_world() -> void:
	_open(SandboxWorldMenu)


func open_poses(actor: Actor) -> void:
	_open(SandboxPoses, actor)


func _open(kind: GDScript, actor: Actor = null) -> void:
	if _drawer:
		return
	mode.tool.cancel()
	var d: SandboxDrawer = kind.new()
	if d is SandboxPoses:
		(d as SandboxPoses).actor = actor
	_drawer = d
	d.mode = mode
	d.closed.connect(_on_closed)
	mode.menu_open = true
	_show_pads(false)
	add_child(d)
	_refresh()


func _on_closed() -> void:
	_drawer = null
	mode.menu_open = false
	_show_pads(true)
	_refresh()


## O HUD esconde joystick e botões enquanto a gaveta está aberta.
func _show_pads(on: bool) -> void:
	var hud := mode.game.hud if mode.game else null
	if is_instance_valid(hud) and hud.has_method("set_pads_visible"):
		hud.call("set_pads_visible", on)


func _exit_tree() -> void:
	if mode:
		mode.menu_open = false
