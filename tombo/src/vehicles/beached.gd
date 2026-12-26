class_name Beached
extends RefCounted
## Encalhado: barriga apoiada em alguma coisa, rodas girando no ar. Insistir no
## acelerador (ou na ré) sacode o carro para fora, cada vez com mais força.

const WAIT := 0.9

var _time := 0.0
var _tries := 0


func step(state: PhysicsDirectBodyState3D, dynamics: VehicleDynamics, push: float) -> void:
	if dynamics.on_ground > 1 or absf(push) < 0.3:
		_time = 0.0
		if dynamics.on_ground > 2:
			_tries = 0
		return
	var b := state.transform.basis
	var wheels := 0
	for w in dynamics.wheels:
		wheels += int(w.attached)
	# De rodas para cima ou sem rodas não há o que sacudir: aí é desvirar ou consertar.
	if state.get_contact_count() == 0 or wheels < 3 or b.y.y < 0.4 or state.linear_velocity.length() > 1.2:
		return
	_time += state.step
	if _time < WAIT:
		return
	_time = 0.0
	_tries = mini(_tries + 1, 4)
	var dir := Vector3(-b.z.x, 0.0, -b.z.z).normalized() * signf(push)
	state.linear_velocity += dir * (1.4 + 0.7 * _tries) + Vector3.UP * (1.0 + 0.35 * _tries)
	state.angular_velocity += b.z * (0.25 if _tries % 2 == 0 else -0.25)
