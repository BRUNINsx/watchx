class_name ArticulatedBody
extends DriveBody
## Cavalo + semirreboque ou ônibus articulado: dois corpos ligados por junta no
## pino. Dar ré dobra o conjunto de verdade; o atrito da quinta roda deixa a
## dobra lenta o bastante para corrigir no volante.

var trailer: TrailerBody
var joint: PinJoint3D
var _max_angle := 1.4
var _friction := 7000.0


func attach(t: TrailerBody) -> void:
	trailer = t
	trailer_body = t
	add_child(t)
	var tp: Dictionary = spec.physics.trailer
	_max_angle = deg_to_rad(tp.get("max_angle", 80.0))
	_friction = tp.get("friction", 7000.0)
	t.add_collision_exception_with(self)
	add_collision_exception_with(t)
	t.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, params.hitch.z))
	joint = PinJoint3D.new()
	joint.name = "Pino"
	joint.position = params.hitch
	joint.exclude_nodes_from_collision = true
	joint.solver_priority = 4
	add_child(joint)
	joint.node_a = joint.get_path_to(self)
	joint.node_b = joint.get_path_to(t)


func _total_mass() -> float:
	return mass + trailer.mass if trailer else mass


func _extra_torque(xf: Transform3D, _vel: Vector3, ang: Vector3, dt: float) -> Vector3:
	var txf := trailer.global_transform
	var up := xf.basis.y
	var a := xf.basis.z
	var b := txf.basis.z
	hitch_angle = atan2(a.cross(b).dot(up), a.dot(b))
	var rel := (trailer.angular_velocity - ang).dot(up)
	# Atrito da quinta roda (ou amortecedor da sanfona) e batente da dobra.
	var yaw := -_friction * clampf(rel * 6.0, -1.0, 1.0) - _friction * 4.0 * rel
	var over := absf(hitch_angle) - _max_angle
	if over > 0.0:
		yaw -= signf(hitch_angle) * minf(over * 40.0, 6.0) * _friction * 6.0 + rel * _friction * 12.0
	# A quinta roda também passa rolagem: o reboque não tomba sozinho.
	var axis := -b
	var roll_t := txf.basis.x.y
	var roll_c := xf.basis.x.y * cos(hitch_angle) - a.y * sin(hitch_angle)
	var roll := (roll_t - roll_c) * trailer.mass * 9.8 * 1.2 - (trailer.angular_velocity - ang).dot(axis) * trailer.mass * 0.6
	var on_trailer := up * yaw + axis * roll
	trailer.pull_along(_space, _brake, handbrake, on_trailer, dt)
	return -on_trailer


func _check_fall(xf: Transform3D, dt: float) -> void:
	super(xf, dt)
	if not fallen and trailer.global_basis.y.y < 0.35:
		_fall()


func place(xf: Transform3D) -> void:
	super(xf)
	var at := xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, params.hitch.z))
	trailer.linear_velocity = Vector3.ZERO
	trailer.angular_velocity = Vector3.ZERO
	trailer.global_transform = at
	trailer.chassis.reset()
	trailer.reset_physics_interpolation()
	hitch_angle = 0.0


func rear_point() -> Vector3:
	var p := trailer.params
	return trailer.global_transform * Vector3(0, 0, p.body_z + p.size.z * 0.5)


## Os 4 cantos do cavalo e depois os 4 do reboque.
func corners() -> PackedVector3Array:
	var out := corners_of(global_transform, params)
	out.append_array(corners_of(trailer.global_transform, trailer.params))
	return out
