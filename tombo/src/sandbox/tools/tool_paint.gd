class_name ToolPaint
extends SandboxTool
## Pintar. A cor é escolhida na paleta que o painel mostra.

const COLORS := ["#f4f1e8", "#2b303c", "#ff4d3d", "#ff8f3d", "#ffc21a", "#4fd17a", "#35c2ff", "#3d6bff", "#9a5cff", "#ff6fb5", "#8a5636"]

var color := "#35c2ff"


func _init() -> void:
	id = "paint"
	title = "Pintar"
	icon = "paint"
	hint = "Escolha a cor e toque no objeto"


func primary_label() -> String:
	return "Pintar"


func secondary_label() -> String:
	return "Original"


func set_color(html: String) -> void:
	color = html
	changed.emit()


func primary_pressed() -> void:
	_paint(color)


func secondary_pressed() -> void:
	_paint("")


func _paint(html: String) -> void:
	var list := need_targets()
	if not list.is_empty():
		apply_all("Pintar", list, func(e: Node3D) -> void: SandboxPaint.apply(e, html))
