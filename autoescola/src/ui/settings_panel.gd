class_name SettingsPanel
extends HBoxContainer
## Folha de ajustes. O menu e a pausa usam a mesma; na pausa as opções que mexem
## no progresso somem.

signal about_wanted()
signal erased()
signal tab_changed(id: String)

const TABS := [["gfx", "Gráficos", "carro"], ["audio", "Áudio e voz", "som"], ["controls", "Controles", "volante"], ["game", "Jogo", "config"]]

var _host: Node
var _in_menu := true
var _tab := "gfx"
var _body: VBoxContainer
var _tabs: Dictionary = {}


static func make(tab: String, host: Node, in_menu := true) -> SettingsPanel:
	var p := SettingsPanel.new()
	p.add_theme_constant_override("separation", 16)
	p._host = host
	p._in_menu = in_menu
	p._tab = tab
	return p


func _ready() -> void:
	var side := Ui.col(8)
	side.custom_minimum_size.x = 280
	add_child(Ui.pad(side, 8, 8, 0, 0))
	for t: Array in TABS:
		var b := Ui.mark(Ui.button(t[1], "", Vector2(0, Ui.TOUCH)), t[2], 30)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(show_tab.bind(t[0]))
		side.add_child(b)
		_tabs[t[0]] = b
	_body = Ui.col(0)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(_body)
	show_tab(_tab)


func show_tab(id: String) -> void:
	_tab = id
	for t: String in _tabs:
		Ui.paint(_tabs[t], "info" if t == id else "")
	Ui.clear(_body)
	call("_tab_" + id, Page.roll(_body, 8))
	tab_changed.emit(id)


# --- Peças --------------------------------------------------------------------------

func _line(parent: Control, text: String, control: Control, hint := "", wide := false) -> void:
	var box := Ui.sheet(Ui.WHITE, 8, 8)
	box.content_margin_left = 20
	box.content_margin_right = 16
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box)
	parent.add_child(p)
	var r := Ui.row(16)
	p.add_child(r)
	var x := Ui.col(0)
	x.alignment = BoxContainer.ALIGNMENT_CENTER
	x.size_flags_horizontal = SIZE_EXPAND_FILL
	x.size_flags_stretch_ratio = 0.5 if wide else 1.0
	r.add_child(x)
	x.add_child(Ui.para(text, 24, Ui.BLACK, 700))
	if not hint.is_empty():
		x.add_child(Ui.para(hint, Ui.T_NOTE, Ui.MUTED))
	control.accessibility_name = text
	if wide:
		control.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(control)


func _switch(parent: Control, text: String, key: String, hint := "") -> void:
	var s := Choice.yes_no(Settings.get_value(key), text)
	s.changed.connect(func(on: bool) -> void: Settings.set_value(key, on))
	_line(parent, text, s, hint)


func _slider(parent: Control, text: String, key: String, from := 0.0, to := 1.0) -> void:
	var s := Gauge.make(from, to, 0.05, float(Settings.get_value(key)))
	s.moved.connect(func(v: float) -> void: Settings.set_value(key, v))
	_line(parent, text, s, "", true)


func _choice(parent: Control, text: String, key: String, options: Array, hint := "") -> void:
	var s := Choice.make(options, Settings.get_value(key), 0, 72)
	s.changed.connect(func(v: Variant) -> void: Settings.set_value(key, v))
	_line(parent, text, s, hint, true)


func _action(parent: Control, text: String, button: String, kind: String, do: Callable, hint := "") -> void:
	var b := Ui.button(button, kind, Vector2(220, Ui.TOUCH))
	b.pressed.connect(do)
	_line(parent, text, b, hint)


# --- Abas ---------------------------------------------------------------------------

func _tab_gfx(c: Control) -> void:
	_choice(c, "Qualidade", "gfx/preset", [["auto", "Auto"], ["low", "Baixa"], ["medium", "Média"], ["high", "Alta"], ["ultra", "Ultra"]])
	_choice(c, "Quadros por segundo", "gfx/fps_cap", [[30, "30"], [60, "60"], [90, "90"], [120, "120"]])
	_switch(c, "Resolução dinâmica", "gfx/dynamic_resolution", "Baixa a resolução 3D por instantes para manter a fluidez.")
	_switch(c, "Espelhos com imagem", "gfx/mirrors", "Retrovisores de verdade na visão de dentro. Pesa em aparelho simples.")
	_switch(c, "Aliviar quando esquentar", "gfx/cool", "Reduz o desenho se o aparelho aquecer.")
	_switch(c, "Mostrar quadros por segundo", "gfx/show_fps")
	_action(c, "Voltar ao padrão", "Restaurar", "", _reset.bind("gfx/"))


func _tab_audio(c: Control) -> void:
	_slider(c, "Volume geral", "audio/master")
	_slider(c, "Veículo e rua", "audio/sfx")
	_slider(c, "Voz", "audio/voice")
	_slider(c, "Interface", "audio/ui")
	_switch(c, "Instrutor e examinador falam", "audio/tts", "Usa a voz em português do aparelho.")
	_switch(c, "Legendas", "audio/subtitles")
	_action(c, "Testar a voz", "Ouvir", "", func() -> void: Voice.speak(&"instrutor", "Ligue a seta antes de mudar de faixa."))
	_action(c, "Voltar ao padrão", "Restaurar", "", _reset.bind("audio/"))


func _tab_controls(c: Control) -> void:
	_choice(c, "Direção", "controls/steer_mode", [["wheel", "Volante"], ["buttons", "Botões"], ["tilt", "Inclinar"]])
	var range_s := Gauge.make(90.0, 540.0, 30.0, TouchLayout.wheel_range())
	range_s.text_of = func(v: float) -> String: return "%d°" % int(v)
	range_s.moved.connect(TouchLayout.set_wheel_range)
	_line(c, "Giro do volante", range_s, "Quanto girar até o fim do curso. Menos graus, direção mais rápida.", true)
	_choice(c, "Volante na mão", "controls/wheel_side", [["left", "Esquerda"], ["right", "Direita"]])
	_action(c, "Posição dos botões", "Editar", "info", func() -> void: LayoutEditor.open(_host), "Arraste e mude o tamanho de cada um.")
	_slider(c, "Tamanho dos botões", "controls/scale", 0.7, 1.4)
	_slider(c, "Opacidade dos botões", "controls/opacity", 0.3, 1.0)
	_slider(c, "Sensibilidade do olhar", "controls/look_sensitivity", 0.2, 2.5)
	_switch(c, "Inverter olhar vertical", "controls/invert_y")
	_switch(c, "Vibração", "controls/vibration")
	_action(c, "Voltar ao padrão", "Restaurar", "", _reset.bind("controls/"))
	_keys(c)


func _keys(c: Control) -> void:
	c.add_child(Ui.title("Teclado e controle", Ui.T_HEAD - 4))
	for action: String in Controls.ACTIONS:
		var pad := Controls.name_of(action, true)
		_line(c, Controls.NAMES[action], Ui.label(Controls.name_of(action, false) + (" | " + pad if pad != "" else ""), 20))
	_line(c, "Olhar em volta", Ui.label("Analógico direito", 20))


func _tab_game(c: Control) -> void:
	_choice(c, "Câmera inicial", "game/default_camera", [["first", "De dentro"], ["third", "De fora"]])
	_switch(c, "Ajuda de embreagem", "game/clutch_help", "O carro manual cuida da embreagem sozinho nas aulas, simulados e modo livre. No exame a ajuda fica desligada.")
	_switch(c, "Mostrar conta-giros", "game/units_rpm")
	_switch(c, "Guardar meus ajustes de banco e espelhos", "game/keep_cabin", "O veículo volta como você deixou. No exame ele sempre vem desajustado.")
	var tall := Gauge.make(1.5, 2.0, 0.01, float(Settings.get_value("game/driver_height")))
	tall.text_of = func(v: float) -> String: return Fmt.number(v, 2) + " m"
	tall.moved.connect(func(v: float) -> void: Settings.set_value("game/driver_height", v))
	_line(c, "Altura do motorista", tall, "Muda a altura dos olhos e onde o banco precisa ficar.", true)
	if not _in_menu:
		return
	_action(c, "Legislação e créditos", "Abrir", "info", about_wanted.emit)
	_action(c, "Apagar progresso", "Apagar", "stop", _erase, "Ficha, aulas, exames e habilitações deste aparelho.")


func _reset(prefix: String) -> void:
	Settings.reset_section(prefix)
	show_tab(_tab)


func _erase() -> void:
	if await Placard.confirm(_host, "Apagar todo o progresso?", "A ficha de %s some deste aparelho e não dá para recuperar." % Student.d.name, "Apagar", "stop"):
		Student.reset()
		erased.emit()
