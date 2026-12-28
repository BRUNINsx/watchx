class_name MiniMap
extends Control
## Mapa pequeno com o caminho pintado. As ruas viram uma malha só, montada uma vez;
## andar é mover essa malha, não redesenhar.

const SIDE := 150.0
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
	var roads := MeshInstance2D.new()
	roads.mesh = ribbons(s.net.lanes)
	roads.modulate = Color("8f9a96")
	_streets.add_child(roads)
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


## Todas as faixas numa malha: uma Line2D por faixa custava uns 400 desenhos na cidade.
static func ribbons(lanes: Array[RoadLane]) -> ArrayMesh:
	var verts := PackedVector2Array()
	var index := PackedInt32Array()
	for l in lanes:
		var pts := thin(flat(l.pts))
		for i in pts.size():
			var before := pts[i] - pts[maxi(i - 1, 0)]
			var after := pts[mini(i + 1, pts.size() - 1)] - pts[i]
			var side := (before.normalized() + after.normalized()).normalized().orthogonal() * (l.width + 0.6) * 0.5
			var k := verts.size()
			verts.append(pts[i] + side)
			verts.append(pts[i] - side)
			if i > 0:
				index.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	if not verts.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Tira os pontos do meio de cada trecho reto.
static func thin(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		if i == 0 or i == pts.size() - 1 or absf((pts[i] - out[-1]).angle_to(pts[i + 1] - pts[i])) > 0.02:
			out.append(pts[i])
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
