class_name SandboxToolbar
extends Control
## Barra no topo central: um botão por grupo e, embaixo, as ferramentas do grupo
## aberto (ou a paleta, ao pintar).

const SLOT := Vector2(72, 66)
const GAP := 4
const CHIP_H := 64.0
## Até onde a barra vai para a esquerda sem cobrir o corpo e os pontos do HUD.
const LEFT_LIMIT := -308.0

var mode: SandboxMode

var _slots: Dictionary = {}     # grupo -> SandboxButton
var _last: Dictionary = {}      # grupo -> última ferramenta usada nele
var _chips := HBoxContainer.new()
var _palette := HBoxContainer.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for group: Dictionary in SandboxMode.GROUPS:
		var b := SandboxButton.create(group.id, group.label, SLOT)
		b.more = (group.tools as Array).size() > 1
		b.pressed.connect(_open_group.bind(group))
		row.add_child(b)
		_slots[group.id] = b
	row.position = Vector2(-row.get_combined_minimum_size().x * 0.5, 10)
	for strip: HBoxContainer in [_chips, _palette]:
		strip.add_theme_constant_override("separation", GAP)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(strip)
	# Dez cores de 64 px precisam caber entre os cantos do HUD.
	_palette.add_theme_constant_override("separation", 0)
	_build_palette()
	mode.tool_changed.connect(_refresh)
	_refresh(mode.tool)


func _open_group(group: Dictionary) -> void:
	Sfx.ui()
	mode.select_tool(_last.get(group.id, group.tools[0]))


func _refresh(tool: SandboxTool) -> void:
	for n: Node in _chips.get_children():
		_chips.remove_child(n)
		n.queue_free()
	for group: Dictionary in SandboxMode.GROUPS:
		var inside: bool = (group.tools as Array).has(tool.id)
		var slot: SandboxButton = _slots[group.id]
		slot.set_state(group.label, "", inside)
		if not inside:
			continue
		_last[group.id] = tool.id
		slot.set_state(group.label, tool.icon, true)
		if (group.tools as Array).size() < 2:
			continue
		for id: String in group.tools:
			var t: SandboxTool = mode.tools[id]
			var chip := SandboxButton.create(t.icon, t.title, Vector2(64, CHIP_H), SandboxButton.Look.CHIP)
			chip.lit = id == tool.id
			chip.fit_width()
			chip.pressed.connect(mode.select_tool.bind(id))
			_chips.add_child(chip)
	_place(_chips, 72.0)
	_palette.visible = tool.id == "paint"
	_place(_palette, 72.0 + 56.0)


func _place(strip: HBoxContainer, y: float) -> void:
	strip.reset_size()
	strip.position = Vector2(maxf(-strip.get_combined_minimum_size().x * 0.5, LEFT_LIMIT), y)


func _build_palette() -> void:
	var paint: ToolPaint = mode.tools["paint"]
	for html: String in ToolPaint.COLORS:
		var s := SandboxSwatch.new()
		s.color = Color(html)
		s.lit = html == paint.color
		s.pressed.connect(func() -> void:
			paint.set_color(html)
			for other: SandboxSwatch in _palette.get_children():
				other.lit = other == s
				other.queue_redraw())
		_palette.add_child(s)
