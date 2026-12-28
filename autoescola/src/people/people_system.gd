class_name PeopleSystem
extends Node3D
## Pedestres da sessão: povoa as calçadas em volta do jogador, cuida de quem é
## atingido e atende ao exame e ao modo livre. `config.peds` (0..1) é a densidade.

const S := Walker.State
const NEAR := 12.0
const GONE := 105.0
const TOPPLE := 2.0                 ## m/s: abaixo disto a pessoa só se desequilibra.
const HARD := 6.5                   ## m/s: acima, fica sentada esperando atendimento.

var session: Session
var net: RoadNet
var rng := RandomNumberGenerator.new()
var watch := CrossingWatch.new()
var mind := WalkerMind.new()
var walkers: Array[Walker] = []
var density := 0.0
var _spare: Array[Human] = []
var _sides := PackedInt32Array()
var _slow := 0.0
var _stray := 30.0
var _near: Array[RoadUser] = []


func setup(s: Session) -> void:
	session = s
	net = s.net
	process_physics_priority = 4
	rng.seed = int(s.config.get("seed", randi())) + 191
	density = clampf(float(s.config.get("peds", 0.0)), 0.0, 1.0)
	watch.setup(s)
	mind.setup(self)
	for i in net.walk_edges.size():
		var e := net.walk_edges[i]
		if e.kind == &"side" and net.walk_nodes[e.a].distance_squared_to(net.walk_nodes[e.b]) > 9.0:
			_sides.append(i)
	for i in target() * 3:
		if count() < target():
			_populate(true)


func target() -> int:
	return int(round(Quality.pedestrian_limit() * density)) if not _sides.is_empty() else 0


func count() -> int:
	return walkers.size()


func _focus() -> Vector3:
	return session.users.player.pos if session.users.player else Vector3.ZERO


func _physics_process(dt: float) -> void:
	for i in range(walkers.size() - 1, -1, -1):
		var w := walkers[i]
		if w.on_feet():
			mind.step(w, dt)
		else:
			_recover(w, dt)
	_impacts()
	_slow += dt
	if _slow > 0.5:
		_slow = 0.0
		_tidy()
		if count() < target():
			_populate(false)
	_stray -= dt
	if _stray < 0.0 and density > 0.0:
		_stray = rng.randf_range(50.0, 120.0) if _stray_cross() else 5.0


## Quem está a poucos metros de `w` (lista reaproveitada).
func nearby(w: Walker) -> Array[RoadUser]:
	_near.clear()
	for u in session.users.list:
		if u != w.user and u.pos.distance_squared_to(w.pos) < NEAR:
			_near.append(u)
		elif u.half_len > 1.0 and u.pos.distance_squared_to(w.pos) < 80.0:
			_near.append(u)
	return _near


# --- Povoar -----------------------------------------------------------------------------

func _add(look: Dictionary, at: Vector3, guest := false) -> Walker:
	var w := Walker.new()
	if _spare.is_empty() or guest:
		w.human = Human.create(look)
		add_child(w.human)
	else:
		w.human = _spare.pop_back()
		w.human.set_look(look)
		w.human.visible = true
		w.human.process_mode = Node.PROCESS_MODE_INHERIT
	w.human.live = false
	w.human.gaze = 0.0
	w.human.play(&"idle")
	w.guest = guest
	w.pos = at
	w.home = at
	w.goal = at
	w.pace = {"idoso": 0.85, "crianca": 1.15}.get(look.age, 1.35) * rng.randf_range(0.9, 1.1)
	w.offset = rng.randf_range(-0.2, 0.65)
	w.think = rng.randf() * 0.1
	w.user.vulnerable = look.age != "adulto"
	w.user.node = w.human
	w.user.pos = at
	w.human.global_position = at
	w.human.reset_physics_interpolation()
	walkers.append(w)
	session.users.add(w.user)
	return w


func _drop(w: Walker) -> void:
	walkers.erase(w)
	session.users.remove(w.user)
	if w.fall:
		w.fall.queue_free()
		w.fall = null
	for o in walkers:
		if o.leader == w:
			o.leader = null
			join_sidewalk(o)
	if is_instance_valid(w.human) and not w.human.is_queued_for_deletion():
		if w.guest:
			w.human.queue_free()
		else:
			w.human.visible = false
			w.human.process_mode = Node.PROCESS_MODE_DISABLED
			_spare.append(w.human)
	w.human = null


func _populate(first: bool) -> void:
	for i in 12:
		var id := _sides[rng.randi() % _sides.size()]
		var e := net.walk_edges[id]
		var at := net.walk_nodes[e.a].lerp(net.walk_nodes[e.b], rng.randf_range(0.15, 0.85))
		var far := at.distance_to(_focus())
		if far > 90.0 or far < 9.0 or not first and _seen(at, far):
			continue
		var w := _add(PersonLook.pick(rng, _age_for(at)), at)
		w.from = e.a if rng.randf() < 0.5 else e.b
		mind.take(w, w.from, id)
		w.facing = Vector3(w.goal.x - at.x, 0, w.goal.z - at.z).normalized()
		var kind := rng.randf()
		if kind < 0.22 and count() < target():
			_company(w, kind < 0.10)
		elif kind > 0.93:
			w.state = S.CHAT          # parado olhando o celular
			w.human.play(&"phone")
		return


## Um par: conversando parado ou andando junto.
func _company(w: Walker, talking: bool) -> void:
	var side := w.facing.cross(Vector3.UP)
	var o := _add(PersonLook.pick(rng, "adulto"), w.pos + side * 0.8)
	o.facing = w.facing
	if not talking:
		o.leader = w
		o.pace = w.pace
		return
	w.state = S.CHAT
	o.state = S.CHAT
	w.facing = side
	o.facing = -side
	w.human.play(&"talk")
	o.human.play(&"talk")


## Perto de escola há mais crianças.
func _age_for(at: Vector3) -> String:
	for z in net.zones:
		if z.kind == &"school" and (z.rect as Rect2).grow(25.0).has_point(Vector2(at.x, at.z)):
			return "crianca" if rng.randf() < 0.55 else "adulto"
	return ""


func _seen(at: Vector3, far: float) -> bool:
	var t := session.traffic as TrafficSystem
	return t.pool.seen(at) if t else far < 60.0


## Põe quem ficou sem rumo na calçada mais próxima.
func join_sidewalk(w: Walker) -> void:
	var best := -1
	var gap := INF
	for id in _sides:
		var e := net.walk_edges[id]
		var d := Geometry3D.get_closest_point_to_segment(w.pos, net.walk_nodes[e.a], net.walk_nodes[e.b]).distance_squared_to(w.pos)
		if d < gap:
			gap = d
			best = id
	if best < 0:
		w.state = S.ROAM
		w.home = w.pos
		return
	mind.take(w, net.walk_edges[best].a if rng.randf() < 0.5 else net.walk_edges[best].b, best)


func _tidy() -> void:
	for i in range(walkers.size() - 1, -1, -1):
		if i >= walkers.size():
			continue
		var w := walkers[i]
		var far := w.pos.distance_to(_focus())
		if not w.guest and not w.pinned and far > GONE:
			_drop(w)


# --- Travessia fora da faixa ---------------------------------------------------------------

## Rara: rua local, longe de qualquer faixa, sem carro por perto.
func _stray_cross() -> bool:
	for w in walkers:
		if w.state != S.WALK or w.leader or w.user.vulnerable or w.pos.distance_to(_focus()) < 30.0:
			continue
		var at := net.nearest(w.pos)
		if at.is_empty() or (at.lane as RoadLane).limit > 40.0 or (at.lane as RoadLane).junction >= 0 or not _no_crosswalk(w.pos):
			continue
		var dir := (at.lane as RoadLane).dir(at.s)
		var over := dir.cross(Vector3.UP).normalized()
		if over.dot((at.lane as RoadLane).point(at.s) - w.pos) < 0.0:
			over = -over
		var there := _sidewalk_at(w.pos, over)
		if there == Vector3.INF or not watch.street_empty(w.pos, there, w.pos.distance_to(there) / w.pace):
			continue
		w.state = S.CROSS
		w.edge = -1
		w.curb_a = w.pos + over * 1.0
		w.curb_b = there - over * 1.0
		w.curb_a.y = (at.lane as RoadLane).point(at.s).y
		w.curb_b.y = w.curb_a.y
		w.goal = there
		w.set_flags(true, false, -1)
		return true
	return false


func _no_crosswalk(p: Vector3) -> bool:
	for c in net.crosswalks:
		if p.distance_to((c.a + c.b) * 0.5) < 28.0:
			return false
	return true


func _sidewalk_at(from: Vector3, over: Vector3) -> Vector3:
	for id in _sides:
		var a := net.walk_nodes[net.walk_edges[id].a]
		var b := net.walk_nodes[net.walk_edges[id].b]
		var hit: Variant = Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z),
			Vector2(from.x + over.x * 4.0, from.z + over.z * 4.0), Vector2(from.x + over.x * 17.0, from.z + over.z * 17.0))
		if hit != null:
			return Vector3(hit.x, a.y, hit.y)
	return Vector3.INF


# --- Atropelamento ------------------------------------------------------------------------

func _impacts() -> void:
	for u in session.users.list:
		if u.kind == &"ped" or u.vel.length_squared() < 0.04 or not (u.is_player or u.node is SimVehicle or u.node is TrafficBody and (u.node as TrafficBody).knocked):
			continue
		var right := u.forward.cross(Vector3.UP)
		for w in walkers:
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
	for o in walkers:
		down += int(o.fall != null)
	w.human.live = true
	if down >= Quality.ragdoll_limit():
		w.state = S.SIT
		w.human.play(&"sit_ground")
		return
	w.state = S.DOWN
	w.human.play(&"limp")
	w.fall = PersonFall.new()
	add_child(w.fall)
	w.fall.start(w.human, push)


func _recover(w: Walker, dt: float) -> void:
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
			if w.state == S.SIT and session.traffic is TrafficSystem and (session.traffic as TrafficSystem).density > 0.0:
				(session.traffic as TrafficSystem).spawn_emergency()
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
		join_sidewalk(w)


# --- API -----------------------------------------------------------------------------------

## Modo livre: uma pessoa andando por ali. Liberar o nó devolvido desfaz o registro.
func spawn_at(pos: Vector3) -> Node3D:
	var w := _add(PersonLook.pick(rng), pos, true)
	w.state = S.ROAM
	w.pause = 1.5
	w.human.tree_exiting.connect(func() -> void:
		if walkers.has(w):
			_drop(w))
	return w.human


## Exame: garante alguém esperando na faixa `crosswalk_index`.
func make_wait_at(crosswalk_index: int) -> void:
	for i in net.walk_edges.size():
		var e := net.walk_edges[i]
		if e.kind != &"cross" or e.crosswalk != crosswalk_index:
			continue
		var here: int = e.a if rng.randf() < 0.5 else e.b
		var w := _add(PersonLook.pick(rng, "adulto"), net.walk_nodes[here])
		w.pinned = true
		mind.begin_wait(w, here, i)
		return


## Tira de perto quem estiver em pé (o jogador vai ser recolocado ali).
func clear_around(pos: Vector3, radius: float) -> void:
	for i in range(walkers.size() - 1, -1, -1):
		if i < walkers.size() and not walkers[i].guest and walkers[i].pos.distance_to(pos) < radius:
			_drop(walkers[i])
