class_name PauseMenu
extends Control
## Pausa: continuar, reiniciar, configurações, posição dos botões e sair.
## Funciona com o jogo parado e fecha pelo voltar do Android.

const BACK_TO := {Game.Mode.CAREER: "career", Game.Mode.SANDBOX: "sandbox", Game.Mode.FREE: "play"}

var _menu: PanelContainer
var _settings: SettingsPanel
var _settings_box: Control
var _first: Button
var _subtitle: Label
var _opened_at := -1


func _init() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _ready() -> void:
	theme = UiKit.theme()
	var dim := ColorRect.new()
	dim.color = Color(UiKit.INK, 0.62)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var safe := SafeArea.new(Vector2(28, 18))
	add_child(safe)
	var row := UiKit.box(false, 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(row)
	_menu = PanelContainer.new()
	_menu.custom_minimum_size.x = 380
	var plate := PlateBox.make(Color(UiKit.INK, 0.95), UiKit.PAPER, 10, 3, 6.0)
	plate.set_margins(26, 24)
	_menu.add_theme_stylebox_override("panel", plate)
	row.add_child(_menu)
	var col := UiKit.box(true, 10)
	_menu.add_child(col)
	col.add_child(UiKit.label("Pausado", 54, UiKit.PAPER, true))
	_subtitle = UiKit.paragraph("", UiKit.T_BODY, UiKit.MUTED)
	col.add_child(_subtitle)
	col.add_child(UiKit.spacer(true))
	_first = _entry(col, "Continuar", "jogar", _resume, "primary", 84)
	_entry(col, "Reiniciar", "reiniciar", _restart)
	_entry(col, "Configurações", "config", _toggle_settings)
	_entry(col, "Botões na tela", "controle", _edit)
	_entry(col, "Sair", "sair", _leave)
	_settings_box = Control.new()
	_settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_settings_box)
	Game.pause_changed.connect(_on_pause)


func _entry(col: Control, text: String, icon_name: String, what: Callable, kind := "", height := 72.0) -> Button:
	var b := UiKit.button(text, kind, Vector2(0, height))
	UiKit.with_icon(b, icon_name, 34)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(what)
	col.add_child(b)
	return b


func _on_pause(paused: bool) -> void:
	visible = paused
	_close_settings()
	if LayoutEditor.current:
		LayoutEditor.current.close()
	if not paused:
		return
	_opened_at = Engine.get_process_frames()
	var level := Catalog.get_def("levels", Game.session.get("level", ""))
	var map_name := String(Catalog.get_def("maps", Game.session.get("map", "")).get("name", ""))
	_subtitle.text = String(level.get("name", map_name)) if Game.mode == Game.Mode.CAREER else ("Sandbox em " if Game.mode == Game.Mode.SANDBOX else "Passeio em ") + map_name
	_menu.offset_transform_enabled = true
	_menu.offset_transform_position = Vector2(-40, 0)
	_menu.create_tween().tween_property(_menu, "offset_transform_position", Vector2.ZERO, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	UiKit.focus(_first)


func _resume() -> void:
	Game.set_paused(false)


func _restart() -> void:
	Game.restart()


func _toggle_settings() -> void:
	if _settings:
		_close_settings()
		return
	_settings = SettingsPanel.make(false)
	_settings.modal_host = self
	_settings.edit_layout.connect(_edit)
	_settings.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_settings_box.add_child(_settings)
	UiKit.focus(_settings.first_focus())


func _close_settings() -> void:
	if _settings:
		_settings.queue_free()
		_settings = null
		if visible:
			UiKit.focus(_first)


func _edit() -> void:
	LayoutEditor.open(self)


func _leave() -> void:
	if Game.mode != Game.Mode.FREE:
		var text := "O que não foi salvo na cena se perde." if Game.mode == Game.Mode.SANDBOX else "Esta tentativa não conta."
		if not await Modal.ask(self, "Sair para o menu?", text, "Sair").closed:
			return
	Game.goto_menu(BACK_TO.get(Game.mode, ""))


## Voltar fecha uma coisa por vez, da mais nova para a mais velha.
func back() -> void:
	if Modal.current:
		Modal.current.cancel()
	elif LayoutEditor.current:
		LayoutEditor.current.close()
	elif _settings:
		_close_settings()
	else:
		_resume()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		back()


func _notification(what: int) -> void:
	# O mesmo aviso que pausa o jogo chega aqui no mesmo quadro: ignora.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible and Engine.get_process_frames() != _opened_at:
		back()
