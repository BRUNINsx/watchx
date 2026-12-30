class_name RagdollBalance
extends RefCounted
## Tenta não cair. O corpo já está na física: aqui ele dá passos para baixo do ponto
## onde o embalo vai parar (ponto de captura), freia pelo pé que está no chão e
## segura o tronco em pé, tudo com força de gente. Embalo demais, tropeço ou
## cansaço: perde o equilíbrio e cai de verdade.

enum Result { TRYING, STANDING, LOST }

const GRAVITY := 9.8
const MAX_LEAN := 0.95         # rad entre o tronco e a vertical; aperta com o tempo
const MAX_STEP := 0.72
const MAX_BRAKE := 7.0         # m/s² que uma perna consegue freiar
const LIFT := 0.13

var r: Ragdoll
## Quanto o embalo está fora dos pés (m). Os braços abrem conforme isto.
var trouble := 0.0
var steps := 0
var time := 0.0
var front := Vector3.FORWARD

var _skill := 1.0
var _steady := 0.0
var _core: Array[RagdollBone] = []
var _mass := 0.0
var _total := 0.0
var _hip := 1.0
var _ankle := 0.1
var _plant := {}               # lado -> ponto no chão onde o pé está
var _swing := ""               # lado do pé no ar
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _swing_t := 0.0
var _last := "r"


func _init(ragdoll: Ragdoll) -> void:
	r = ragdoll


func start(dv: Vector3) -> void:
	time = 0.0
	steps = 0
	trouble = 0.0
	_steady = 0.0
	_swing = ""
	front = r.facing()
	# Cada tombo sai um pouco diferente; de costas ninguém enxerga onde pisa.
	var hard := dv.length() * randf_range(0.9, 1.12) * (1.25 if dv.dot(front) < -0.5 * dv.length() else 1.0)
	_skill = clampf(remap(hard, 2.0, 4.6, 1.0, 0.35), 0.35, 1.0)
	_core = [r.by_name["pelvis"], r.by_name["spine_01"], r.by_name["spine_03"], r.by_name["Head"]]
	_mass = 0.0
	_total = 0.0
	for b in _core:
		_mass += b.mass
	for b in r.bones:
		_total += b.mass
	_hip = _core[0].bind.origin.y
	_ankle = (r.by_name["foot_l"] as RagdollBone).bind.origin.y
	for s: String in ["l", "r"]:
		_plant[s] = (r.by_name["foot_" + s] as RagdollBone).global_position


## Onde cada pé deve estar agora (o reflexo dobra a perna para lá).
func foot_goal(s: String) -> Vector3:
	if s != _swing:
		return _plant[s]
	var t := clampf(_swing_t, 0.0, 1.0)
	return _from.lerp(_to, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(PI * t) * LIFT


func step(delta: float) -> Result:
	time += delta
	var com := Vector3.ZERO
	var v := Vector3.ZERO
	for b in r.bones:
		com += b.global_position * b.mass
		v += b.linear_velocity * b.mass
	com /= _total
	v /= _total
	var hip := _core[0].global_position
	var ground := _ground(hip)
	if is_inf(ground):
		return Result.LOST
	var trunk := (_core[3].global_position - hip).normalized()
	var lean := trunk.angle_to(Vector3.UP)
	var flat := Vector3(v.x, 0.0, v.z)
	var strength := _skill * clampf(1.7 - time * 0.5, 0.0, 1.0)
	if lean > lerpf(MAX_LEAN, 0.42, clampf(time / 1.6, 0.0, 1.0)) or hip.y - ground < _hip * 0.55 or flat.length() > 6.0 or strength < 0.1 or v.y > 2.0:
		return Result.LOST
	# Pé preso num obstáculo: o corpo passa e ele fica.
	for s: String in ["l", "r"]:
		var d := (r.by_name["foot_" + s] as RagdollBone).global_position - hip
		if Vector2(d.x, d.z).length() > 1.0 * _hip:
			return Result.LOST
	var capture := com + flat * sqrt((com.y - ground) / GRAVITY)
	_walk(delta, com, capture, flat, ground)
	var cop := _pressure(capture)
	trouble = lerpf(trouble, Vector2(capture.x - cop.x, capture.z - cop.z).length(), 0.3)
	_hold(delta, com, v, cop, ground, trunk, strength)
	if flat.length() < 0.4 and trouble < 0.12 and lean < 0.35 and _swing.is_empty():
		_steady += delta
	else:
		_steady = 0.0
	return Result.STANDING if _steady > 0.22 else Result.TRYING


# --- Passos -----------------------------------------------------------------------

func _walk(delta: float, com: Vector3, capture: Vector3, flat: Vector3, ground: float) -> void:
	front = front.slerp(r.facing(), 0.1).normalized()
	var left := Vector3.UP.cross(front).normalized()
	var speed := flat.length()
	if _swing.is_empty():
		var mid: Vector3 = (_plant.l + _plant.r) * 0.5
		var off := Vector2(capture.x - mid.x, capture.z - mid.z).length()
		var spread: float = ((_plant.l - _plant.r) as Vector3).length()
		if off < 0.15 and spread < 0.55 and (spread > 0.14 or time < 0.1):
			return
		# Vai o pé que ficou mais para trás; em dúvida, alterna.
		var dir := flat / speed if speed > 0.3 else (capture - mid).normalized()
		var lag: float = ((_plant.l - _plant.r) as Vector3).dot(dir)
		_swing = ("l" if lag < 0.0 else "r") if absf(lag) > 0.1 else ("l" if _last == "r" else "r")
		_last = _swing
		_from = (r.by_name["foot_" + _swing] as RagdollBone).global_position
		_swing_t = 0.0
		steps += 1
	_swing_t += delta / lerpf(0.3, 0.17, clampf(speed / 3.5, 0.0, 1.0))
	if _swing_t < 0.75:
		var side := left * (0.11 if _swing == "l" else -0.11)
		var reach := (capture - com) + flat * 0.12 + side
		reach.y = 0.0
		_to = com + reach.limit_length(MAX_STEP)
		_to.y = _floor_at(_to, ground) + _ankle
	if _swing_t >= 1.0:
		_plant[_swing] = _to
		Sfx.play_3d("passo_concrete", _to, 0.5)
		_swing = ""


## Onde o corpo apoia: o ponto entre os pés no chão mais perto do embalo, e um pouco
## além dele, que é o que faz frear.
func _pressure(capture: Vector3) -> Vector3:
	var a: Vector3 = _plant.l
	var b: Vector3 = _plant.r
	if _swing == "l":
		a = b
	elif _swing == "r":
		b = a
	var p := Geometry3D.get_closest_point_to_segment(capture, a, b) if a.distance_squared_to(b) > 0.0001 else a
	var more := capture - p
	more.y = 0.0
	return p + more.limit_length(0.13)


# --- Forças -----------------------------------------------------------------------

func _hold(delta: float, com: Vector3, v: Vector3, cop: Vector3, ground: float, trunk: Vector3, strength: float) -> void:
	var speed := Vector2(v.x, v.z).length()
	var tall := _hip * (0.965 - 0.1 * clampf(speed / 2.5, 0.0, 1.0))
	var hip := _core[0]
	var lift := GRAVITY * 0.9 + (tall - (hip.global_position.y - ground)) * 90.0 - hip.linear_velocity.y * 14.0
	var brake := (com - cop) * GRAVITY / maxf(com.y - ground, 0.4)
	brake.y = 0.0
	brake = brake.limit_length(MAX_BRAKE) * strength + r.actor.intent.move * 2.0
	var push := brake + Vector3.UP * clampf(lift, 0.0, GRAVITY * 1.7) * lerpf(0.75, 1.0, strength)
	for b in _core:
		b.apply_central_force(push * b.mass * _total / _mass)
	# Tronco: a força da bacia e das costas, sem segurar mais que uma pessoa segura.
	var up := (Vector3.UP - Vector3(v.x, 0, v.z) * 0.05).normalized()
	for i in [0, 2]:
		var b: RagdollBone = _core[i]
		var torque := trunk.cross(up) * 210.0 - b.angular_velocity * 12.0
		b.apply_torque(torque.limit_length(95.0) * strength)
	for s: String in ["l", "r"]:
		var foot: RagdollBone = r.by_name["foot_" + s]
		var gap := foot_goal(s) - foot.global_position
		var pull := gap * 700.0 - foot.linear_velocity * 42.0
		foot.apply_central_force(pull.limit_length(170.0) * 2.6)
		foot.sleeping = false


# --- Chão --------------------------------------------------------------------------

func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 1.5, Layers.SOLID)
	var hit := r.get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else float(hit.position.y)


## Degrau ou beirada: o pé procura o chão ali. Sem chão, pisa no vazio e cai.
func _floor_at(at: Vector3, ground: float) -> float:
	var from := Vector3(at.x, ground + 0.45, at.z)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.1, Layers.SOLID)
	var hit := r.get_world_3d().direct_space_state.intersect_ray(q)
	return ground - 0.5 if hit.is_empty() else float(hit.position.y)
