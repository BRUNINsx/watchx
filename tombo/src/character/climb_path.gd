class_name ClimbPath
extends RefCounted
## Trajetória de passar por cima (vault) e subir (mantle). A curva, a duração e
## as mãos se ajustam à altura e à espessura medidas.

const GAP := 0.4               # corpo à parede

var pk: Parkour
var a: Actor

var _o: Obstacle
var _vault := false
var _t := 0.0
var _time := 0.5
var _from: Vector3             # no espaço do corpo tocado
var _exit_speed := 0.0
var _depth := 0.4
var _hand := "l"
var _side := 1.0
var _reach := -1.0             # 0..1 voo até a parede; -1 = já está nela
var _reach_time := 0.1


func _init(p: Parkour) -> void:
	pk = p
	a = p.a


func begin_vault(o: Obstacle) -> void:
	_o = o
	_vault = true
	_t = 0.0
	_exit_speed = maxf(a.locomotion.speed(), 4.2)
	_depth = o.depth
	_from = o.body.global_transform.affine_inverse() * a.global_position
	var total := _flat(a.global_position, _target())
	_time = clampf(total / _exit_speed, 0.3, 0.62)
	_side = 1.0 if randf() < 0.5 else -1.0
	_hand = "l" if _side > 0.0 else "r"
	a.capsule.disabled = true
	_face()
	a.animator.play_action(&"NinjaJump_Idle_Loop", 0.09)
	Sfx.play_3d("agarrar", o.edge(), 0.7)


## `from_hang`: quanto os pés estão abaixo da borda ao começar (0 = do chão ou do ar).
func begin_mantle(o: Obstacle, from_hang: float, speed := 0.0) -> void:
	_o = o
	_vault = false
	_t = 0.0
	_from = o.body.global_transform.affine_inverse() * a.global_position
	var rise := maxf(o.edge().y - a.global_position.y, 0.05)
	var far := _flat(a.global_position, o.edge()) - GAP
	_reach = -1.0
	if far > 0.1:
		_reach = 0.0
		_reach_time = far / maxf(speed, 3.6)
	_time = lerpf(0.3, 1.05, clampf((rise - 0.3) / 1.7, 0.0, 1.0))
	# Quanto mais alto, menos embalo sobra em cima.
	_exit_speed = 1.5 if from_hang > 0.0 else lerpf(maxf(speed * 0.8, 2.6), 2.2, clampf(rise / 1.4, 0.0, 1.0))
	a.velocity = Vector3.ZERO
	a.capsule.disabled = true
	_face()
	if _reach >= 0.0:
		a.animator.set_state("air", 0.08)
		Sfx.play_3d("pulo", a.global_position)
	else:
		_play_climb()


func _play_climb() -> void:
	var clip := &"ClimbUp_1m_RM"
	a.animator.play_action(clip, 0.1, a.animator.clip_length(clip) / _time)
	Sfx.play_3d("escalar", _o.edge(), 0.8)


func step(delta: float) -> void:
	if not _o.alive():
		pk.finish(Vector3.ZERO)
		return
	if _reach >= 0.0:
		_fly_to_wall(delta)
		return
	_t += delta / _time
	var n := _o.normal()
	var edge := _o.edge()
	var from := _o.body.global_transform * _from
	var to := _target()
	if _t >= 1.0:
		a.global_position = to
		_leave(n)
		return
	var p := Vector3.ZERO
	if _vault:
		p = from.lerp(to, _t)
		# Arco: os pés passam rente ao topo, encolhidos (o clipe já sobe os joelhos).
		var clear := edge.y - 0.32 - lerpf(from.y, to.y, 0.5)
		p.y = lerpf(from.y, to.y, smoothstep(0.35, 1.0, _t)) + maxf(clear, 0.1) * sin(PI * clampf(_t * 1.05, 0.0, 1.0))
		a.body_mod.roll_target = 0.35 * _side * sin(PI * _t)
	else:
		# Primeiro sobe, depois entra: o corpo contorna a quina.
		var up := smoothstep(0.0, 0.62, _t)
		var fwd := pow(smoothstep(0.12, 1.0, _t), 1.3)
		p = from.lerp(to, fwd)
		p.y = lerpf(from.y, to.y, up)
	pk.glide_to(p)
	_hands(edge, n)


## Salto do chão até encostar na parede, já com as mãos na borda.
func _fly_to_wall(delta: float) -> void:
	_reach += delta / _reach_time
	var from := _o.body.global_transform * _from
	var edge := _o.edge()
	var to := edge + _o.normal() * GAP
	to.y = lerpf(from.y, edge.y, 0.35)
	pk.glide_to(from.lerp(to, minf(_reach, 1.0)))
	if _reach > 0.3:
		_hands(edge, _o.normal())
	if _reach >= 1.0:
		_reach = -1.0
		_from = _o.body.global_transform.affine_inverse() * a.global_position
		_play_climb()


func _hands(edge: Vector3, n: Vector3) -> void:
	var right := Vector3.UP.cross(n)     # direita de quem encara a parede
	var lead := Vector3.UP * 0.05 - n * 0.09
	var ht: Dictionary = a.body_mod.hand_target
	if _vault:
		if _t > 0.08 and _t < 0.62:
			ht[_hand] = edge + lead - n * minf(_depth * 0.4, 0.3) + right * (0.22 * (1.0 if _hand == "r" else -1.0))
		else:
			ht.erase(_hand)
	elif _t < 0.52:
		ht["l"] = edge + lead - right * 0.22
		ht["r"] = edge + lead + right * 0.22
	else:
		ht.clear()


func _target() -> Vector3:
	var n := _o.normal()
	if not _vault:
		return _o.edge() - n * 0.42 + Vector3.UP * 0.02
	var p := _o.edge() - n * (_depth + 0.5)
	# Do outro lado o chão pode estar longe: termina no ar e cai com o embalo.
	p.y -= clampf(_o.drop, -0.3, 1.0) - 0.02
	return p


func _face() -> void:
	var n := _o.normal()
	a.rotation.y = atan2(n.x, n.z)


func _leave(n: Vector3) -> void:
	var v := -n * _exit_speed + _o.velocity()
	if a.intent.move.length() < 0.2 and not _vault:
		v = _o.velocity()
	pk.finish(v)
	if _vault and _o.drop > 1.2:
		a.locomotion.leave_ground()
	elif not _vault and not _o.can_stand:
		a.locomotion.force_crouch()


static func _flat(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()
