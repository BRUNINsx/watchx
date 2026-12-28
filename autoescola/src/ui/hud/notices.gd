class_name Notices
extends Control
## O que o jogo diz durante a direção: placa do objetivo, legenda de quem fala,
## avisos curtos e o motivo de cada infração. Na prova oficial só a orientação do
## examinador aparece.

const VOICES := {&"instrutor": "Instrutor", &"examinador": "Examinador", &"agente": "Agente"}

var session: Session
var coach := false
var top := Ui.col(8)
var _plate: PanelContainer
var _title := Ui.label("", 18, Ui.WHITE)
var _goal := Ui.para("", 23, Ui.WHITE, 700)
var _detail := Ui.para("", 19, Ui.WHITE)
var _bar := ProgressBar.new()
var _side := Ui.col(8)
var _speech: PanelContainer
var _words := Ui.para("", 24, Ui.WHITE, 700)
var _quiet := 0.0
var _toast: PanelContainer
var _toast_text := Ui.centered(Ui.para("", 22, Ui.BLACK, 700))
var _toast_left := 0.0
var _last_state := {}
var _last_title := ""


func setup(s: Session) -> void:
	session = s
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_top()
	_side.anchor_left = 1.0
	_side.anchor_right = 1.0
	_side.offset_left = -400
	_side.offset_top = 8
	add_child(_side)
	_speech = _low_box(Ui.sheet(Color(Ui.NIGHT, 0.9), 8, 14), _words, -146, 560)
	_toast = _low_box(SignBox.make(Ui.YELLOW, Ui.BLACK, 12, 4, 2.5).margin(16), _toast_text, -226, 460)
	Events.said.connect(_on_said)
	Events.toast.connect(_on_toast)
	Events.infraction.connect(_on_infraction)


func _build_top() -> void:
	var made := Ui.panel(SignBox.make(Ui.GREEN, Ui.WHITE, 12, 4, 2.5).margin(14), 2)
	_plate = made[0]
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.anchor_left = 0.5
	_plate.anchor_right = 0.5
	_plate.offset_left = -300
	_plate.offset_right = 300
	add_child(_plate)
	for l: Label in [_title, _goal, _detail]:
		made[1].add_child(l)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8
	_bar.max_value = 1.0
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override(&"background", Ui.sheet(Color(Ui.BLACK, 0.35), 3, 0))
	_bar.add_theme_stylebox_override(&"fill", Ui.sheet(Ui.YELLOW, 3, 0))
	made[1].add_child(_bar)


## Caixa centrada perto do chão, que cresce para cima.
func _low_box(box: StyleBox, words: Label, bottom: float, width: float) -> PanelContainer:
	var made := Ui.panel(box, 0)
	var p: PanelContainer = made[0]
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -width * 0.5
	p.offset_right = width * 0.5
	p.offset_top = bottom
	p.offset_bottom = bottom
	p.grow_vertical = GROW_DIRECTION_BEGIN
	made[1].add_child(words)
	p.hide()
	add_child(p)
	return p


## `quiet_top`: a fileira de preparação ou a peça em foco precisa do lugar.
func update(delta: float, state: Dictionary, quiet_top: bool) -> void:
	coach = state.get("coach", false)
	if state != _last_state:
		_last_state = state
		_fill(state)
	_plate.visible = not _goal.text.is_empty() or _title.visible
	_detail.visible = not _detail.text.is_empty() and not quiet_top
	for pair: Array in [[_speech, "_quiet"], [_toast, "_toast_left"]]:
		var left: float = get(pair[1]) - delta
		set(pair[1], left)
		if left <= 0.0 and pair[0].visible:
			pair[0].hide()


func _fill(s: Dictionary) -> void:
	var head := String(s.get("title", ""))
	if int(s.get("steps", 0)) > 1:
		head += ", passo %d de %d" % [s.step, s.steps]
	if coach and int(s.get("points", -1)) >= 0:
		head += ", %d de %d pontos" % [s.points, s.max_points]
	if coach and int(s.get("cones", 0)) > 0:
		head += ", %s" % Fmt.count(int(s.cones), "cone derrubado", "cones derrubados")
	if float(s.get("timer", -1)) >= 0.0:
		head += ", " + Fmt.clock(float(s.timer))
	_title.text = head
	_title.visible = session.config.kind != "livre"
	_goal.text = String(s.get("objective", ""))
	_goal.visible = not _goal.text.is_empty()
	var warn := String(s.get("warn", ""))
	_detail.text = "" if not coach else warn if not warn.is_empty() else String(s.get("detail", ""))
	var part := float(s.get("progress", -1.0))
	_bar.visible = part >= 0.0
	_bar.value = part
	_plate.add_theme_stylebox_override(&"panel", SignBox.make(Ui.YELLOW if coach and not warn.is_empty() else Ui.GREEN,
		Ui.BLACK if coach and not warn.is_empty() else Ui.WHITE, 12, 4, 2.5).margin(14))
	for l: Label in [_title, _goal, _detail]:
		l.label_settings.font_color = Ui.BLACK if coach and not warn.is_empty() else Ui.WHITE


func _on_said(who: StringName, text: String) -> void:
	if not Settings.get_value("audio/subtitles"):
		return
	# A placa do topo já repete o objetivo; a legenda diz quem falou.
	_words.text = "%s: %s" % [VOICES[who], text] if VOICES.has(who) else text
	_quiet = 2.0 + text.length() / 14.0
	_speech.show()


func _on_toast(text: String) -> void:
	# No modo livre a infração já ganhou cartão com o motivo.
	if not _last_title.is_empty() and text.begins_with(_last_title):
		return
	_toast_text.text = text
	_toast_left = 3.0 + text.length() / 25.0
	_toast.show()


func _on_infraction(r: Dictionary) -> void:
	if session.config.kind == "exame":
		return
	_last_title = r.title
	var e := Law.infraction(r.id)
	var made := Ui.panel(SignBox.make(Ui.WHITE, Fmt.gravity_color(r.gravity), 12, 4, 4).margin(16), 4)
	made[0].mouse_filter = MOUSE_FILTER_IGNORE
	made[1].add_child(Ui.para(r.title, 22, Ui.BLACK, 900))
	made[1].add_child(Ui.para("%s, art. %s" % [Law.gravity_name(r.gravity), r.art], 18, Fmt.gravity_color(r.gravity), 700))
	made[1].add_child(Ui.para(e.get("how", ""), 19))
	_side.add_child(made[0])
	while _side.get_child_count() > 2:
		_side.get_child(0).free()
	get_tree().create_timer(8.0, false).timeout.connect(func() -> void:
		if is_instance_valid(made[0]):
			made[0].queue_free())


## Há cartão de infração no canto do mapa?
func busy_corner() -> bool:
	return _side.get_child_count() > 0
