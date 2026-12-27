class_name HumanPose
extends SkeletonModifier3D
## Ajustes por cima da animação: ombros, postura do idoso, olhar e as mãos e
## pés presos ao guidão ou ao volante.

## Pontos no espaço do Human: hand_l, hand_r, foot_l, foot_r.
var grips := {}
var stoop := 0.0                    ## Curvatura do tronco (rad).
var lean := 0.0                     ## Tronco à frente (pilotando).
var look := Vector2.ZERO            ## Para onde a cabeça olha: x = lado (+ esquerda), y = baixo.
var human: Node3D

var _b := {}
var _spine: PackedInt32Array


func _ready() -> void:
	var sk := get_skeleton()
	for n: String in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]:
		_b[n] = sk.find_bone(n)
	for s: String in ["l", "r"]:
		for n: String in ["clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot"]:
			_b[n + "_" + s] = sk.find_bone(n + "_" + s)
	_spine = PackedInt32Array([_b.spine_01, _b.spine_02, _b.spine_03])


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty():
		return
	var bend := stoop + lean
	if bend != 0.0:
		for b in _spine:
			IKMath.rotate_global(sk, b, Quaternion(Vector3.RIGHT, bend / 3.0))
		IKMath.rotate_global(sk, _b.neck_01, Quaternion(Vector3.RIGHT, -bend * 0.7))
	var chest := sk.get_bone_global_pose(_b.spine_03).origin
	var up := (sk.get_bone_global_pose(_b.neck_01).origin - chest).normalized()
	IKMath.settle_shoulder(sk, _b.clavicle_l, _b.upperarm_l, _b.lowerarm_l, up)
	IKMath.settle_shoulder(sk, _b.clavicle_r, _b.upperarm_r, _b.lowerarm_r, up)
	if absf(look.x) > 0.02 or absf(look.y) > 0.02:
		IKMath.rotate_global(sk, _b.neck_01, Quaternion(Vector3.UP, look.x * 0.4))
		IKMath.rotate_global(sk, _b.Head, Quaternion(Vector3.UP, look.x * 0.6))
		IKMath.rotate_global(sk, _b.Head, Quaternion(Vector3.RIGHT, look.y))
	if not grips.is_empty():
		var inv := sk.global_transform.affine_inverse() * human.global_transform
		for s: String in ["l", "r"]:
			var side := 1.0 if s == "l" else -1.0
			if grips.has("hand_" + s):
				IKMath.two_bone(sk, _b["upperarm_" + s], _b["lowerarm_" + s], _b["hand_" + s], inv * (grips["hand_" + s] as Vector3), Vector3(0.7 * side, -0.9, -0.2))
			if grips.has("foot_" + s):
				IKMath.two_bone(sk, _b["thigh_" + s], _b["calf_" + s], _b["foot_" + s], inv * (grips["foot_" + s] as Vector3), Vector3(0.35 * side, 0.5, 1.0))
