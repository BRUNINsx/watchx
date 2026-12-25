class_name LedgeHang
extends RefCounted
## Pendurado na borda: anda de lado, sobe, solta ou salta para trás.

const GAP := 0.34              # distância do corpo à parede
const SHIMMY := 1.15
const HAND_SPREAD := 0.2

var pk: Parkour
var a: Actor

var _o: Obstacle
var _time := 0.0
var _push_up := 0.0
var _phase := 0.0
var _slide := 0.0


func _init(p: Parkour) -> void:
	pk = p
	a = p.a


func begin(o: Obstacle) -> void:
	_o = o
	_time = 0.0
	_push_up = 0.0
	_slide = 0.0
	a.capsule.disabled = true
	a.velocity = Vector3.ZERO
	a.animator.play_action(&"Hang_Idle_Loop", 0.12)
	Sfx.play_3d("agarrar", o.edge())
	if a.is_player:
		Controls.vibrate(15)


func step(delta: float) -> void:
	if not _o.alive():
		pk.finish(Vector3.ZERO)
		return
	_time += delta
	var n := _o.normal()
	var right := Vector3.UP.cross(n)
	var move := a.intent.move
	var into := move.dot(-n)
	var side := move.dot(right)
	if a.intent.crouch_pressed or (into < -0.75 and _time > 0.5 and not a.intent.wants_jump()):
		_drop(n)
		return
	if a.intent.wants_jump():
		a.intent.consume_jump()
		if into < -0.3:
			pk.finish(Vector3.ZERO)
			pk.kick_off(n * 4.8 + Vector3.UP * 5.0 + _o.velocity())
			return
		_push_up = 1.0
	_push_up = _push_up + delta * 3.2 if into > 0.6 and _time > 0.22 else (_push_up if _push_up >= 1.0 else 0.0)
	if _push_up >= 1.0:
		_push_up = 0.0
		if _o.can_crouch:
			pk.pull_up(_o)
			return
	_slide = move_toward(_slide, side * SHIMMY if absf(side) > 0.35 and absf(side) > absf(into) else 0.0, delta * 6.0)
	if absf(_slide) > 0.05:
		_shimmy(right * _slide * delta, n)
	_pose(delta, _o.normal())


## Anda pela borda enquanto houver borda na mesma altura e espaço para o corpo.
func _shimmy(offset: Vector3, n: Vector3) -> void:
	var probe := _o.edge() + offset + offset.normalized() * 0.28
	var hit := pk.sensor.ray(probe + n * 0.35 + Vector3.DOWN * 0.12, probe - n * 0.35 + Vector3.DOWN * 0.12)
	if hit.is_empty() or absf(hit.normal.y) > 0.4:
		_slide = 0.0
		return
	var next := pk.sensor.ledge(hit, _o.edge().y - a.global_position.y - 0.25, _o.edge().y - a.global_position.y + 0.25)
	if next == null:
		_slide = 0.0
		return
	var nn := next.normal()
	var edge := next.edge()
	# A sonda vai na frente do corpo: traz o ponto de volta para o centro das mãos.
	var back := Vector3.UP.cross(nn) * signf(_slide) * 0.28
	next.place(next.body, edge - back, nn)
	_o = next


func _pose(delta: float, n: Vector3) -> void:
	var edge := _o.edge()
	var goal := edge + n * GAP + Vector3.DOWN * Parkour.HANG_DROP
	var p := a.global_position.lerp(goal, 1.0 - exp(-(9.0 + _time * 30.0) * delta))
	pk.glide_to(p)
	a.rotation.y = lerp_angle(a.rotation.y, atan2(n.x, n.z), 1.0 - exp(-14.0 * delta))
	var right := Vector3.UP.cross(n)
	# Mãos se revezam ao andar de lado.
	_phase += absf(_slide) * delta * 7.0
	var hop_l := maxf(sin(_phase), 0.0) * 0.12 * minf(absf(_slide), 1.0)
	var hop_r := maxf(-sin(_phase), 0.0) * 0.12 * minf(absf(_slide), 1.0)
	var grip := edge - n * 0.05 + Vector3.UP * 0.02
	a.body_mod.hand_target["l"] = grip - right * HAND_SPREAD + Vector3.UP * hop_l
	a.body_mod.hand_target["r"] = grip + right * HAND_SPREAD + Vector3.UP * hop_r
	a.body_mod.roll_target = -_slide * 0.12


func _drop(n: Vector3) -> void:
	pk.finish(n * 0.6 + _o.velocity())
	pk._cooldown = 0.35
	a.locomotion.leave_ground()
	a.animator.set_state("air", 0.2)
