class_name RagdollModifier
extends SkeletonModifier3D
## Último modificador do esqueleto. No ragdoll, lê a pose animada como alvo dos
## músculos e escreve a pose física; ao levantar, mistura a pose congelada com
## a animação.

var ragdoll: Ragdoll

var _skel: Skeleton3D
var _order: Array[int] = []            # ossos físicos, pai -> filho
var _global: Array[Quaternion] = []    # rotação global calculada, por osso do esqueleto
var _phys: PackedInt32Array            # osso -> índice em ragdoll.bones, ou -1
var _mid_from := {}                    # osso intermediário -> [osso de baixo, osso de cima]
var _follow := false
var _capture := false
var _snapshot: Array[Quaternion] = []
var _snapshot_hip := Vector3.ZERO
var _blend_time := 0.0
var _blend_left := 0.0


func bind() -> void:
	_skel = ragdoll.actor.skeleton
	_phys.resize(_skel.get_bone_count())
	_phys.fill(-1)
	_global.resize(_skel.get_bone_count())
	for i in ragdoll.bones.size():
		_phys[ragdoll.bones[i].bone_idx] = i
	_mid_from = {
		_skel.find_bone("spine_02"): [_skel.find_bone("spine_01"), _skel.find_bone("spine_03")],
		_skel.find_bone("neck_01"): [_skel.find_bone("spine_03"), _skel.find_bone("Head")],
	}
	_order.clear()
	for b in _skel.get_bone_count():
		if _phys[b] >= 0 or _mid_from.has(b) or _skel.get_bone_name(b).begins_with("clavicle") or b == 0:
			_order.append(b)


func bone_world(idx: int) -> Transform3D:
	return ragdoll.actor.body_mod.bone_world(idx)


func bone_velocity(idx: int) -> Vector3:
	return ragdoll.actor.body_mod.bone_velocity(idx)


func start_following() -> void:
	_follow = true
	_blend_left = 0.0
	active = true


## Passa da pose física (corpos parados onde estão) para a animação em `time` s.
## O Actor pode ter mudado de lugar: a captura é feita no mundo, no próximo quadro.
func blend_out(time: float) -> void:
	_follow = false
	_capture = true
	_blend_time = time
	_blend_left = time
	active = true


func _process_modification_with_delta(delta: float) -> void:
	if _skel == null:
		return
	if _follow:
		ragdoll.reflex.pose(_skel)
		_read_targets()
		_write_physics()
	elif _blend_left > 0.0:
		if _capture:
			_take_snapshot()
		_blend_left -= delta
		var t := 1.0 - smoothstep(0.0, 1.0, _blend_left / _blend_time)
		for b in _snapshot.size():
			_skel.set_bone_pose_rotation(b, _snapshot[b].slerp(_skel.get_bone_pose_rotation(b), t))
		_skel.set_bone_pose_position(1, _snapshot_hip.lerp(_skel.get_bone_pose_position(1), t))
	else:
		active = false


func _take_snapshot() -> void:
	_capture = false
	var anim: Array[Quaternion] = []
	for b in _skel.get_bone_count():
		anim.append(_skel.get_bone_pose_rotation(b))
	var hip := _skel.get_bone_pose_position(1)
	_write_physics()
	_snapshot.clear()
	for b in _skel.get_bone_count():
		_snapshot.append(_skel.get_bone_pose_rotation(b))
		_skel.set_bone_pose_rotation(b, anim[b])
	_snapshot_hip = _skel.get_bone_pose_position(1)
	_skel.set_bone_pose_position(1, hip)


func _read_targets() -> void:
	for i in ragdoll.joints.size():
		var b := ragdoll.bones[i + 1]
		var a := ragdoll.bones[_parent_index(i + 1)]
		var qa := _skel.get_bone_global_pose(a.bone_idx).basis.get_rotation_quaternion()
		var qb := _skel.get_bone_global_pose(b.bone_idx).basis.get_rotation_quaternion()
		ragdoll.targets[i] = (qa.inverse() * qb).normalized()


var _parents: PackedInt32Array

func _parent_index(i: int) -> int:
	if _parents.size() != ragdoll.bones.size():
		_parents.resize(ragdoll.bones.size())
		for k in ragdoll.bones.size():
			_parents[k] = 0
			for m in ragdoll.bones.size():
				if ragdoll.bones[m].part.bone == ragdoll.bones[k].part.parent:
					_parents[k] = m
	return _parents[i]


func _write_physics() -> void:
	var inv := _skel.get_global_transform_interpolated().affine_inverse()
	var qi := inv.basis.get_rotation_quaternion()
	for b in _order:
		var p := _skel.get_bone_parent(b)
		var qp: Quaternion = _global[p] if p >= 0 else Quaternion.IDENTITY
		if _phys[b] >= 0:
			var xf := ragdoll.bones[_phys[b]].get_global_transform_interpolated()
			_global[b] = (qi * xf.basis.get_rotation_quaternion()).normalized()
			if _phys[b] == 0:
				var root := Transform3D(Basis(_global[0]), _skel.get_bone_pose_position(0))
				_skel.set_bone_pose_position(b, root.affine_inverse() * (inv * xf.origin))
			_skel.set_bone_pose_rotation(b, qp.inverse() * _global[b])
		elif _mid_from.has(b):
			# Osso sem corpo próprio: metade do caminho entre os vizinhos.
			var pair: Array = _mid_from[b]
			var lo := _delta(pair[0], inv, qi)
			var hi := _delta(pair[1], inv, qi)
			_global[b] = lo.slerp(hi, 0.5) * _skel.get_bone_global_rest(b).basis.get_rotation_quaternion()
			_skel.set_bone_pose_rotation(b, qp.inverse() * _global[b])
		elif b == 0:
			_global[0] = _skel.get_bone_rest(0).basis.get_rotation_quaternion()
			_skel.set_bone_pose_rotation(0, _global[0])
			_skel.set_bone_pose_position(0, Vector3.ZERO)
		else:
			_skel.set_bone_pose_rotation(b, _skel.get_bone_rest(b).basis.get_rotation_quaternion())
			_global[b] = qp * _skel.get_bone_pose_rotation(b)


## Quanto um osso físico girou em relação ao descanso, no espaço do esqueleto.
func _delta(bone: int, _inv: Transform3D, qi: Quaternion) -> Quaternion:
	var q := qi * ragdoll.bones[_phys[bone]].get_global_transform_interpolated().basis.get_rotation_quaternion()
	return (q * _skel.get_bone_global_rest(bone).basis.get_rotation_quaternion().inverse()).normalized()
