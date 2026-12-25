class_name ShapeBatch
extends RefCounted
## Junta formas lisas numa malha só. No Godot cada draw_circle/draw_arc/draw_line
## é uma chamada de desenho; aqui o desenho inteiro é uma. A borda macia (AA) sai
## de um anel transparente em volta, como o motor faz.

const SOFT := 0.6                    ## metade da borda macia, em px da interface

var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _index := PackedInt32Array()

static var _arcs := {}               # segmentos -> direções de um círculo


func capsule(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var dirs := _circle(16)
	var turn := (b - a).angle() if a != b else 0.0
	var x := Vector2.from_angle(turn)
	var y := Vector2(-x.y, x.x)
	var r := width * 0.5
	var outline := PackedVector2Array()
	var normals := PackedVector2Array()
	# Meia-volta da ponta `a` (de +y a -y passando por trás) e meia da ponta `b`.
	for k in 18:
		var end := a if k < 9 else b
		var d: Vector2 = dirs[(k + 4) % 16] if k < 9 else dirs[(k + 3) % 16]
		var n := x * d.x + y * d.y
		outline.append(end + n * r)
		normals.append(n)
	_convex(outline, normals, color)


func circle(c: Vector2, r: float, color: Color, segments := 32) -> void:
	var dirs := _circle(segments)
	var outline := PackedVector2Array()
	for d in dirs:
		outline.append(c + d * r)
	_convex(outline, dirs, color)


## Arco com espessura; de 0 a TAU fecha o anel.
func arc(c: Vector2, r: float, from: float, to: float, segments: int, color: Color, width: float) -> void:
	var clear := Color(color, 0.0)
	var h := width * 0.5
	for k in segments + 1:
		var d := Vector2.from_angle(lerpf(from, to, float(k) / segments))
		var base := _points.size()
		_points.append_array([c + d * (r - h - SOFT), c + d * (r - h + SOFT), c + d * (r + h - SOFT), c + d * (r + h + SOFT)])
		_colors.append_array([clear, color, color, clear])
		if k < segments:
			for e in 3:
				_quad(base + e, base + e + 1, base + e + 5, base + e + 4)


func line(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var clear := Color(color, 0.0)
	var n := (b - a).orthogonal().normalized()
	var h := width * 0.5
	var base := _points.size()
	for p: Vector2 in [a, b]:
		_points.append_array([p - n * (h + SOFT), p - n * (h - SOFT), p + n * (h - SOFT), p + n * (h + SOFT)])
		_colors.append_array([clear, color, color, clear])
	for e in 3:
		_quad(base + e, base + e + 1, base + e + 5, base + e + 4)


## Chamar dentro de _draw(): entrega tudo ao item, na ordem em que entrou.
func flush(item: CanvasItem) -> void:
	if not _index.is_empty():
		RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), _index, _points, _colors)
	_points.clear()
	_colors.clear()
	_index.clear()


func _convex(outline: PackedVector2Array, normals: PackedVector2Array, color: Color) -> void:
	var clear := Color(color, 0.0)
	var base := _points.size()
	var n := outline.size()
	for k in n:
		_points.append(outline[k] - normals[k] * SOFT)
		_points.append(outline[k] + normals[k] * SOFT)
		_colors.append(color)
		_colors.append(clear)
	for k in n:
		var a := base + k * 2
		var b := base + (k + 1) % n * 2
		_quad(a, a + 1, b + 1, b)
		if k > 1:
			_index.append_array([base, base + (k - 1) * 2, a])


func _quad(a: int, b: int, c: int, d: int) -> void:
	_index.append_array([a, b, c, a, c, d])


static func _circle(segments: int) -> PackedVector2Array:
	if not _arcs.has(segments):
		var out := PackedVector2Array()
		for k in segments:
			out.append(Vector2.from_angle(TAU * k / segments))
		_arcs[segments] = out
	return _arcs[segments]
