class_name SandboxReticle
extends Control
## Mira no centro da tela (o alvo de crash-test do Instituto) e o nome do que
## está nela.

const RADIUS := 11.0

var mode: SandboxMode

var _text := ""
var _hot := false
var _busy := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var e := mode.aim.entity
	var text := describe(e) if e and not mode.gun.is_holding() else ""
	if text != _text or (e != null) != _hot or mode.gun.is_holding() != _busy:
		_text = text
		_hot = e != null
		_busy = mode.gun.is_holding()
		queue_redraw()


static func describe(e: Node3D) -> String:
	if not is_instance_valid(e):
		return ""
	var out := "%s  ·  %s" % [SandboxItem.display_name(e), ToolScale.mass_text(SandboxItem.mass_of(e))]
	if SandboxItem.is_frozen(e):
		out += "  ·  congelado"
	if not SandboxItem.has_physics(e):
		out += "  ·  cenário"
	if not SandboxItem.is_solid(e):
		out += "  ·  sem colisão"
	return out


func _draw() -> void:
	var c := size * 0.5
	if _busy:
		draw_circle(c, 3.5, UiKit.CYAN)
		return
	var ink := Color(UiKit.INK, 0.65)
	var main := UiKit.CYAN if _hot else Color(UiKit.PAPER, 0.85)
	draw_arc(c, RADIUS, 0.0, TAU, 32, ink, 5.0, true)
	draw_arc(c, RADIUS, 0.0, TAU, 32, main, 2.4, true)
	for q: int in [0, 2]:
		var pts := PackedVector2Array([c])
		for i in 7:
			pts.append(c + Vector2.from_angle(PI * 0.5 * (q + i / 6.0)) * (RADIUS - 3.0))
		draw_colored_polygon(pts, main)
	if _text.is_empty():
		return
	var font := SandboxButton.BODY
	var w := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var at := c + Vector2(-w * 0.5, 44.0)
	draw_string_outline(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(UiKit.INK, 0.75))
	draw_string(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.PAPER)
