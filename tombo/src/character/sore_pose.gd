class_name SorePose
extends RefCounted
## Depois do tombo: em pé, com a mão onde dói, curvado e mancando da perna atingida.

const TIME := 7.0

var region: StringName = &""
var left := 0.0

var _w := 0.0
var _limp := 0.0


func start(where: StringName, how_bad: float) -> void:
	region = where
	left = TIME * clampf(how_bad, 0.3, 1.0)


func clear() -> void:
	left = 0.0
	_w = 0.0


## Altera a pose animada. Antes de os pés serem plantados.
func apply(mod: BodyModifier, skel: Skeleton3D, delta: float) -> void:
	var a := mod.actor
	var speed := a.locomotion.speed()
	var free := a.mode == Actor.Mode.CONTROLLED and a.is_on_floor() and a.locomotion.stance == Locomotion.Stance.STAND
	_w = move_toward(_w, 1.0 if left > 0.0 and free else 0.0, delta * 2.2)
	if _w <= 0.0:
		return
	var w := smoothstep(0.0, 1.0, _w)
	var leg := PainSpot.is_leg(region)
	for n: String in ["spine_01", "spine_02"]:
		IKMath.rotate_global(skel, skel.find_bone(n), Quaternion(Vector3.RIGHT, (0.07 if leg else 0.12) * w))
	if leg:
		_favor(skel, w, speed)
	# Correndo de verdade os braços voltam à corrida.
	var hold := w * (1.0 - smoothstep(4.0, 6.0, speed))
	if hold < 0.02 or not mod.hand_target.is_empty():
		return
	var frame := func(bone: String) -> Transform3D:
		var i := skel.find_bone(bone)
		var xf := skel.get_bone_global_pose(i)
		return Transform3D(xf.basis.orthonormalized() * skel.get_bone_global_rest(i).basis.orthonormalized().inverse(), xf.origin)
	var spots := PainSpot.hands(region, frame, false)
	for s: String in spots:
		IKMath.two_bone(skel, skel.find_bone("upperarm_" + s), skel.find_bone("lowerarm_" + s), skel.find_bone("hand_" + s),
			spots[s], Vector3(1.0 if s == "l" else -1.0, -0.6, -0.5), hold)


## O corpo tomba para o lado bom enquanto o pé ruim está no chão.
func _favor(skel: Skeleton3D, w: float, speed: float) -> void:
	var bad := "l" if String(region).ends_with("_e") else "r"
	var good := "r" if bad == "l" else "l"
	var lift := skel.get_bone_global_pose(skel.find_bone("foot_" + good)).origin.y - skel.get_bone_global_pose(skel.find_bone("foot_" + bad)).origin.y
	var on_bad := smoothstep(-0.02, 0.1, lift) if speed > 0.4 else 0.5
	_limp = lerpf(_limp, on_bad, 0.35)
	var side := 1.0 if bad == "l" else -1.0
	for n: String in ["spine_01", "spine_03"]:
		IKMath.rotate_global(skel, skel.find_bone(n), Quaternion(Vector3.BACK, side * (0.04 - 0.14 * _limp) * w))
	IKMath.rotate_global(skel, skel.find_bone("spine_01"), Quaternion(Vector3.RIGHT, 0.12 * _limp * w))
