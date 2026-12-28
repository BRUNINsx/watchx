class_name PeopleFalls
extends RefCounted
## O que acontece com quem é atingido por um veículo: esbarrão desequilibra,
## batida derruba. Quem leva a pancada leve levanta; a forte, senta e espera socorro.

const S := Walker.State
const TOPPLE := 2.0                 ## m/s: abaixo disto a pessoa só se desequilibra.
const HARD := 6.5                   ## m/s: acima, fica sentada esperando atendimento.

var sys: PeopleSystem


func impacts() -> void:
	for u in sys.session.users.list:
		if u.kind == &"ped" or u.vel.length_squared() < 0.04 or not (u.is_player or u.node is SimVehicle or u.node is TrafficBody and (u.node as TrafficBody).knocked):
			continue
		var right := u.forward.cross(Vector3.UP)
		for w in sys.walkers:
			if not w.on_feet():
				continue
			var d := w.pos - u.pos
			var along := d.dot(u.forward)
			var side := d.dot(right)
			if absf(along) > u.half_len + 0.22 or absf(side) > u.half_width + 0.22 or absf(d.y) > 2.0:
				continue
			_struck(w, u, along, side, right)


func _struck(w: Walker, u: RoadUser, along: float, side: float, right: Vector3) -> void:
	# Sai para fora do veículo pelo lado mais próximo.
	var out_front := u.half_len + 0.24 - absf(along)
	var out_side := u.half_width + 0.24 - absf(side)
	var away := u.forward * signf(along) if out_front < out_side else right * signf(side)
	var speed := maxf(u.vel.dot(away), u.vel.length() * 0.35)
	w.pos += away * minf(out_front, out_side)
	if speed < 0.5:
		return
	if w.scare > 0.0 and w.human.anim == &"stagger":
		return
	Events.pedestrian_hit.emit(w.human, u.node, speed)
	if speed < TOPPLE:
		w.human.play(&"stagger")
		w.scare = 1.2
		w.pause = 1.2
		return
	_topple(w, away * speed, speed)


func _topple(w: Walker, push: Vector3, speed: float) -> void:
	w.set_flags(true, false, -1)      # os motoristas veem alguém na pista
	w.fall_time = 0.0
	w.fall_speed = speed
	w.v = 0.0
	w.user.vel = Vector3.ZERO
	w.leader = null
	w.human.global_position = w.pos
	var down := 0
	for o in sys.walkers:
		down += int(o.fall != null)
	w.human.live = true
	if down >= Quality.ragdoll_limit():
		w.state = S.SIT
		w.human.play(&"sit_ground")
		return
	w.state = S.DOWN
	w.human.play(&"limp")
	w.fall = PersonFall.new()
	sys.add_child(w.fall)
	w.fall.start(w.human, push)


func recover(w: Walker, dt: float) -> void:
	w.fall_time += dt
	match w.state:
		S.DOWN:
			w.pos = w.fall.global_position
			w.user.pos = w.pos
			if w.fall_time < 1.0 or not w.fall.still() and w.fall_time < 7.0:
				return
			w.rise_from = w.human.global_transform
			var up := w.fall.global_basis.y
			var flat := Vector3(up.x, 0, up.z)
			w.facing = flat.normalized() if flat.length() > 0.3 else w.facing
			w.pos.y -= PersonFall.RADIUS
			w.fall.queue_free()
			w.fall = null
			w.fall_time = 0.0
			w.state = S.SIT if w.fall_speed > HARD else S.RISE
			w.human.play(&"sit_ground")
			if w.state == S.SIT:
				_call_help()
		S.RISE, S.SIT:
			w.user.pos = w.pos
			var k := smoothstep(0.0, 1.0, w.fall_time / 0.9)
			var upright := Transform3D(Basis.looking_at(w.facing, Vector3.UP), w.pos)
			if k < 1.0 and w.rise_from != Transform3D.IDENTITY:
				w.human.global_transform = w.rise_from.interpolate_with(upright, k)
			else:
				w.human.global_transform = upright
			if w.state == S.RISE and w.fall_time > 1.6 and w.human.anim == &"sit_ground":
				w.human.play(&"rise")
			if w.state == S.RISE and w.fall_time > 2.2:
				w.human.play(&"idle")
			if w.state == S.RISE and w.fall_time > 3.2:
				_back_on_feet(w)


func _back_on_feet(w: Walker) -> void:
	w.human.live = false
	w.rise_from = Transform3D.IDENTITY
	w.set_flags(false, false, -1)
	w.pause = 1.0
	w.hurry = true
	if w.guest:
		w.state = S.ROAM
		w.home.y = w.pos.y
	else:
		sys.join_sidewalk(w)


func _call_help() -> void:
	var t := sys.session.traffic as TrafficSystem
	if t and t.density > 0.0:
		t.spawn_emergency()
