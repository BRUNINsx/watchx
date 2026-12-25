extends MenuScreen
## Configurações dentro do menu: o mesmo painel da pausa, mais apagar progresso.

var _panel: SettingsPanel


func title() -> String:
	return "Configurações"


func view() -> StringName:
	return &"wall"


func first_focus() -> Control:
	return _panel.first_focus()


func build() -> void:
	_panel = SettingsPanel.make(true)
	_panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel.modal_host = menu
	_panel.edit_layout.connect(func() -> void: LayoutEditor.open(menu))
	_panel.wiped.connect(func() -> void: menu.reload({}))
	add_child(_panel)


func back() -> bool:
	if LayoutEditor.current:
		LayoutEditor.current.close()
		return true
	return false
