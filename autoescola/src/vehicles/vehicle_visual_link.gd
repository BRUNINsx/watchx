class_name VehicleVisualLink
extends Node
## Liga o corpo físico ao desenho (VehicleVisual): a cada quadro repassa rodas,
## luzes, volante e ponteiros. Sem o modelo (testes), nada disto existe.

const SCRIPT := "res://src/vehicles/visual/vehicle_visual.gd"

## Os testes de física desligam o desenho para medir só o movimento.
static var enabled := true

var body: DriveBody
var model: Node3D
var _map: Array[RoadWheel] = []       ## Roda física de cada roda do modelo.
var _spin := PackedFloat32Array()
var _travel := PackedFloat32Array()
var _doors: Array = []
var _door := -1.0
var _wiper := -1
var _lights := -1
var _parts: Dictionary = {}


static func available() -> bool:
	return enabled and ResourceLoader.exists(SCRIPT)


## Medidas do modelo, geradas junto com o GLB. {} se ainda não existir.
static func read_meta(model_name: String) -> Dictionary:
	var path := "res://assets/vehicles/%s.json" % model_name
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func setup(v: DriveBody, meta: Dictionary) -> void:
	body = v
	name = "VisualLink"
	var art: GDScript = load(SCRIPT)
	model = art.create(String(v.spec.id), 0) if art and art.can_instantiate() else null
	if model == null:
		push_warning("VehicleVisualLink: sem desenho para '%s'" % v.spec.id)
		set_process(false)
		return
	v.add_child(model)
	if model.has_method(&"set_school"):
		model.set_school(v.spec.get("school", false))
	var tail: Node3D = model.get(&"trailer")
	if tail and v.trailer_body:
		var pin: Array = (meta.get("trailer", {}) as Dictionary).get("kingpin", [0, 0, 0])
		if tail.get_parent():
			tail.get_parent().remove_child(tail)
		v.trailer_body.add_child(tail)
		tail.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, -float(pin[2])))
	_doors = meta.get("doors", [])
	for w: Dictionary in meta.get("wheels", []):
		_map.append(_nearest(w, meta))
	_spin.resize(_map.size())
	_travel.resize(_map.size())


func _nearest(w: Dictionary, meta: Dictionary) -> RoadWheel:
	var pos := Vector3(w.pos[0], w.pos[1], w.pos[2])
	var list := body.chassis.wheels
	if w.get("trailer", false) and body is ArticulatedBody:
		list = (body as ArticulatedBody).trailer.chassis.wheels
		pos.z -= float((meta.get("trailer", {}) as Dictionary).get("kingpin", [0, 0, 0])[2])
	var best: RoadWheel = list[0]
	for c in list:
		if c.anchor.distance_squared_to(pos) < best.anchor.distance_squared_to(pos):
			best = c
	return best


func part(part_name: StringName) -> Node3D:
	if not _parts.has(part_name):
		_parts[part_name] = model.part(part_name) if model else null
	return _parts[part_name]


func _process(_delta: float) -> void:
	var v := body
	for i in _map.size():
		_spin[i] = _map[i].angle
		_travel[i] = _map[i].travel
	model.set_wheels(v.steer_angle, _spin, _travel)
	model.set_steering_wheel(v.steer_angle / v.params.max_steer * v.params.wheel_turns * TAU if not v.is_moto() else v.steer_angle)
	model.set_needles(v.speed_kmh, v.rpm)
	var braking := v.input.brake > 0.03 or v.input.front_brake > 0.03 or v.regen > 0.7
	var back := v.gear < 0
	var code := v.headlight + (4 if braking else 0) + (8 if back else 0) + (v.blinker + 1) * 16 + (64 if v.hazard else 0)
	if code != _lights:
		_lights = code
		model.set_lights(v.headlight, braking, back, v.blinker, v.hazard)
	if v.wiper != _wiper:
		_wiper = v.wiper
		model.set_wiper(v.wiper)
	_move_doors(_delta)


## Em ônibus `door_open` são as portas de passageiros; nos outros, a do motorista.
func _move_doors(delta: float) -> void:
	var want := 1.0 if body.door_open else 0.0
	if _doors.is_empty() or _door == want:
		return
	_door = move_toward(maxf(_door, 0.0), want, delta * 1.6)
	var bus: bool = body.spec.model != "carreta" and (body.kind == &"bus" or body.kind == &"articulated")
	for i in _doors.size():
		var id := String(_doors[i])
		if (bus and id != "l") or (not bus and i == 0):
			model.set_door(id, _door)
