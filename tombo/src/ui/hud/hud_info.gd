class_name HudInfo
extends Control
## Tudo que o HUD informa: corpo ou veículo e pontos no alto à esquerda, avisos
## no meio, pontuação avulsa à direita, velocímetro embaixo, botões de sistema.

var game: Gameplay
var left: BoxContainer          ## Corpo, veículo, pontos e objetivos; some sob uma gaveta.

var _doll: BodyDoll
var _car: VehiclePanel
var _score: ScorePanel
var _objectives: ObjectivesPanel
var _feed: ScoreFeed
var _speed: Speedometer
var _hint: HintPill
var _clock: Label
var _fps: Label
var _target: Node3D
var _prompt := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	left = UiKit.box(true, 10)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	var top := UiKit.box(false, 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(top)
	_doll = BodyDoll.new()
	top.add_child(_doll)
	_car = VehiclePanel.new()
	top.add_child(_car)
	_score = ScorePanel.new()
	top.add_child(_score)
	_objectives = ObjectivesPanel.new()
	left.add_child(_objectives)
	_system_buttons()
	_feed = ScoreFeed.new()
	_feed.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_feed.offset_left = -400
	_feed.offset_top = 84
	add_child(_feed)
	_clock = _center_label(34, 0.0)
	_clock.visible = false
	add_child(Toasts.new())
	_speed = Speedometer.new()
	_speed.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_speed.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_speed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_speed.visible = false
	add_child(_speed)
	_hint = HintPill.new()
	add_child(_hint)


func _center_label(px: int, top: float) -> Label:
	var l := UiKit.label("", px, UiKit.PAPER, true)
	l.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	l.offset_left = -100
	l.offset_right = 100
	l.offset_top = top
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(l)
	add_child(l)
	return l


## Contorno escuro: o texto do HUD precisa ler sobre céu claro e asfalto.
static func outline(l: Label, width := 7) -> void:
	l.add_theme_color_override("font_outline_color", Color(UiKit.INK, 0.82))
	l.add_theme_constant_override("outline_size", width)


func _system_buttons() -> void:
	var row := UiKit.box(false, 8)
	row.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_fps = UiKit.label("", UiKit.T_NOTE, UiKit.PAPER)
	outline(_fps, 6)
	row.add_child(_fps)
	_system(row, "camera", "Trocar câmera", func() -> void: game.camera.next_view())
	_system(row, "reiniciar", "Reiniciar", func() -> void: game.restart())
	_system(row, "pausa", "Pausar", func() -> void: Game.set_paused(true))


func _system(row: Control, icon_name: String, hint: String, what: Callable) -> void:
	var b := UiKit.icon_button(icon_name, hint, "", 68)
	# Sem foco: o botão A do controle é pulo, não pode apertar isto.
	b.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover"]:
		var box: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		box.bg_color = Color(UiKit.INK, 0.62)
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(what)
	row.add_child(b)


func bind(gameplay: Gameplay) -> void:
	game = gameplay
	_score.setup(Game.mode)
	_objectives.clear()
	gameplay.restarted.connect(func() -> void: _doll.reset())


func set_target(target: Node3D) -> void:
	_target = target
	_car.visible = target is Vehicle
	_speed.visible = target is Vehicle
	_doll.visible = target != null
	_car.follow(target as Vehicle)
	_speed.vehicle = target as Vehicle
	if target is Actor:
		_doll.load_from(target)


func set_prompt(text: String) -> void:
	_prompt = text


func slow_tick(fallen: bool) -> void:
	_fps.visible = Settings.get_value("gfx/show_fps")
	if _fps.visible:
		_fps.text = "%d qps" % Engine.get_frames_per_second()
	_update_clock()
	_update_hint(fallen)


func _update_clock() -> void:
	var left := 0.0
	if game.mode.has_method("time_left"):
		left = game.mode.call("time_left")
	_clock.visible = left > 0.0
	if _clock.visible:
		var s := ceili(left)
		_clock.text = "%d:%02d" % [s / 60, s % 60]
		_clock.add_theme_color_override("font_color", UiKit.RED if s <= 10 else UiKit.PAPER)


func _update_hint(fallen: bool) -> void:
	var pad := Controls.using_gamepad
	if fallen:
		var body: Variant = game.player.get("ragdoll")
		if body and body.has_method("can_recover") and body.can_recover():
			_hint.show_hint("A" if pad else "", "Levantar" if pad else "Toque no botão de levantar")
			return
	elif is_instance_valid(_target) and _target is Vehicle:
		var v := _target as Vehicle
		if v.global_basis.y.y < 0.35 and v.speed_kmh() < 8.0:
			_hint.show_action("desvirar", "Desvirar", v.flip_upright)
			return
	elif pad and not _prompt.is_empty():
		_hint.show_hint("X", _prompt)
		return
	_hint.hide()
