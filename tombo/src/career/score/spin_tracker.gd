class_name SpinTracker
extends RefCounted
## Conta voltas completas em torno de eixos horizontais (mortal, capotagem).
## Soma o vetor de rotação quadro a quadro: tremedeira se cancela, giro acumula.

const FULL_TURN := TAU * 0.92

var _prev := Quaternion.IDENTITY
var _sum := Vector3.ZERO
var _has_prev := false


func reset() -> void:
	_sum = Vector3.ZERO
	_has_prev = false


## Devolve quantas voltas novas fecharam neste passo.
func feed(basis: Basis) -> int:
	var q := basis.orthonormalized().get_rotation_quaternion()
	if not _has_prev:
		_prev = q
		_has_prev = true
		return 0
	var d := q * _prev.inverse()
	_prev = q
	if d.w < 0.0:
		d = -d
	var angle := d.get_angle()
	if angle > 0.0005:
		_sum += d.get_axis() * angle
	# Girar no próprio pé (eixo Y) é pião, não mortal.
	_sum.y = 0.0
	if _sum.length() >= FULL_TURN:
		_sum -= _sum.normalized() * TAU
		return 1
	return 0
