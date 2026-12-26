class_name VehicleState
extends RefCounted
## Salvar e restaurar um veículo usando só tipos JSON.


static func xf_to_json(xf: Transform3D) -> Array:
	var q := xf.basis.get_rotation_quaternion()
	return [xf.origin.x, xf.origin.y, xf.origin.z, q.x, q.y, q.z, q.w]


static func xf_from_json(a: Variant) -> Transform3D:
	if a is not Array or (a as Array).size() < 7:
		return Transform3D.IDENTITY
	var q := Quaternion(a[3], a[4], a[5], a[6])
	return Transform3D(Basis(q.normalized() if q.length_squared() > 0.01 else Quaternion.IDENTITY), Vector3(a[0], a[1], a[2]))


static func save(v: Vehicle) -> Dictionary:
	var lv := v.linear_velocity
	var av := v.angular_velocity
	return {
		"id": v.vehicle_id,
		"transform": xf_to_json(v.global_transform),
		"velocity": [lv.x, lv.y, lv.z],
		"angular": [av.x, av.y, av.z],
		"setup": v.setup_data.duplicate(true),
		"damage": v.damage.to_json(),
		"dirt": v.trail.dirt,
	}


static func restore(v: Vehicle, s: Dictionary) -> void:
	if s.has("setup") and s.setup is Dictionary:
		v.apply_setup((s.setup as Dictionary).duplicate(true))
	if s.has("transform"):
		v.teleport(xf_from_json(s.transform))
	v.damage.from_json(s.get("damage", {}))
	v.trail.set_dirt(float(s.get("dirt", 0.0)))
	if s.has("velocity"):
		v.linear_velocity = VehicleSpec.vec(s.velocity)
		v.angular_velocity = VehicleSpec.vec(s.get("angular", [0, 0, 0]))
		v.pre_velocity = v.linear_velocity
