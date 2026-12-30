class_name SettingsPanel
extends PanelContainer
## Todas as preferências de `Settings`, por seção. Usado no menu e na pausa.
## Cada linha grava na hora: não existe "aplicar".

signal edit_layout()
signal wiped()

const SECTIONS := [["gfx", "Gráficos", "grafico"], ["audio", "Áudio", "som"], ["controls", "Controles", "controle"], ["game", "Jogo", "jogar"]]

## chave -> [rótulo, tipo, opções/limites, legenda]
const ROWS := {
	"gfx/preset": ["Qualidade", "options", [["auto", "Automática"], ["low", "Baixa"], ["medium", "Média"], ["high", "Alta"], ["ultra", "Ultra"]], ""],
	"gfx/fps_cap": ["Quadros por segundo", "options", [[30, "30"], [60, "60"], [90, "90"], [120, "120"], [0, "Livre"]], "Menos quadros gastam menos bateria."],
	"gfx/dynamic_resolution": ["Resolução dinâmica", "switch", [], "Baixa a nitidez por um instante quando o jogo pesa."],
	"gfx/cool": ["Evitar aquecimento", "switch", [], "Alivia o desenho quando o celular avisa que esquentou."],
	"gfx/show_fps": ["Mostrar quadros por segundo", "switch", [], ""],
	"audio/master": ["Volume geral", "slider", [0.0, 1.0, 0.05], ""],
	"audio/music": ["Música", "slider", [0.0, 1.0, 0.05], ""],
	"audio/sfx": ["Efeitos", "slider", [0.0, 1.0, 0.05], ""],
	"audio/ui": ["Botões e avisos", "slider", [0.0, 1.0, 0.05], ""],
	"controls/look_sensitivity": ["Sensibilidade da câmera", "slider", [0.2, 3.0, 0.05], ""],
	"controls/invert_y": ["Inverter câmera na vertical", "switch", [], ""],
	"controls/steer_mode": ["Direção do veículo", "options", [["buttons", "Botões"], ["stick", "Analógico"], ["tilt", "Inclinar"]], "Inclinar usa o aparelho como volante."],
	"controls/layout": ["Botões na tela", "layout", [], "Arraste, aumente e ajuste a transparência de cada um."],
	"controls/scale": ["Tamanho dos botões", "slider", [0.7, 1.5, 0.05], ""],
	"controls/opacity": ["Visibilidade dos botões", "slider", [0.2, 1.0, 0.05], ""],
	"controls/vibration": ["Vibração", "switch", [], ""],
	"controls/sprint_toggle": ["Correr com um toque", "switch", [], "Um toque liga a corrida e outro desliga. Desligado: segure para correr."],
	"controls/auto_vault": ["Parkour automático", "switch", [], "Pula obstáculos baixos sozinho ao correr."],
	"game/camera_shake": ["Tremor da câmera", "slider", [0.0, 1.0, 0.05], ""],
	"game/seat_belt": ["Cinto de segurança", "switch", [], "Com cinto, a batida não arremessa você para fora."],
	"game/car_explosions": ["Carros explodem", "switch", [], "Batida violenta demais termina em explosão."],
	"game/speech": ["Balões de fala", "switch", [], "Mostra o que os bonecos dizem."],
	"game/show_damage_numbers": ["Mostrar força das batidas", "switch", [], "A velocidade do impacto aparece no ponto da batida."],
}

## Onde os diálogos abrem (precisa cobrir a tela toda).
var modal_host: Control
var _section := "gfx"
var _tabs: Segmented
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _can_wipe := false


## `with_wipe`: mostra apagar progresso (só faz sentido fora da partida).
static func make(with_wipe: bool) -> SettingsPanel:
	var p := SettingsPanel.new()
	p._can_wipe = with_wipe
	p._build()
	return p


func first_focus() -> Control:
	return _tabs.button_of(_section)


func _build() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 0.92, 20))
	var col := UiKit.box(true, 14)
	add_child(col)
	_tabs = Segmented.make(SECTIONS, _section, 180)
	_tabs.selected.connect(func(id: String) -> void:
		_section = id
		_fill())
	col.add_child(_tabs)
	_scroll = TouchScroll.make()
	_scroll.follow_focus = true
	col.add_child(_scroll)
	_rows = UiKit.box(true, 0) as VBoxContainer
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	_fill()


func _fill() -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	for key: String in ROWS:
		if key == "gfx/dynamic_resolution" and not Quality.has_dynamic_resolution():
			continue
		if key.begins_with(_section + "/"):
			_rows.add_child(_row(ROWS[key][0], ROWS[key][3], _control(key)))
	var restore := UiKit.button("Restaurar", "", Vector2(200, 64))
	restore.pressed.connect(func() -> void:
		Settings.reset_section(_section + "/")
		_fill()
		UiKit.focus(first_focus()))
	_rows.add_child(_row("Voltar esta seção ao padrão", "", restore))
	if _section == "game" and _can_wipe:
		var wipe := UiKit.button("Apagar", "danger", Vector2(200, 64))
		wipe.pressed.connect(_wipe)
		_rows.add_child(_row("Apagar progresso", "Dinheiro, compras, estrelas e estatísticas. As cenas do Sandbox ficam.", wipe))


func _row(text: String, note: String, control: Control) -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := UiKit.box(false, 24)
	row.custom_minimum_size.y = 68
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(row)
	var words := UiKit.box(true, 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	words.add_child(UiKit.label(text, 23))
	if not note.is_empty():
		words.add_child(UiKit.paragraph(note, UiKit.T_NOTE, UiKit.MUTED))
	row.add_child(words)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	return margin


func _control(key: String) -> Control:
	var spec: Array = ROWS[key]
	var now: Variant = Settings.get_value(key)
	match spec[1]:
		"options":
			var s := Segmented.make(spec[2], now, 96)
			s.selected.connect(func(id: Variant) -> void: Settings.set_value(key, id))
			return s
		"switch":
			var b := SwitchButton.make(now, spec[0])
			b.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
			return b
		"slider":
			var lim: Array = spec[2]
			var sl := TouchSlider.make(lim[0], lim[1], lim[2], float(now))
			sl.custom_minimum_size.x = 440
			sl.accessibility_name = spec[0]
			sl.value_changed.connect(func(v: float) -> void: Settings.set_value(key, v))
			return sl
	var edit := UiKit.button("Posicionar", "", Vector2(200, 64))
	edit.pressed.connect(func() -> void: edit_layout.emit())
	return edit


func _wipe() -> void:
	var text := "Você volta ao começo: %s, um veículo e o primeiro ensaio. Não dá para desfazer." % UiKit.money(int(Profile.START.money))
	if await Modal.ask(modal_host, "Apagar todo o progresso?", text, "Apagar tudo", true).closed:
		Profile.reset()
		Profile.flush()
		wiped.emit()
