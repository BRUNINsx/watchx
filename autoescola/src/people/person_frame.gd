class_name PersonFrame
extends RefCounted
## Os 16 ossos da pessoa e suas medidas (adulto de 1,74 m, em pé, olhando para
## -Z, braços soltos). Esquerda = -X.

enum { HIP, WAIST, CHEST, HEAD, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, LEG_L, SHIN_L, FOOT_L, LEG_R, SHIN_R, FOOT_R }

const COUNT := 16
const THIGH := 0.42
const SHIN := 0.41
const SOLE := 0.08                  ## Do tornozelo ao chão.
const UPPER := 0.28
const FORE := 0.255
const HIP_Y := THIGH + SHIN + SOLE
const TALL := 1.745

const NAMES := ["quadril", "cintura", "peito", "cabeca", "braco_e", "antebraco_e", "mao_e", "braco_d", "antebraco_d", "mao_d",
	"coxa_e", "canela_e", "pe_e", "coxa_d", "canela_d", "pe_d"]
const PARENT := [-1, HIP, WAIST, CHEST, CHEST, ARM_L, FORE_L, CHEST, ARM_R, FORE_R, HIP, LEG_L, SHIN_L, HIP, LEG_R, SHIN_R]
const JOINT: Array[Vector3] = [Vector3(0, 0.91, 0), Vector3(0, 1.0, 0.005), Vector3(0, 1.18, 0.01), Vector3(0, 1.47, 0.005),
	Vector3(-0.185, 1.405, 0.01), Vector3(-0.185, 1.125, 0.01), Vector3(-0.185, 0.87, 0.01),
	Vector3(0.185, 1.405, 0.01), Vector3(0.185, 1.125, 0.01), Vector3(0.185, 0.87, 0.01),
	Vector3(-0.092, 0.91, 0), Vector3(-0.092, 0.49, 0), Vector3(-0.092, 0.08, 0.01),
	Vector3(0.092, 0.91, 0), Vector3(0.092, 0.49, 0), Vector3(0.092, 0.08, 0.01)]

static var _skin: Skin


static func skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	for i in COUNT:
		sk.add_bone(NAMES[i])
		var from := JOINT[i]
		if PARENT[i] >= 0:
			sk.set_bone_parent(i, PARENT[i])
			from -= JOINT[PARENT[i]]
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, from))
		sk.set_bone_pose_position(i, from)
	return sk


static func skin() -> Skin:
	if _skin == null:
		_skin = Skin.new()
		for i in COUNT:
			_skin.add_bind(i, Transform3D(Basis.IDENTITY, -JOINT[i]))
	return _skin


## Dobra um membro de dois segmentos para a ponta chegar em `to` (medido da raiz do
## membro). `fold` +1 dobra para a frente (cotovelo), -1 para trás (joelho); `pole`
## é para onde a dobra aponta. Devolve as duas rotações.
static func reach(to: Vector3, a: float, b: float, fold: float, pole: Vector3) -> Array[Quaternion]:
	var far := clampf(to.length(), absf(a - b) + 0.02, a + b - 0.002)
	var inner := acos(clampf((a * a + b * b - far * far) / (2.0 * a * b), -1.0, 1.0))
	var second := Quaternion(Vector3.RIGHT, fold * (PI - inner))
	var tip := Vector3(0, -a, 0) + second * Vector3(0, -b, 0)
	var aim := to.normalized()
	var first := Quaternion(tip.normalized(), aim)
	var bend := (first * Vector3.DOWN).slide(aim)
	var wish := pole.slide(aim)
	if bend.length_squared() > 1e-6 and wish.length_squared() > 1e-6:
		first = Quaternion(aim, bend.signed_angle_to(wish, aim)) * first
	return [first, second]
