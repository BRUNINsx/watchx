class_name SandboxScenes
extends SandboxDrawer
## Gaveta de cenas: salvar por cima, salvar como nova, abrir e excluir.

var _list := VBoxContainer.new()
var _field: LineEdit


func _init() -> void:
	title = "Cenas"


func _build() -> void:
	var current := mode.scene.name
	var status := "Cena nova, ainda sem arquivo" if current.is_empty() else "Editando \"%s\"%s" % [current, " (com mudanças)" if mode.scene.dirty else ""]
	body.add_child(heading(status))
	if not current.is_empty():
		var over := make_button("save", "Salvar por cima", Vector2(0, 64), SandboxButton.Look.FILL)
		over.pressed.connect(func() -> void:
			mode.scene.save()
			close())
		body.add_child(over)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_field = make_field("Nome da cena", mode.scene.suggest_name())
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_field)
	var fresh := make_button("save", "Salvar" if current.is_empty() else "Salvar como", Vector2(190, 64),
			SandboxButton.Look.FILL if current.is_empty() else SandboxButton.Look.ROW)
	fresh.pressed.connect(_save_new)
	row.add_child(fresh)
	body.add_child(row)
	body.add_child(heading("Salvas neste aparelho"))
	var scroll := make_scroll()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	body.add_child(scroll)
	_fill()


func _save_new() -> void:
	var wanted := _field.text.strip_edges()
	if mode.scene.save(wanted if not wanted.is_empty() else mode.scene.suggest_name()):
		close()


func _fill() -> void:
	for n: Node in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	var scenes := Save.list_scenes()
	if scenes.is_empty():
		_list.add_child(UiKit.label("Nenhuma cena salva ainda", 20, UiKit.MUTED))
	for s: Dictionary in scenes:
		_list.add_child(_row(s))


func _row(s: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.PANEL, 1.0, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var current: bool = s.slot == mode.scene.slot
	var name_label := UiKit.label(s.name, 22, UiKit.CYAN if current else UiKit.PAPER)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name_label)
	var map_name := String(Catalog.get_def("maps", s.map).get("name", "Mapa desconhecido"))
	texts.add_child(UiKit.label("%s  ·  %d itens  ·  %s" % [map_name, s.count, ago(s.saved_at)], 16, UiKit.MUTED))
	var open := make_button("scenes", "Abrir", Vector2(120, 64), SandboxButton.Look.CHIP)
	open.pressed.connect(func() -> void:
		if mode.scene.open(s.slot):
			close())
	row.add_child(open)
	row.add_child(make_risky("trash", "", Vector2(64, 64), func() -> void:
		Save.delete_scene(s.slot)
		if s.slot == mode.scene.slot:
			mode.scene.slot = ""
			mode.scene.name = ""
		_fill()))
	return panel


static func ago(when: float) -> String:
	var minutes := int((Time.get_unix_time_from_system() - when) / 60.0)
	if minutes < 1:
		return "agora"
	if minutes < 60:
		return "há %d min" % minutes
	if minutes < 60 * 24:
		return "há %d h" % (minutes / 60)
	return "há %d dia%s" % [minutes / 1440, "" if minutes < 2880 else "s"]
