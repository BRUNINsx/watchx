class_name SandboxCard
extends BaseButton
## Cartão do catálogo: miniatura e nome.

const SIZE := Vector2(142, 138)

var item: Dictionary = {}
var texture: Texture2D
var lit := false


func setup(new_item: Dictionary) -> void:
	item = new_item
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_texture(t: Texture2D) -> void:
	texture = t
	queue_redraw()


func _draw() -> void:
	var down := get_draw_mode() == DRAW_PRESSED
	var area := Rect2(Vector2.ZERO, size)
	draw_style_box(SandboxButton._box(UiKit.PANEL_HI if down else UiKit.PANEL, 1.0), area)
	var picture := Rect2(4, 4, size.x - 8.0, (size.x - 8.0) * 0.75)
	if texture:
		draw_texture_rect(texture, picture, false)
	else:
		SandboxIcons.draw(self, "spawn", picture.grow(-28), Color(UiKit.MUTED, 0.35))
	var label: String = item.get("name", "")
	var font := SandboxButton.BODY
	var font_size := 16
	while font_size > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > size.x - 10.0:
		font_size -= 1
	draw_string(font, Vector2(5, size.y - 11), label, HORIZONTAL_ALIGNMENT_CENTER, size.x - 10.0, font_size, UiKit.PAPER)
	if lit or has_focus():
		draw_style_box(SandboxButton._focus_box() if has_focus() else _lit_box(), area)


static func _lit_box() -> StyleBoxFlat:
	if not SandboxButton._boxes.has("card"):
		var s := SandboxButton._focus_box().duplicate() as StyleBoxFlat
		s.border_color = UiKit.CYAN
		SandboxButton._boxes["card"] = s
	return SandboxButton._boxes["card"]
