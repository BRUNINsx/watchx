class_name PersonMotion
extends RefCounted
## Movimento calculado: cada pose vira 16 rotações e a altura do quadril. Andando,
## o quadril sai da perna que apoia, então o pé não afunda nem flutua.

const F := preload("res://src/people/person_frame.gd")
const NONE := Quaternion.IDENTITY

var rot: Array[Quaternion] = []
var hip := Vector3.ZERO             ## Posição do osso do quadril.
var root := NONE                    ## Inclinação do corpo todo (deitado, sentado).
var gaze := 0.0                     ## Para onde a cabeça vira (rad, + = esquerda).
var old := false                    ## Idoso: passos curtos, tronco curvado.


func _init() -> void:
	rot.resize(F.COUNT)


func _x(bone: int, a: float) -> void:
	rot[bone] = Quaternion(Vector3.RIGHT, a)


func _e(bone: int, x: float, y: float, z: float) -> void:
	rot[bone] = Quaternion.from_euler(Vector3(x, y, z))


## Metros por ciclo (dois passos) na velocidade `v`.
func stride(v: float) -> float:
	return (0.75 + v * 0.45) if v < 2.2 else (1.2 + v * 0.42)


func shape(anim: StringName, phase: float, v: float, time: float) -> void:
	rot.fill(NONE)
	root = NONE
	hip = Vector3(0, F.HIP_Y, 0)
	match anim:
		&"walk":
			_gait(phase, v, 0.0)
		&"run":
			_gait(phase, v, 1.0)
		&"sit_drive", &"ride":
			_seated(anim == &"ride")
			return
		&"sit_ground":
			_on_ground(time)
			return
		&"limp":
			_limp()
			return
		&"rise":
			_e(F.WAIST, -0.55, 0, 0)
			_x(F.LEG_L, 1.35)
			_x(F.SHIN_L, -1.75)
			_x(F.FOOT_L, 0.4)
			_x(F.LEG_R, 0.25)
			_x(F.SHIN_R, -1.55)
			_x(F.FOOT_R, 0.2)
			_e(F.ARM_L, 0.7, 0, -0.15)
			_e(F.ARM_R, 0.4, 0, 0.3)
			_x(F.FORE_R, 0.3)
			_ground()
			return
		_:
			_stand(anim, time)
	if gaze != 0.0:
		rot[F.HEAD] = Quaternion(Vector3.UP, clampf(gaze, -1.2, 1.2) * 0.75) * rot[F.HEAD]
		rot[F.CHEST] = Quaternion(Vector3.UP, clampf(gaze, -1.2, 1.2) * 0.25) * rot[F.CHEST]


func _gait(phase: float, v: float, running: float) -> void:
	var swing := clampf(0.16 + v * 0.22, 0.16, 0.50) if running < 0.5 else 0.72
	if old:
		swing *= 0.8
	for side in 2:
		var p := phase + PI * side
		var leg := F.LEG_L if side == 0 else F.LEG_R
		var s := sin(p)
		var lift := maxf(cos(p), 0.0)          # perna indo para a frente
		var thigh := s * swing + lift * (0.16 + 0.28 * running)
		var knee := -(0.06 + lift * (0.85 + 0.75 * running) * clampf(v * 0.8, 0.35, 1.0) + running * 0.25)
		_x(leg, thigh)
		_x(leg + 1, knee)
		var toe := -maxf(-s, 0.0) * 0.45 * float(cos(p) > -0.5) + maxf(s, 0.0) * 0.18
		_x(leg + 2, clampf(-thigh - knee + toe, -0.7, 0.55))
		var arm := F.ARM_L if side == 0 else F.ARM_R
		var out := -0.07 if side == 0 else 0.07
		_e(arm, -s * swing * (0.8 + 0.5 * running) - 0.02, 0, out)
		_x(arm + 1, 0.22 + maxf(-s, 0.0) * 0.25 + running * 1.25)
	_e(F.HIP, 0, sin(phase) * swing * -0.16, cos(phase) * 0.03)
	_e(F.CHEST, 0, sin(phase) * swing * 0.30, 0)
	_x(F.WAIST, -0.03 - 0.16 * running - (0.20 if old else 0.0))
	_x(F.HEAD, 0.03 + 0.10 * running + (0.16 if old else 0.0))
	_ground()
	hip.y += running * 0.05 * absf(sin(phase + 0.6))


## Quadril na altura da perna que mais alcança o chão.
func _ground() -> void:
	var y := 0.0
	for leg: int in [F.LEG_L, F.LEG_R]:
		var a := rot[leg]
		var b := a * rot[leg + 1]
		var c := b * rot[leg + 2]
		var ankle := -(a * Vector3(0, F.THIGH, 0) + b * Vector3(0, F.SHIN, 0)).y
		var toe := -(c * Vector3(0, F.SOLE, 0.15)).y
		var heel := -(c * Vector3(0, F.SOLE, -0.07)).y
		y = maxf(y, -(ankle + minf(toe, heel)))
	hip.y = y


func _stand(anim: StringName, t: float) -> void:
	var breath := sin(t * 1.5) * 0.012
	var sway := sin(t * 0.43) * 0.022
	_e(F.HIP, 0, 0, sway)
	_e(F.LEG_L, 0.02, 0.10, -0.03 - sway)
	_e(F.LEG_R, 0.02, -0.10, 0.03 - sway)
	_x(F.SHIN_L, -0.05)
	_x(F.SHIN_R, -0.05)
	_x(F.WAIST, breath - (0.20 if old else 0.0))
	_e(F.CHEST, breath, 0, -sway)
	_x(F.HEAD, -breath + (0.14 if old else 0.0))
	_e(F.ARM_L, 0.04, 0, -0.08)
	_e(F.ARM_R, 0.04, 0, 0.08)
	_x(F.FORE_L, 0.18)
	_x(F.FORE_R, 0.18)
	_ground()
	match anim:
		&"talk":
			var g := sin(t * 2.3) + sin(t * 3.7) * 0.5
			_e(F.ARM_R, 0.45 + g * 0.12, 0, 0.12)
			_e(F.FORE_R, 1.15 + g * 0.22, -0.3, 0)
			_e(F.ARM_L, 0.15 - g * 0.08, 0, -0.10)
			_x(F.FORE_L, 0.6 - g * 0.2)
			_e(F.HEAD, sin(t * 1.9) * 0.06, sin(t * 0.8) * 0.12, 0)
		&"phone":
			_e(F.ARM_R, 0.55, 0, 0.05)
			_e(F.FORE_R, 1.55, 0.45, 0)
			_x(F.HEAD, -0.38)
		&"wave":
			_e(F.ARM_R, 0.2, 0, 2.55)
			_e(F.FORE_R, 0.0, 0, 0.35 + sin(t * 7.0) * 0.35)
		&"arm_up":                    # agente: braço erguido, palma para a frente
			_x(F.ARM_R, 3.02)
			_e(F.FORE_R, 0, 0.75, 0)
			_e(F.HAND_R, 0, 0.82, 0)
		&"arms_wide":                 # agente: braços na horizontal, palmas para a frente
			_e(F.ARM_L, 0, 0, -1.55)
			_e(F.ARM_R, 0, 0, 1.55)
			_e(F.FORE_L, 0, 0.75, 0)
			_e(F.FORE_R, 0, -0.75, 0)
			_e(F.HAND_L, 0, 0.82, 0)
			_e(F.HAND_R, 0, -0.82, 0)
		&"arm_call":                  # agente: um braço segura, o outro agita o antebraço
			_e(F.ARM_L, 0, 0, -1.55)
			_e(F.FORE_L, 0, 0.75, 0)
			_e(F.HAND_L, 0, 0.82, 0)
			_x(F.ARM_R, 2.15)
			_x(F.FORE_R, 0.85 + sin(t * 5.5) * 0.65)
			_e(F.HAND_R, 0, -1.4, 0)
		&"startle":
			_x(F.WAIST, 0.16)
			_x(F.HEAD, -0.10)
			_e(F.ARM_L, 1.15, 0, -0.35)
			_e(F.ARM_R, 1.15, 0, 0.35)
			_x(F.FORE_L, 1.0)
			_x(F.FORE_R, 1.0)
		&"stagger":                   # desequilíbrio de um esbarrão
			var k := sin(t * 6.0)
			_e(F.WAIST, -0.25, 0, k * 0.18)
			_e(F.ARM_L, 0.5, 0, -0.9 - k * 0.3)
			_e(F.ARM_R, 0.5, 0, 0.9 - k * 0.3)
			_e(F.LEG_L, 0.35, 0, -0.10)
			_x(F.SHIN_L, -0.45)
			_e(F.LEG_R, -0.20, 0, 0.12)
			_x(F.SHIN_R, -0.35)
			_ground()


func _seated(moto: bool) -> void:
	hip = Vector3(0, 0.095, 0)       # o quadril fica acima do assento
	_x(F.WAIST, 0.10 if not moto else -0.22)
	_x(F.CHEST, 0.06 if not moto else -0.10)
	_x(F.HEAD, -0.14 if not moto else 0.26)
	_e(F.LEG_L, 1.45, 0.10, -0.06)
	_e(F.LEG_R, 1.45, -0.10, 0.06)
	_x(F.SHIN_L, -0.95 if not moto else -1.7)
	_x(F.SHIN_R, -0.95 if not moto else -1.7)
	_x(F.FOOT_L, 0.1)
	_x(F.FOOT_R, 0.1)
	_e(F.ARM_L, 0.75, 0, -0.10)
	_e(F.ARM_R, 0.75, 0, 0.10)
	_x(F.FORE_L, 0.75)
	_x(F.FORE_R, 0.75)


## Sentado no chão, mãos apoiadas atrás.
func _on_ground(t: float) -> void:
	hip = Vector3(0, 0.12, 0)
	_x(F.WAIST, 0.22 + sin(t * 1.3) * 0.012)
	_x(F.HEAD, -0.35)
	_e(F.LEG_L, 1.95, 0.12, -0.10)
	_e(F.LEG_R, 1.55, -0.12, 0.10)
	_x(F.SHIN_L, -1.15)
	_x(F.SHIN_R, -0.25)
	_x(F.FOOT_L, 0.2)
	_e(F.ARM_L, -0.62, 0, -0.28)
	_e(F.ARM_R, -0.62, 0, 0.28)


## Corpo mole durante a queda.
func _limp() -> void:
	_e(F.WAIST, -0.22, 0, 0.08)
	_x(F.HEAD, -0.15)
	_e(F.LEG_L, 0.65, 0, -0.12)
	_x(F.SHIN_L, -0.95)
	_e(F.LEG_R, 0.25, 0, 0.16)
	_x(F.SHIN_R, -0.55)
	_e(F.ARM_L, 0.75, 0, -0.55)
	_e(F.ARM_R, 0.45, 0, 0.70)
	_x(F.FORE_L, 0.8)
	_x(F.FORE_R, 0.6)
