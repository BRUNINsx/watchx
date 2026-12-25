extends MenuScreen
## Estatísticas: o laudo do voluntário. Só entra linha que tem número.

## chave em Profile.data.stats -> [rótulo, unidade]
const GROUPS := [
	["Corpo", [["max_throw", "Maior arremesso", "m"], ["max_fall", "Maior queda", "m"], ["max_airtime", "Mais tempo no ar", "s"],
		["bones_broken", "Fraturas", ""], ["body_flips", "Mortais e giros", ""]]],
	["Volante", [["max_speed", "Maior velocidade", "km/h"], ["max_car_jump", "Maior salto", "m"], ["car_jumps", "Saltos", ""],
		["car_flips", "Giros completos", ""], ["rollovers", "Capotagens", ""], ["drift_meters", "Derrapagem", "m"], ["distance_drive", "Distância dirigida", "m"]]],
	["Parkour e destruição", [["parkour_moves", "Movimentos de parkour", ""], ["best_parkour", "Maior sequência", ""],
		["distance_foot", "Distância a pé", "m"], ["props_broken", "Objetos destruídos", ""]]],
	["Carreira", [["playtime", "Tempo de jogo", "t"], ["attempts", "Ensaios feitos", ""], ["levels_won", "Ensaios vencidos", ""],
		["best_score", "Melhor pontuação", ""], ["best_combo", "Maior multiplicador", ""], ["money_earned", "Dinheiro ganho", "$"], ["money_spent", "Dinheiro gasto", "$"]]],
]


func title() -> String:
	return "Estatísticas"


func view() -> StringName:
	return &"wall"


func build() -> void:
	var paper := PanelContainer.new()
	var box := UiKit.panel_box(UiKit.PAPER, 1.0, 30)
	box.set_corner_radius_all(3)
	paper.add_theme_stylebox_override("panel", box)
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(paper)
	var scroll := scroll_into(paper, 22)
	var columns := UiKit.box(false, 56)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var left := _column(columns)
	var right := _column(columns)
	var shown := 0
	for i in GROUPS.size():
		shown += _group(left if i % 2 == 0 else right, GROUPS[i][0], GROUPS[i][1])
	if shown == 0:
		scroll.add_child(UiKit.paragraph("Nenhum ensaio registrado. Caia de algum lugar e volte aqui.", 24, UiKit.INK))
	else:
		scroll.add_child(columns)
	_records(scroll)


func first_focus() -> Control:
	# Sem botões nesta tela: a rolagem recebe o foco para o controle funcionar.
	for n: Node in find_children("*", "ScrollContainer", true, false):
		(n as Control).focus_mode = Control.FOCUS_ALL
		return n
	return null


func _column(parent: Control) -> VBoxContainer:
	var c := UiKit.box(true, 6) as VBoxContainer
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c


func _group(parent: Control, name_text: String, rows: Array) -> int:
	var lines: Array[Array] = []
	for r: Array in rows:
		if Profile.data.stats.has(r[0]) and Profile.stat(r[0]) > 0.0:
			lines.append(r)
	if lines.is_empty():
		return 0
	parent.add_child(UiKit.label(name_text, UiKit.T_HEAD, UiKit.INK, true))
	for r: Array in lines:
		_line(parent, r[1], format_value(Profile.stat(r[0]), r[2]))
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	parent.add_child(gap)
	return lines.size()


func _line(parent: Control, text: String, value: String) -> void:
	var row := UiKit.box(false, 12)
	parent.add_child(row)
	row.add_child(UiKit.label(text, UiKit.T_BODY, UiKit.GRAPHITE))
	var rule := ColorRect.new()
	rule.color = Color(UiKit.INK, 0.18)
	rule.custom_minimum_size.y = 2
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(rule)
	row.add_child(UiKit.label(value, 26, UiKit.INK, true))


static func format_value(v: float, unit: String) -> String:
	match unit:
		"$":
			return UiKit.money(int(v))
		"t":
			var min_total := int(v / 60.0)
			return "%d h %02d min" % [min_total / 60, min_total % 60] if min_total >= 60 else "%d min" % maxi(min_total, 1)
		"m":
			if v >= 1000.0:
				return ("%.1f km" % (v / 1000.0)).replace(".", ",")
			return "%d m" % int(v) if v >= 100.0 else ("%.1f m" % v).replace(".", ",")
		"s":
			return ("%.1f s" % v).replace(".", ",")
		"km/h":
			return "%d km/h" % int(v)
	return UiKit.number(roundi(v))


func _records(parent: Control) -> void:
	var played: Array[Dictionary] = []
	for def: Dictionary in Catalog.all("levels"):
		if int(LevelSheet.record_of(def.id).get("plays", 0)) > 0 or int(LevelSheet.record_of(def.id).get("best", 0)) > 0:
			played.append(def)
	if played.is_empty():
		return
	parent.add_child(UiKit.label("Recordes por ensaio", UiKit.T_HEAD, UiKit.INK, true))
	for def: Dictionary in played:
		var rec := LevelSheet.record_of(def.id)
		var row := UiKit.box(false, 20)
		parent.add_child(row)
		var n := UiKit.label(def.name, 26, UiKit.INK, true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		var plays := int(rec.get("plays", 0))
		row.add_child(UiKit.label("%d %s" % [plays, "tentativa" if plays == 1 else "tentativas"], UiKit.T_BODY, UiKit.GRAPHITE))
		row.add_child(StarRow.new(28, int(rec.get("stars", 0)), true))
		var best := UiKit.label(UiKit.number(int(rec.get("best", 0))), 26, UiKit.INK, true)
		best.custom_minimum_size.x = 130
		best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(best)
