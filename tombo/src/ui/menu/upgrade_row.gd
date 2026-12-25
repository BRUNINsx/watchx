class_name UpgradeRow
extends PanelContainer
## Uma peça da oficina: nível atual em marcas, o que o próximo nível dá e o preço.

signal buy(slot: String, tier: int, price: int)

const EFFECTS := {
	"engine_torque": "motor", "grip": "aderência", "suspension_stiffness": "rigidez", "brake_force": "freio",
	"armor": "resistência", "mass": "peso", "downforce": "pressão no chão",
}

var slot := ""
var _button: Button


static func make(entry: Dictionary, tier: int) -> UpgradeRow:
	var r := UpgradeRow.new()
	r.slot = entry.slot
	r._build(entry, tier)
	return r


func action_button() -> Button:
	return _button


func _build(entry: Dictionary, tier: int) -> void:
	add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.PANEL_HI, 1.0, 12))
	mouse_filter = Control.MOUSE_FILTER_PASS
	var tiers: Array = entry.get("tiers", [])
	var row := UiKit.box(false, 12)
	add_child(row)
	row.add_child(UiKit.icon(entry.slot, 40))
	var words := UiKit.box(true, 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var head := UiKit.box(false, 10)
	words.add_child(head)
	head.add_child(UiKit.label(entry.get("name", entry.slot), 26, UiKit.PAPER, true))
	head.add_child(_pips(tier, tiers.size()))
	if tier >= tiers.size():
		words.add_child(UiKit.label("Nível máximo", UiKit.T_NOTE, UiKit.GREEN))
		row.add_child(UiKit.icon("ok", 34, UiKit.GREEN))
		return
	var next: Dictionary = tiers[tier]
	var label := String(next.get("label", ""))
	var effect := _effect(next.get("mods", {}), tiers[tier - 1].get("mods", {}) if tier > 0 else {})
	if not label.is_empty():
		words.add_child(UiKit.paragraph(label, UiKit.T_NOTE, UiKit.PAPER))
	if not effect.is_empty():
		words.add_child(UiKit.paragraph(effect, UiKit.T_NOTE, UiKit.MUTED))
	var price := int(next.get("price", 0))
	_button = UiKit.button(UiKit.money(price), "paper", Vector2(140, 68))
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_button.add_theme_color_override(c, UiKit.YELLOW)
	_button.add_theme_color_override("font_disabled_color", UiKit.MUTED)
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button.accessibility_name = "Comprar %s nível %d" % [entry.get("name", ""), tier + 1]
	_button.disabled = Profile.money() < price
	_button.pressed.connect(func() -> void: buy.emit(slot, tier + 1, price))
	row.add_child(_button)


func _pips(tier: int, total: int) -> Control:
	var row := UiKit.box(false, 4)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in total:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(16, 10)
		pip.color = UiKit.YELLOW if i < tier else Color(UiKit.PAPER, 0.22)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pip)
	return row


## "+20% motor, +4% peso": diferença do próximo nível para o atual.
func _effect(next: Dictionary, now: Dictionary) -> String:
	var parts: Array[String] = []
	for key: String in next:
		var change := roundi((float(next[key]) / float(now.get(key, 1.0)) - 1.0) * 100.0)
		if change != 0:
			parts.append("%+d%% %s" % [change, EFFECTS.get(key, key)])
	return ", ".join(parts)
