extends MenuScreen
## Carreira: lista de ensaios à esquerda, a ficha em papel do escolhido à direita.

var _list: VBoxContainer
var _rows: Dictionary = {}
var _sheet: LevelSheet
var _current := ""


func title() -> String:
	return "Carreira"


func view() -> StringName:
	return &"wall"


func first_focus() -> Control:
	return _rows.get(_current, super.first_focus())


func build() -> void:
	var col := side_slab(470)
	_list = scroll_into(col)
	var ids := Catalog.ids("levels")
	if ids.is_empty():
		empty_note(_list, "Nenhum ensaio cadastrado ainda.")
		return
	_sheet = LevelSheet.new()
	_sheet.anchor_left = 0.0
	_sheet.anchor_right = 1.0
	_sheet.anchor_bottom = 1.0
	_sheet.offset_left = 494
	_sheet.action.connect(_act)
	add_child(_sheet)
	for i in ids.size():
		_add_row(i + 1, Catalog.get_def("levels", ids[i]))
	_select(_initial(ids))


## Abre na fase pedida, ou na primeira do jogador que ainda não venceu.
func _initial(ids: Array[String]) -> String:
	if ids.has(args.get("level", "")):
		return args.level
	var last := ids[0]
	for id: String in ids:
		if Profile.owns("levels", id):
			last = id
			if LevelSheet.record_of(id).get("stars", 0) == 0:
				return id
	return last


func _add_row(number: int, def: Dictionary) -> void:
	var owned := Profile.owns("levels", def.id)
	var row := RowButton.make("%d. %s" % [number, def.name], "", "", 72)
	if owned:
		row.add_trailing(StarRow.new(26, int(LevelSheet.record_of(def.id).get("stars", 0))))
	else:
		row.add_note(UiKit.money(int(def.get("price", 0))), UiKit.YELLOW)
		row.add_trailing_icon("cadeado", 24, UiKit.MUTED)
	row.pressed.connect(_select.bind(def.id))
	_list.add_child(row)
	_rows[def.id] = row


func _select(id: String) -> void:
	_current = id
	for key: String in _rows:
		(_rows[key] as RowButton).set_selected(key == id)
	_sheet.show_level(id)


func _act(id: String) -> void:
	if Profile.owns("levels", id):
		Game.start_level(id)
	elif try_buy("levels", id):
		menu.reload({"level": id})
