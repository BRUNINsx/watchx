extends RefCounted
## Lê art_src/world/layout/<mapa>.json e grava src/world/maps/<mapa>.tscn.
## Quem chama é build_map.gd.

const DIR := "res://src/world/maps/"

var _scene: Node3D
var _data: Dictionary
var _id := ""


func build(id: String) -> void:
	_id = id
	var path := ProjectSettings.globalize_path("res://").path_join("art_src/world/layout/%s.json" % id)
	_data = JSON.parse_string(FileAccess.get_file_as_string(path))
	_scene = Node3D.new()
	_scene.name = id.to_pascal_case()
	_scene.set_script(load("res://src/world/game_map.gd"))
	_scene.set("map_id", id)
	if _data.has("bounds"):
		var b: Array = _data.bounds
		_scene.set("bounds", AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5])))
	(load("res://src/world/builder/map_env.gd") as GDScript).call("add_to", _scene, _data)
	var mesh := (load(DIR + "%s/%s.glb" % [id, id]) as PackedScene).instantiate()
	mesh.name = "Mesh"
	_own(_scene, mesh)
	var fixed := _static_scene()
	_own(_scene, fixed)
	_markers()
	_props()
	var packed := PackedScene.new()
	packed.pack(_scene)
	print(id, ": ", error_string(ResourceSaver.save(packed, DIR + id + ".tscn")), " ",
		FileAccess.get_file_as_bytes(DIR + id + ".tscn").size() / 1024, " KB")
	_scene.free()


func _own(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	node.owner = _scene
	return node


## A colisão vai para um .scn binário: são muitos números.
func _static_scene() -> Node:
	var st := Node3D.new()
	st.name = "Static"
	for surface: String in _data.collision:
		var body := StaticBody3D.new()
		body.name = "Col_" + surface
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		body.set_meta("surface", "concrete" if surface == "limite" else surface)
		st.add_child(body)
		body.owner = st
		_shapes(st, body, _data.collision[surface])
	var packed := PackedScene.new()
	packed.pack(st)
	st.free()
	var path := DIR + "%s/estatico.scn" % _id
	ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	print("  estatico.scn ", FileAccess.get_file_as_bytes(path).size() / 1024, " KB")
	var node := (ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene).instantiate()
	node.name = "Static"
	return node


func _shapes(top: Node, body: StaticBody3D, src: Dictionary) -> void:
	var made := {}
	for b: Array in src.box:
		var size := Vector3(b[3], b[4], b[5])
		if not made.has(size):
			made[size] = BoxShape3D.new()
			made[size].size = size
		_shape(top, body, made[size], Transform3D(Basis(Quaternion(b[6], b[7], b[8], b[9]).normalized()), _v(b)))
	for h: Array in src.hull:
		var s := ConvexPolygonShape3D.new()
		s.points = _points(h)
		_shape(top, body, s, Transform3D())
	for m: Array in src.mesh:
		var s := ConcavePolygonShape3D.new()
		var pts := _points(m)
		# O Godot conta como frente o sentido horário; o glTF, o contrário.
		for i in range(0, pts.size(), 3):
			var t := pts[i + 1]
			pts[i + 1] = pts[i + 2]
			pts[i + 2] = t
		s.set_faces(pts)
		_shape(top, body, s, Transform3D())


func _shape(top: Node, body: Node, shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	body.add_child(cs)
	cs.owner = top


func _points(src: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in src:
		out.append(_v(p))
	return out


func _markers() -> void:
	var count := {}
	var points := _own(_scene, _named(Node3D.new(), "Points"))
	for m: Array in _data.markers:
		count[m[0]] = int(count.get(m[0], 0)) + 1
		var node := _own(points, _named(Marker3D.new(), "%s_%d" % [m[0], count[m[0]]])) as Marker3D
		node.transform = _xf(m[1], m[2])
		node.add_to_group(m[0], true)
	for z: Array in _data.zones:
		var zone := _own(points, _named(ZoneTrigger.new(), "Zone_" + String(z[0]))) as ZoneTrigger
		zone.zone_id = z[0]
		zone.transform = _xf(z[1], z[3])
		var cs := _own(zone, _named(CollisionShape3D.new(), "Shape")) as CollisionShape3D
		cs.shape = BoxShape3D.new()
		(cs.shape as BoxShape3D).size = _v(z[2])
	for l: Array in _data.ladders:
		var ladder := _own(points, _named(LadderArea.new(), "Ladder")) as LadderArea
		ladder.height = l[2]
		ladder.transform = _xf(l[0], l[1])
	for d: Array in _data.doors:
		var door := _own(_scene, _named(Door.new(), "Door")) as Door
		door.open_angle = deg_to_rad(d[2])
		door.transform = _xf(d[0], d[1])
	for s: Array in _data.seats:
		var seat := SeatPoint.add_to(points, _v(s[0]))
		seat.rotation.y = deg_to_rad(s[1])
		seat.owner = _scene
		seat.get_child(0).owner = _scene


	if _data.has("cable"):
		var cable := _own(_scene, _named(CableCar.new(), "CableCar")) as CableCar
		cable.points = _points(_data.cable.points)
		cable.side = _data.cable.side
		cable.cabins = _data.cable.cabins
	if _data.has("turbo"):
		var turbo := _own(_scene, _named(TurboTrack.new(), "Turbo")) as TurboTrack
		turbo.centers = _points(_data.turbo.centers)
		turbo.ups = _points(_data.turbo.ups)
		var box := BoxShape3D.new()
		box.size = _v(_data.turbo.size)
		_shape(_scene, turbo, box, Transform3D(Basis(), _v(_data.turbo.at)))
	if _data.has("fire"):
		var fire := _own(_scene, _named(MapFire.new(), "Fire")) as MapFire
		fire.spots = _points(_data.fire)


func _props() -> void:
	var node := _own(_scene, _named(MapProps.new(), "Props")) as MapProps
	node.entries = _data.props
	var plants := _own(_scene, _named(MapPlants.new(), "Plants")) as MapPlants
	for kind: String in _data.plants:
		var list := PackedFloat32Array()
		for p: Array in _data.plants[kind]:
			for i in 5:
				list.append(p[i])
		plants.plants[kind] = list


func _named(node: Node, title: String) -> Node:
	node.name = title
	return node


func _xf(p: Array, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), _v(p))


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
