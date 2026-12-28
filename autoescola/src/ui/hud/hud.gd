class_name Hud
extends CanvasLayer
## Interface da direção. Junta as peças e decide o que aparece: cada peça cuida do
## próprio desenho. Na prova oficial somem mapa, limite, pontos, marcador e dicas.

var session: Session
var deck: TouchDeck
var cabin_panel: CabinPanel
var notices: Notices
var dash := Dash.new()
var map: MiniMap
var overlay := HudOverlay.new()
var palette: SandboxPalette
var _frame := ScreenFrame.make(Vector2(8, 8))
var _tools := Ui.row(8)
var _park: Button
var _fps := Ui.label("", 18, Ui.WHITE)
var _pause: PauseMenu
var _vehicle: SimVehicle
var _box: Placard


func setup(s: Session) -> void:
	session = s
	_vehicle = s.vehicle
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.emulate_mouse_from_touch = false       # Vários dedos: cada um é um toque.
	_wear_garage()
	add_child(overlay)
	overlay.session = s
	add_child(_frame)
	_frame.theme = PlateTheme.shared()
	deck = TouchDeck.new()
	_frame.add_child(deck)
	deck.setup(s)
	dash.session = s
	_frame.add_child(dash)
	if not official():
		map = MiniMap.new()
		_frame.add_child(map)
		map.setup(s)
		map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	notices = Notices.new()
	_frame.add_child(notices)
	notices.setup(s)
	cabin_panel = CabinPanel.new()
	_frame.add_child(cabin_panel)
	cabin_panel.setup(s)
	_build_tools()
	s.mode.dialog.connect(_on_dialog)
	Settings.changed.connect(_on_setting)
	Controls.device_changed.connect(_on_device)
	_on_device(Controls.using_gamepad)
	if s.config.has("hour"):
		Climate.set_state(float(s.config.hour), Climate.rain, Climate.fog)


func official() -> bool:
	return session.config.kind == "exame"


## O veículo sai como foi arrumado na garagem.
func _wear_garage() -> void:
	var look := Student.garage(_vehicle.spec.get("id", ""))
	for n: Node in _vehicle.find_children("*", "VehicleVisual", true, false) if not look.is_empty() else []:
		(n as VehicleVisual).set_look(look)


func _build_tools() -> void:
	_frame.add_child(_tools)
	var pause := Ui.icon_button("pausa", "Pausar", "night")
	pause.pressed.connect(open_pause)
	var cam := Ui.icon_button("camera", "Trocar a câmera", "night")
	cam.pressed.connect(func() -> void: session.camera.next_view())
	_park = Ui.icon_button("estacionar", "Câmera de estacionar ou de ré", "night")
	_park.pressed.connect(_park_view)
	for b: Button in [pause, cam, _park]:
		b.focus_mode = Control.FOCUS_NONE      # No controle, estes comandos têm botão próprio.
		_tools.add_child(b)
	var box: Sandbox = session.mode.get("sandbox")
	if box:
		var open := Ui.icon_button("cone", "Montar exercício", "work")
		open.focus_mode = Control.FOCUS_NONE
		_tools.add_child(open)
		palette = SandboxPalette.make(box)
		palette.position = Vector2(0, 96)
		palette.hide()
		_frame.add_child(palette)
		open.pressed.connect(func() -> void: palette.visible = not palette.visible)
	_fps.position = Vector2(4, 94)
	_frame.add_child(_fps)


func _exit_tree() -> void:
	Input.emulate_mouse_from_touch = true


# --- A cada quadro ------------------------------------------------------------------

func _process(delta: float) -> void:
	if session == null or not is_instance_valid(session.vehicle):
		return
	if session.vehicle != _vehicle:
		_vehicle = session.vehicle
		_wear_garage()
		deck.rebuild()
	if get_tree().paused:
		return
	var v := _vehicle
	var state := session.mode.hud_state()
	var still := v.speed_kmh < 1.0
	var focused := not session.cabin.focused.is_empty()
	deck.show_driving(not (focused and still))
	deck.update(delta)
	dash.visible = not (focused and still)
	_place_dash()
	dash.limit = _limit()
	dash.sync(v)
	cabin_panel.update(delta)
	notices.update(delta, state, cabin_panel.pending or focused)
	overlay.marker = state.get("marker") if state.get("coach", false) else null
	if map:
		map.guide = _guide()
		map.visible = not cabin_panel.pending and not focused and not notices.busy_corner() and (palette == null or not palette.visible)
	_park.visible = not official() and v.speed_kmh < 15.0 and v.engine_on
	_show_fps()


func _place_dash() -> void:
	dash.line = session.camera.view == &"first"
	if dash.line:
		dash.scale = Vector2.ONE
		dash.position = Vector2(_tools.size.x + 14.0, 17.0)
	else:
		dash.scale = Vector2.ONE * 0.8
		dash.position = Vector2(_frame.size.x * 0.5 - Dash.SIZE.x * 0.4, _frame.size.y - 66.0 - Dash.SIZE.y * 0.8)


func _limit() -> int:
	if official() or session.law.lane == null:
		return 0
	return int(session.net.limit_at(session.law.lane, session.vehicle.global_position))


## Quem orienta o trajeto: o próprio modo (simulado) ou o passo da aula.
func _guide() -> RouteGuide:
	var g: Variant = session.mode.get("guide")
	if g == null:
		var goal: Variant = session.mode.get("goal")
		if goal is Object and is_instance_valid(goal):
			g = goal.get("guide")
	return g if g is RouteGuide and not g.path.is_empty() else null


func _show_fps() -> void:
	_fps.visible = Settings.get_value("gfx/show_fps")
	if _fps.visible and Engine.get_process_frames() % 20 == 0:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


## Em ré, a vista de trás; andando devagar para a frente, a de cima.
func _park_view() -> void:
	var cam := session.camera
	if cam.view in [&"parking", &"rear"]:
		cam.set_view(&"first")
	else:
		var back := _vehicle.gear < 0 or _vehicle.selector == &"R" and _vehicle.has_selector()
		cam.set_view(&"rear" if back else &"parking")


# --- Caixas -------------------------------------------------------------------------

func _on_dialog(box: Dictionary) -> void:
	deck.release_all()
	Controls.release_all()
	session.driver.controls_locked = true
	var options: Array = []
	var main := 0
	for b: Dictionary in box.buttons:
		if b.get("primary", false):
			main = options.size()
		options.append([b.id, b.label, "go" if b.get("primary", false) else ""])
	_box = Placard.make(box.get("title", ""), box.get("text", ""), options, main, 720.0)
	for f: Array in box.get("facts", []):
		var r := Ui.row(16)
		r.add_child(Ui.para(str(f[0]), 21, Ui.MUTED))
		r.add_child(Ui.para(str(f[1]), 21, Ui.BLACK, 700))
		_box.extra.add_child(r)
	_box.answered.connect(func(id: Variant) -> void:
		_box = null
		session.driver.controls_locked = false
		session.mode.answer(box.get("id", ""), String(id)))
	_box.show_on(self)


func open_pause() -> void:
	if _pause or Game.mode != Game.Mode.SESSION and Game.session == session:
		return
	deck.release_all()
	Game.set_paused(true)
	_show_pause()


func _show_pause() -> void:
	_pause = PauseMenu.open(self, session)
	_pause.resumed.connect(func() -> void:
		_pause = null
		Game.set_paused(false))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _pause == null and _box == null:
		get_viewport().set_input_as_handled()
		open_pause()


func _notification(what: int) -> void:
	if session == null or _pause:
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		deck.release_all()              # O dedo levantado fora do jogo não avisa.
		Controls.release_all()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and _box == null:
		open_pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED and Game.mode == Game.Mode.PAUSED:
		_show_pause()


func _on_setting(key: String) -> void:
	if key.begins_with("controls/"):
		deck.rebuild()


func _on_device(gamepad: bool) -> void:
	deck.set_ghost(gamepad)
