class_name VehicleParts
extends RefCounted
## Peças destacáveis: firme -> frouxa (balança na dobradiça) -> arrancada.

enum State { FIRM, LOOSE, GONE }

## loose/off = golpe (m/s) que afrouxa e que arranca; axis/range = dobradiça.
const DEFAULTS := {
	&"bumper_f": {"loose": 4.5, "off": 9.0, "kg": 8.0, "sag": 0.12},
	&"bumper_r": {"loose": 4.5, "off": 9.0, "kg": 8.0, "sag": 0.12},
	&"hood": {"loose": 7.0, "off": 17.0, "kg": 14.0, "axis": Vector3.RIGHT, "range": Vector2(0.0, 1.25)},
	&"trunk": {"loose": 7.0, "off": 16.0, "kg": 14.0, "axis": Vector3.RIGHT, "range": Vector2(-1.35, 0.0)},
	&"door_l": {"loose": 6.5, "off": 13.0, "kg": 20.0, "axis": Vector3.UP, "range": Vector2(-1.2, 0.0)},
	&"door_r": {"loose": 6.5, "off": 13.0, "kg": 20.0, "axis": Vector3.UP, "range": Vector2(0.0, 1.2)},
	&"mirror_l": {"loose": 99.0, "off": 4.0, "kg": 1.2},
	&"mirror_r": {"loose": 99.0, "off": 4.0, "kg": 1.2},
	&"wing": {"loose": 5.0, "off": 9.0, "kg": 6.0, "sag": 0.2},
}
const WHEEL_KG := 17.0
## Vidro que gira junto com a peça e quebra quando ela é arrancada.
const PANES := {&"door_l": &"glass_l", &"door_r": &"glass_r"}

var vehicle: Vehicle
var states := {}
var _info := {}                      ## nome -> dados fundidos (padrão + vehicles.json)
var _wear := {}
var _angle := {}
var _speed := {}
var _swinging: Array[StringName] = []
var _pool := {}                      ## nome -> LoosePart
var _last_vel := Vector3.ZERO
var _door_time := 0.0
var _door: StringName


func _init(v: Vehicle) -> void:
	vehicle = v
	var custom: Dictionary = v.def.get("physics", {}).get("parts", {})
	for id: StringName in v.visual.parts:
		var d: Dictionary = (DEFAULTS.get(id, {"loose": 6.0, "off": 10.0, "kg": 8.0}) as Dictionary).duplicate()
		d.merge(custom.get(String(id), {}), true)
		if d.has("axis"):
			d.axis = VehicleSpec.vec(d.axis)
		if d.has("range") and d.range is Array:
			d.range = Vector2(d.range[0], d.range[1])
		d["pane"] = StringName(d.get("pane", PANES.get(id, &"")))
		_info[id] = d
		states[id] = State.FIRM
		_wear[id] = 0.0
		_angle[id] = 0.0
		_speed[id] = 0.0


func on_hit(hit: VehicleCrash.Hit) -> void:
	for id: StringName in states:
		if states[id] == State.GONE:
			continue
		var info: Dictionary = vehicle.visual.parts[id]
		var half: Vector3 = info.size * 0.5
		# Distância até a caixa da peça, não até o centro dela.
		var gap: Vector3 = (hit.local - (info.center as Vector3)).abs() - half
		var d: float = gap.max(Vector3.ZERO).length()
		var near := clampf(1.0 - d / (0.45 + hit.full * 0.025), 0.0, 1.0)
		if near <= 0.0:
			continue
		_wear[id] += hit.full * near / sqrt(vehicle.spec.armor)
		var limits: Dictionary = _info[id]
		if _wear[id] >= limits.off:
			detach(id, hit.normal * hit.full * 0.18, hit.before)
		elif _wear[id] >= limits.loose and states[id] == State.FIRM:
			_loosen(id)


func _loosen(id: StringName) -> void:
	states[id] = State.LOOSE
	if id not in _swinging:
		_swinging.append(id)
	if _info[id].has("sag"):
		_angle[id] = float(_info[id].sag) * (1.0 if randf() < 0.5 else -1.0)
	vehicle.visual.refresh_split(self)


## Arranca a peça e a joga com a velocidade do ponto onde ela estava.
func detach(id: StringName, kick := Vector3.ZERO, before := Vector3.INF) -> void:
	if states.get(id, State.GONE) == State.GONE:
		return
	states[id] = State.GONE
	_swinging.erase(id)
	var info: Dictionary = vehicle.visual.parts[id]
	var node: MeshInstance3D = info.node
	if vehicle.is_inside_tree():
		var spin := vehicle.angular_velocity + Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6))
		_throw(id, node, info.size, info.center - info.rest.origin, float(_info[id].kg), node.global_transform, kick, spin, before)
	vehicle.visual.refresh_split(self)
	if _info[id].pane != &"":
		vehicle.damage.glass.shatter(_info[id].pane, vehicle.linear_velocity)
	_announce(id, vehicle.global_transform * info.center if vehicle.is_inside_tree() else Vector3.ZERO)


func drop_wheel(i: int, before := Vector3.ZERO) -> void:
	var id := VehicleDamage.WHEEL_NAMES[i]
	var node := vehicle.visual.wheel_node(i)
	if node == null:
		return
	node.visible = false
	if vehicle.is_inside_tree():
		var w := vehicle.dynamics.wheels[i]
		var out := vehicle.global_basis.x * w.side * 2.5 + vehicle.global_basis.y * 1.5
		var spin := vehicle.global_basis.x * -w.spin
		var size := Vector3(vehicle.spec.wheel_width, w.radius * 2.0, w.radius * 2.0)
		_throw(id, node, size, Vector3.ZERO, WHEEL_KG * sqrt(vehicle.spec.mass / 1000.0), node.global_transform, out, spin, before * 0.6)
		_announce(id, node.global_position)


func _throw(id: StringName, node: MeshInstance3D, size: Vector3, center: Vector3, kg: float, xf: Transform3D, kick: Vector3, spin: Vector3, before: Vector3) -> void:
	var piece: LoosePart = _pool.get(id)
	if piece == null or not is_instance_valid(piece):
		piece = LoosePart.new()
		_pool[id] = piece
	piece.retire()
	var now := vehicle.linear_velocity
	# A peça conserva parte do embalo que o carro perdeu no muro.
	var vel := now.lerp(before, 0.45) if before.is_finite() else now
	vel += vehicle.angular_velocity.cross(xf * center - vehicle.global_transform * vehicle.spec.com) + kick
	piece.launch(vehicle, id, node, size, center, kg, xf, vel, spin)
	refresh_exclusions()


func _announce(id: StringName, at: Vector3) -> void:
	vehicle.part_lost.emit(id)
	var info := Impact.make(Impact.Kind.PART_LOST, at, vehicle.linear_velocity.length(), 0.0, vehicle)
	info.material = &"metal"
	info.tag = id
	Events.impact.emit(info)


## As rodas não podem apoiar na peça que acabou de sair de baixo do carro.
func refresh_exclusions() -> void:
	var rids: Array[RID] = [vehicle.get_rid()]
	for id: StringName in _pool:
		var p: LoosePart = _pool[id]
		if is_instance_valid(p) and p.still_excepted():
			rids.append(p.get_rid())
	vehicle.dynamics.set_ray_exclusions(rids)


## Porta abre e fecha quando alguém entra ou sai.
func swing_door(id: StringName) -> void:
	if states.get(id, State.GONE) == State.FIRM:
		_door = id
		_door_time = 0.75
		var at := vehicle.global_position + Vector3.UP * 0.8
		Sfx.play_3d("porta_abrir", at)
		vehicle.get_tree().create_timer(0.6, false).timeout.connect(func() -> void: Sfx.play_3d("porta_fechar", at))
		vehicle.visual.refresh_split(self)


func is_split() -> bool:
	if _door_time > 0.0:
		return true
	for id: StringName in states:
		if states[id] != State.FIRM:
			return true
	return false


func process(delta: float) -> void:
	if _door_time > 0.0:
		_door_time -= delta
		var open := sin(clampf(_door_time / 0.75, 0.0, 1.0) * PI)
		var reach: Vector2 = _info[_door].range
		_pose(_door, (reach.x if absf(reach.x) > absf(reach.y) else reach.y) * 0.8 * open)
		if _door_time <= 0.0:
			_pose(_door, 0.0)
			vehicle.visual.refresh_split(self)
	if _swinging.is_empty() or vehicle.sleeping:
		return
	# Pêndulo em cada dobradiça: gravidade aparente (o carro acelera) mais vento.
	var inv := vehicle.global_basis.inverse()
	var vel := vehicle.linear_velocity
	var pull := inv * (Vector3.DOWN * 9.8 - (vel - _last_vel) / delta).limit_length(80.0)
	_last_vel = vel
	var wind := inv * -vel
	pull += wind * wind.length() * 0.035
	for id in _swinging:
		_swing(id, pull, delta)


func _swing(id: StringName, pull: Vector3, delta: float) -> void:
	var d: Dictionary = _info[id]
	if d.has("sag"):
		# Para-choque pendurado: treme com a suspensão.
		var sag: float = d.sag
		var end := signf(_angle[id])
		var a_sag := absf(_angle[id])
		_speed[id] = (_speed[id] + ((sag - a_sag) * 140.0 - (pull.y + 9.8) * 0.2) * delta) * 0.93
		_angle[id] = end * clampf(a_sag + _speed[id] * delta, sag * 0.4, sag * 2.0)
		_pose(id, _angle[id])
		return
	var axis: Vector3 = d.axis
	var limits: Vector2 = d.range
	var info: Dictionary = vehicle.visual.parts[id]
	var arm: Vector3 = (info.center - info.rest.origin).rotated(axis, _angle[id])
	var torque := arm.cross(pull).dot(axis) / maxf(arm.length_squared(), 0.05)
	_speed[id] = (_speed[id] + torque * delta) * (1.0 - 1.6 * delta)
	var a: float = _angle[id] + _speed[id] * delta
	if a < limits.x or a > limits.y:
		a = clampf(a, limits.x, limits.y)
		_speed[id] *= -0.3
	_angle[id] = a
	_pose(id, a)
	# Capô aberto em alta velocidade acaba indo embora com o vento.
	if absf(a) > 1.0 and vehicle.linear_velocity.length() > 24.0:
		_wear[id] += delta * 4.0
		if _wear[id] > d.off:
			detach.call_deferred(id, Vector3.UP * 2.0)


func _pose(id: StringName, a: float) -> void:
	var info: Dictionary = vehicle.visual.parts[id]
	var node: MeshInstance3D = info.node
	var rest: Transform3D = info.rest
	if absf(a) < 0.0001:
		node.transform = rest
	elif _info[id].has("sag"):
		# Gira em torno da ponta que ainda está presa.
		var pivot := Vector3(info.size.x * 0.45 * -signf(a), 0, 0)
		node.transform = rest * Transform3D(Basis(), pivot) * Transform3D(Basis(Vector3.BACK, -a), Vector3.ZERO) * Transform3D(Basis(), -pivot)
	else:
		node.transform = rest * Transform3D(Basis(_info[id].axis, a), Vector3.ZERO)
	var pane: Dictionary = vehicle.visual.panes.get(_info[id].pane, {})
	if not pane.is_empty():
		(pane.node as Node3D).transform = node.transform * rest.affine_inverse()


func restore() -> void:
	for id: StringName in states:
		states[id] = State.FIRM
		_wear[id] = 0.0
		_angle[id] = 0.0
		_speed[id] = 0.0
		_pose(id, 0.0)
	_swinging.clear()
	for id: StringName in _pool:
		if is_instance_valid(_pool[id]):
			(_pool[id] as LoosePart).retire()
	for i in 4:
		var node := vehicle.visual.wheel_node(i)
		if node:
			node.visible = true
	refresh_exclusions()
	vehicle.visual.refresh_split(self)


func free_loose() -> void:
	for id: StringName in _pool:
		if is_instance_valid(_pool[id]):
			_pool[id].queue_free()
	_pool.clear()


func to_json() -> Dictionary:
	var out := {}
	for id: StringName in states:
		if states[id] != State.FIRM or _wear[id] > 0.0:
			var entry := {"state": states[id], "wear": _wear[id], "angle": _angle[id]}
			out[String(id)] = entry
	for id: StringName in _pool:
		var p: LoosePart = _pool[id]
		if is_instance_valid(p) and p.active and p.is_inside_tree():
			var entry: Dictionary = out.get(String(id), {})
			entry["at"] = VehicleState.xf_to_json(p.global_transform)
			out[String(id)] = entry
	return out


func from_json(d: Dictionary) -> void:
	for key: String in d:
		var id := StringName(key)
		var entry: Dictionary = d[key]
		if states.has(id):
			_wear[id] = float(entry.get("wear", 0.0))
			_angle[id] = float(entry.get("angle", 0.0))
			states[id] = int(entry.get("state", 0))
			if states[id] == State.LOOSE:
				_swinging.append(id)
				_pose(id, _angle[id])
		if entry.has("at") and vehicle.is_inside_tree():
			_restore_loose(id, VehicleState.xf_from_json(entry.at))
	for i in 4:
		var node := vehicle.visual.wheel_node(i)
		if node:
			node.visible = vehicle.dynamics.wheels[i].attached
	vehicle.visual.refresh_split(self)


func _restore_loose(id: StringName, at: Transform3D) -> void:
	if vehicle.visual.parts.has(id):
		var info: Dictionary = vehicle.visual.parts[id]
		_throw(id, info.node, info.size, info.center - info.rest.origin, float(_info[id].kg), at, Vector3.ZERO, Vector3.ZERO, Vector3.INF)
	else:
		var i := VehicleDamage.WHEEL_NAMES.find(id)
		if i < 0 or vehicle.visual.wheel_node(i) == null:
			return
		var r := vehicle.spec.wheel_radius
		_throw(id, vehicle.visual.wheel_node(i), Vector3(vehicle.spec.wheel_width, r * 2, r * 2), Vector3.ZERO, WHEEL_KG, at, Vector3.ZERO, Vector3.ZERO, Vector3.INF)
	var piece: LoosePart = _pool[id]
	piece.global_transform = at
	piece.linear_velocity = Vector3.ZERO
	piece.angular_velocity = Vector3.ZERO
	piece.reset_physics_interpolation()
