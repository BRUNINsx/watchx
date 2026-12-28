class_name MiniMap
extends Control
## Mapa pequeno com o caminho pintado. As ruas viram um desenho só, montado uma vez;
## andar é mover esse desenho, não redesenhar.

const SIDE := 164.0
const ZOOM := 0.62                 ## px por metro

var session: Session
var guide: RouteGuide
var _streets := Node2D.new()
var _way := Line2D.new()
var _path := PackedInt32Array()


func setup(s: Session) -> void:
	session = s
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = custom_minimum_size
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_streets)
	for l in s.net.lanes:
		var line := Line2D.new()
		line.points = flat(l.pts)
		line.width = l.width + 0.6
		line.default_color = Color("8f9a96")
		_streets.add_child(line)
	_way.width = 7.0
	_way.default_color = Color("38b27f")
	_way.joint_mode = Line2D.LINE_JOINT_ROUND
	_streets.add_child(_way)
	var me := Polygon2D.new()
	me.polygon = PackedVector2Array([Vector2(0, -13), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)])
	me.color = Ui.YELLOW
	me.position = Vector2(SIDE * 0.5, SIDE * 0.62)
	add_child(me)


static func flat(pts: PackedVector3Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(p.x, p.z))
	return out


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or session.vehicle == null:
		return
	var v := session.vehicle
	var f := -v.global_basis.z
	var turn := -Vector2(f.x, f.z).angle() - PI * 0.5
	_streets.transform = Transform2D(turn, Vector2.ONE * ZOOM, 0.0, Vector2(SIDE * 0.5, SIDE * 0.62)) * Transform2D(0.0, -Vector2(v.global_position.x, v.global_position.z))
	if guide and guide.path != _path:
		_path = guide.path.duplicate()
		var all := PackedVector2Array()
		for id in _path:
			all.append_array(flat(session.net.lanes[id].pts))
		_way.points = all
	_way.visible = guide != null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ui.NIGHT, 0.88))
