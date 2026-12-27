class_name Sandbox
extends Node3D
## Modo livre com montagem: coloca cones, barreiras, veículos parados e pessoas à
## frente do carro para criar o próprio exercício. O que foi montado fica salvo
## por mapa.

const ITEMS := [
	{"id": "cone", "label": "Cone", "ahead": 3.0},
	{"id": "fila", "label": "Fila de cones", "ahead": 5.0},
	{"id": "barreira", "label": "Barreira", "ahead": 5.0},
	{"id": "carro", "label": "Carro parado", "ahead": 7.0},
	{"id": "moto", "label": "Moto parada", "ahead": 5.0},
	{"id": "pessoa", "label": "Pessoa", "ahead": 6.0},
]
const MAX_ITEMS := 60
const MAX_VEHICLES := 6            ## Cada veículo parado tem física de verdade.
const MAX_PEOPLE := 10

var session: Session
var _placed: Array[Dictionary] = []   ## {id, x, y, z, yaw, node}


func setup(s: Session) -> void:
	session = s
	for i: Dictionary in Save.read_json(_file()).get("items", []):
		_spawn(i.id, Vector3(i.x, i.y, i.z), i.yaw)


func _file() -> String:
	return "sandbox_%s.json" % session.config.map


func count() -> int:
	return _placed.size()


## Coloca o objeto à frente do veículo, virado como ele. Devolve "" ou o motivo de não caber.
func place(id: String) -> String:
	var def: Dictionary = {}
	for i: Dictionary in ITEMS:
		if i.id == id:
			def = i
	if def.is_empty():
		return "Objeto desconhecido."
	if _placed.size() >= MAX_ITEMS:
		return "Limite de %d objetos. Remova algum para continuar." % MAX_ITEMS
	if id in ["carro", "moto"] and _how_many(["carro", "moto"]) >= MAX_VEHICLES:
		return "Limite de %d veículos parados." % MAX_VEHICLES
	if id == "pessoa" and _how_many(["pessoa"]) >= MAX_PEOPLE:
		return "Limite de %d pessoas." % MAX_PEOPLE
	var v := session.vehicle
	var f := Vector3(-v.global_basis.z.x, 0, -v.global_basis.z.z).normalized()
	var p := v.front_point() + f * float(def.ahead)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 8.0, Layers.WORLD))
	if hit.is_empty():
		return "Não há chão firme ali."
	var yaw := atan2(-f.x, -f.z)
	if id == "fila":
		for k in 5:
			_spawn("cone", hit.position + f * 3.5 * k, yaw)
	else:
		_spawn(id, hit.position, yaw)
	_store()
	return ""


func undo() -> void:
	if _placed.is_empty():
		return
	_drop(_placed.pop_back())
	_store()


func clear() -> void:
	for i in _placed:
		_drop(i)
	_placed.clear()
	_store()


func _drop(i: Dictionary) -> void:
	if i.has("user"):
		session.users.remove(i.user)
	if is_instance_valid(i.node):
		(i.node as Node).queue_free()


func _how_many(ids: Array) -> int:
	return _placed.reduce(func(n: int, i: Dictionary) -> int: return n + int(i.id in ids), 0)


func _spawn(id: String, p: Vector3, yaw: float) -> void:
	var out := {"id": id, "x": p.x, "y": p.y, "z": p.z, "yaw": yaw}
	match id:
		"cone":
			var f := ExerciseField.new()
			add_child(f)
			f.build([p], [], {}, 1.0)
			out.node = f
		"barreira":
			out.node = _barrier(p, yaw)
		"carro", "moto":
			var v := SimVehicle.create("sedan_auto" if id == "carro" else "moto_street")
			add_child(v)
			v.place(Transform3D(Basis(Vector3.UP, yaw), p))
			v.handbrake = 1.0
			out.node = v
			var u := RoadUser.new()
			u.kind = &"car" if id == "carro" else &"moto"
			u.node = v
			u.pos = p
			u.forward = Vector3.FORWARD.rotated(Vector3.UP, yaw)
			u.half_len = v.size().z * 0.5
			u.half_width = v.size().x * 0.5
			u.parked = true
			session.users.add(u)
			out.user = u
		"pessoa":
			if session.people == null or not session.people.has_method("spawn_at"):
				return
			out.node = session.people.spawn_at(p)
	_placed.append(out)


## Barreira de obra listrada, fixa: bater nela conta como colisão.
func _barrier(p: Vector3, yaw: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.9, 0.35)
	shape.shape = box
	shape.position.y = 0.45
	b.add_child(shape)
	for k in 8:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.25, 0.9, 0.35)
		mi.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.92, 0.35, 0.05) if k % 2 == 0 else Color(0.94, 0.94, 0.94)
		mat.roughness = 0.7
		mi.material_override = mat
		mi.position = Vector3(-0.875 + 0.25 * k, 0.45, 0)
		b.add_child(mi)
	add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	return b


func _store() -> void:
	var items: Array = []
	for i in _placed:
		items.append({"id": i.id, "x": i.x, "y": i.y, "z": i.z, "yaw": i.yaw})
	Save.write_json(_file(), {"items": items})
