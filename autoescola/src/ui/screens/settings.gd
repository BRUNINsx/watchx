extends Page
## Configurações: a mesma folha usada na pausa, com cabeçalho do menu.

func title() -> String:
	return "Configurações"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	var p := SettingsPanel.make(String(args.get("tab", "gfx")), menu)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	p.tab_changed.connect(func(t: String) -> void: args["tab"] = t)
	add_child(p)
	p.about_wanted.connect(go.bind("about"))
	p.erased.connect(func() -> void:
		menu.cat = ""
		menu.restart("signup"))
