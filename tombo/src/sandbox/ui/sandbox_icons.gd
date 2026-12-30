class_name SandboxIcons
extends RefCounted
## Ícones do Sandbox numa textura só (menos trocas de desenho). Cada um ocupa uma
## célula de icons.svg, na ordem da lista.

const SHEET := preload("res://src/sandbox/ui/icons.svg")
const COLUMNS := 8
const ORDER := [
	"gun", "spawn", "select", "move", "rotate", "scale", "duplicate", "paint",
	"trash", "freeze", "thaw", "physics", "collision", "weld", "rope", "elastic",
	"hinge", "axle", "impulse", "explode", "undo", "fly", "scenes", "world",
	"catalog", "grid", "tilt", "align", "up", "down", "right", "far",
	"near", "throw", "snap", "axis", "power", "reverse", "area", "one",
	"close", "search", "check", "possess", "ragdoll", "stand", "pose", "seat",
	"drive", "wrench", "flip", "unlink", "save", "stop", "plus", "mind",
	"pistol",
]


static func has(icon: String) -> bool:
	return ORDER.has(icon)


## Desenha centrado em `rect`, no maior quadrado que couber.
static func draw(on: CanvasItem, icon: String, rect: Rect2, color: Color) -> void:
	var i := ORDER.find(icon)
	if i < 0:
		return
	var cell := float(SHEET.get_width()) / COLUMNS
	var source := Rect2(Vector2(i % COLUMNS, i / COLUMNS) * cell, Vector2.ONE * cell)
	var side := minf(rect.size.x, rect.size.y)
	var at := rect.get_center() - Vector2.ONE * side * 0.5
	on.draw_texture_rect_region(SHEET, Rect2(at.round(), Vector2.ONE * side), source, color)
