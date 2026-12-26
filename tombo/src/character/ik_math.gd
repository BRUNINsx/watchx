class_name IKMath
extends RefCounted
## Cinemática inversa de dois ossos no espaço do esqueleto, preservando a torção
## da animação de origem.

const SHOULDER_DROP := 0.34   # rad, com o braço todo caído


static func two_bone(skel: Skeleton3D, upper: int, lower: int, tip: int, target: Vector3, pole: Vector3,
		weight := 1.0, tip_rot: Variant = null) -> void:
	if weight <= 0.001:
		return
	var ga := skel.get_bone_global_pose(upper)
	var gb := skel.get_bone_global_pose(lower)
	var gc := skel.get_bone_global_pose(tip)
	target = gc.origin.lerp(target, weight)
	var la := ga.origin.distance_to(gb.origin)
	var lb := gb.origin.distance_to(gc.origin)
	var to := target - ga.origin
	var dist := clampf(to.length(), absf(la - lb) + 0.01, la + lb - 0.002)
	if to.length_squared() < 0.0001:
		return
	var dir := to.normalized()
	var perp := (pole - dir * pole.dot(dir))
	if perp.length_squared() < 0.0001:
		perp = (gb.origin - ga.origin) - dir * (gb.origin - ga.origin).dot(dir)
	perp = perp.normalized()
	var cos_a := clampf((la * la + dist * dist - lb * lb) / (2.0 * la * dist), -1.0, 1.0)
	var elbow := ga.origin + dir * la * cos_a + perp * la * sqrt(1.0 - cos_a * cos_a)
	var q1 := _arc(gb.origin - ga.origin, elbow - ga.origin)
	var c1 := ga.origin + q1 * (gc.origin - ga.origin)
	var q2 := _arc(c1 - elbow, ga.origin + dir * dist - elbow) * q1
	var parent := skel.get_bone_parent(upper)
	var qp := skel.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	var qa := q1 * ga.basis.get_rotation_quaternion()
	var qb := q2 * gb.basis.get_rotation_quaternion()
	var qc := gc.basis.get_rotation_quaternion()
	if tip_rot is Quaternion:
		qc = qc.slerp(tip_rot, weight)
	skel.set_bone_pose_rotation(upper, qp.inverse() * qa)
	skel.set_bone_pose_rotation(lower, qa.inverse() * qb)
	skel.set_bone_pose_rotation(tip, qb.inverse() * qc)


## Gira um osso por `q`, dado no espaço do esqueleto.
static func rotate_global(skel: Skeleton3D, bone: int, q: Quaternion) -> void:
	var parent := skel.get_bone_parent(bone)
	var qp := skel.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	skel.set_bone_pose_rotation(bone, (qp.inverse() * q * qp * skel.get_bone_pose_rotation(bone)).normalized())


## Braço caído leva a clavícula junto. No esqueleto da biblioteca o ombro fica 6 cm alto demais
## e, sem isso, o personagem parece encolhido. O braço mantém a direção da animação.
static func settle_shoulders(skel: Skeleton3D) -> void:
	var chest := skel.get_bone_global_pose(skel.find_bone("spine_03")).origin
	var up := (skel.get_bone_global_pose(skel.find_bone("neck_01")).origin - chest).normalized()
	for s: String in ["l", "r"]:
		var clavicle := skel.find_bone("clavicle_" + s)
		var arm := skel.find_bone("upperarm_" + s)
		var tip := skel.get_bone_global_pose(arm).origin
		var dir := (skel.get_bone_global_pose(skel.find_bone("lowerarm_" + s)).origin - tip).normalized()
		var drop := smoothstep(-0.25, 0.85, -dir.dot(up)) * SHOULDER_DROP
		if drop > 0.005:
			var axis := (tip - skel.get_bone_global_pose(clavicle).origin).cross(-up).normalized()
			rotate_global(skel, clavicle, Quaternion(axis, drop))
			rotate_global(skel, arm, Quaternion(axis, -drop))


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var f := from.normalized()
	var t := to.normalized()
	if f.dot(t) < -0.9999:
		return Quaternion(f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized(), PI)
	return Quaternion(f, t)
