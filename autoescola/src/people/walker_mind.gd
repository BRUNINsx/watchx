class_name WalkerMind
extends RefCounted
## Decide para onde o pedestre vai, quando atravessa e como reage a um carro.

const S := Walker.State

var sys: PeopleSystem
var net: RoadNet
var watch: CrossingWatch


func setup(s: PeopleSystem) -> void:
	sys = s
	net = s.net
	watch = s.watch


func step(w: Walker, dt: float) -> void:
	w.think -= dt
	if w.think <= 0.0:
		w.think = 0.1
		w.look_around = true
		if not w.on_duty:
			_react(w)
		_think(w, 0.1)
	_move(w, dt)


# --- Decisões, 10 vezes por segundo ---------------------------------------------------

func _think(w: Walker, dt: float) -> void:
	w.pause = maxf(w.pause - dt, 0.0)
	w.scare = maxf(w.scare - dt, 0.0)
	match w.state:
		S.WALK:
			if w.leader:
				_beside(w)
			elif _flat(w.goal - w.pos).length() < 0.45:
				_arrive(w)
		S.WAIT:
			_wait(w, dt)
		S.CROSS:
			if w.leader:
				_beside(w)
			else:
				w.user.crossing = _on_road(w)
				if _flat(w.goal - w.pos).length() < 0.45:
					_landed(w)
		S.ROAM:
			if _flat(w.goal - w.pos).length() < 0.4:
				w.pause = sys.rng.randf_range(1.5, 5.0)
				var a := sys.rng.randf() * TAU
				w.goal = w.home + Vector3(cos(a), 0, sin(a)) * sys.rng.randf_range(1.0, 4.0)
			var at := net.locate(w.pos, w.facing)
			w.set_flags(not at.is_empty() and at.inside, false, -1)


## Ainda está entre o começo da travessia e a guia do outro lado?
func _on_road(w: Walker) -> bool:
	var ab := _flat(w.curb_b - w.curb_a)
	return _flat(w.pos - w.curb_a).dot(ab) / maxf(ab.length_squared(), 0.01) < 1.0


## Chegou num nó: escolhe a próxima calçada ou travessia.
func _arrive(w: Walker) -> void:
	var here := w.to
	var options := PackedInt32Array()
	for e in net.walk_links[here]:
		if e != w.edge:
			options.append(e)
	if options.is_empty():
		options.append(w.edge)
	var e := options[sys.rng.randi() % options.size()]
	if net.walk_edges[e].kind == &"cross":
		begin_wait(w, here, e)
	else:
		take(w, here, e)


## Segue pela ligação `e` a partir do nó `here`.
func take(w: Walker, here: int, e: int) -> void:
	var k := net.walk_edges[e]
	w.state = S.WALK
	w.from = here
	w.to = k.b if k.a == here else k.a
	w.edge = e
	w.set_flags(false, false, -1)
	w.hurry = false
	_aim(w, w.offset)


func _aim(w: Walker, side: float) -> void:
	var b := net.walk_nodes[w.to]
	var dir := _flat(b - net.walk_nodes[w.from])
	w.goal = b + (dir.normalized().cross(Vector3.UP) * side if dir.length_squared() > 0.01 else Vector3.ZERO)


func begin_wait(w: Walker, here: int, e: int) -> void:
	var k := net.walk_edges[e]
	var c := net.crosswalks[k.crosswalk]
	w.state = S.WAIT
	w.from = here
	w.to = k.b if k.a == here else k.a
	w.edge = e
	w.wait = 0.0
	var p := net.walk_nodes[here]
	var a_first := p.distance_squared_to(c.a) < p.distance_squared_to(c.b)
	w.curb_a = c.a if a_first else c.b
	w.curb_b = c.b if a_first else c.a
	var across := _flat(w.curb_b - w.curb_a).normalized()
	w.side_push = clampf(w.offset, -c.width * 0.5 + 0.6, c.width * 0.5 - 0.6)
	# Espera meio metro atrás da guia.
	w.goal = Vector3(w.curb_a.x, p.y, w.curb_a.z) - across * 0.5 + across.cross(Vector3.UP) * w.side_push


func _wait(w: Walker, dt: float) -> void:
	var id: int = net.walk_edges[w.edge].crosswalk
	var c := net.crosswalks[id]
	if _flat(w.goal - w.pos).length() > 0.5:
		return
	var player := sys.session.users.player
	if w.pinned and (player == null or player.pos.distance_to(w.pos) > 70.0):
		w.set_flags(false, false, -1)
		return
	w.wait += dt
	_turn(w, _flat(w.curb_b - w.curb_a), 0.25)
	w.human.gaze = sin(w.wait * 1.9) * 0.9       # olha para os dois lados
	var free := not watch.covered(id)
	w.set_flags(false, free and watch.may_walk(id), id)
	if w.wait > 1.0 and free and watch.clear(id, w.pace):
		w.state = S.CROSS
		w.pinned = false
		w.human.gaze = 0.0
		var across := _flat(w.curb_b - w.curb_a).normalized()
		w.goal = net.walk_nodes[w.to] + across.cross(Vector3.UP) * w.side_push
		w.set_flags(true, false, id)
	elif w.wait > 45.0 and not w.pinned:          # desiste e segue pela calçada
		for e in net.walk_links[w.from]:
			if net.walk_edges[e].kind == &"side":
				take(w, w.from, e)
				return


func _landed(w: Walker) -> void:
	w.set_flags(false, false, -1)
	w.hurry = false
	if w.edge < 0:                    # atravessou fora da faixa: entra na calçada de lá
		sys.join_sidewalk(w)
		return
	w.state = S.WALK
	_arrive(w)


## Acompanha o par: mesmo passo, um ao lado do outro.
func _beside(w: Walker) -> void:
	var l := w.leader
	if l.human == null or not l.on_feet() or l.pos.distance_squared_to(w.pos) > 400.0:
		w.leader = null
		sys.join_sidewalk(w)
		return
	if l.state == S.CROSS and w.state != S.CROSS and (l.pos.distance_to(w.pos) > 2.5 or l.user.crosswalk >= 0 and not watch.may_walk(l.user.crosswalk)):
		w.leader = null               # ficou para trás: não entra na pista atrás do outro
		sys.join_sidewalk(w)
		return
	w.goal = l.pos + l.facing.cross(Vector3.UP) * 0.75 + l.facing * minf(l.v, 1.0) * 0.8
	w.goal.y = l.pos.y
	w.state = S.CROSS if l.state == S.CROSS else S.WALK
	w.hurry = l.hurry
	w.set_flags(l.user.crossing, l.user.waiting, l.user.crosswalk)
	if l.state == S.WAIT:
		_turn(w, l.facing, 0.2)


# --- Reação a carro ------------------------------------------------------------------

func _react(w: Walker) -> void:
	var move := w.facing * w.v
	var d := watch.danger(w.pos, move)
	if d.is_empty():
		if w.scare <= 0.0 and w.human.anim == &"startle":
			w.human.play(&"idle")
		return
	w.scare = 0.8
	if d[1] and not d[2]:             # se eu seguir, bate: fico
		w.pause = maxf(w.pause, 0.7)
		if w.v < 0.4 or d[0] < 0.7:
			w.human.play(&"startle")
	elif d[2]:                        # estou no caminho: saio para o lado mais perto
		w.pause = 0.0
		w.hurry = true
		w.pos += (d[3] as Vector3) * 0.16
		w.v = maxf(w.v, 1.5)


# --- Andar ------------------------------------------------------------------------------

func _move(w: Walker, dt: float) -> void:
	var to := _flat(w.goal - w.pos)
	var dist := to.length()
	var want := 0.0
	if w.state != S.CHAT and w.pause <= 0.0 and dist > 0.12:
		want = minf(w.pace * (1.9 if w.hurry else 1.0), dist * 2.5 + 0.2)
		if w.leader:
			want = clampf(dist * 1.6, 0.0, w.pace * 1.8)
	var dir := to / dist if dist > 0.01 else w.facing
	if want > 0.0:
		if w.look_around:
			w.look_around = false
			w.room = _room(w, dir)
		var room := w.room
		dir = (dir + dir.cross(Vector3.UP) * room.x).normalized()
		want *= room.y
		w.blocked = w.blocked + dt if room.y < 0.1 else 0.0
		if w.blocked > 3.0 and w.state == S.WALK and w.edge >= 0 and w.leader == null:
			w.blocked = 0.0           # calçada tomada: volta
			var back := w.from
			w.from = w.to
			w.to = back
			_aim(w, w.offset)
		elif w.blocked > 2.5 and w.state == S.CROSS and w.leader == null:
			w.blocked = 0.0           # passagem tomada: volta para o lado de onde veio
			_go_back(w)
	w.v = move_toward(w.v, want, dt * (3.0 if want > w.v else 5.0))
	if w.v > 0.05:
		_turn(w, dir, minf(dt * 7.0, 1.0))
		w.pos += dir * w.v * dt
	w.pos.y = _height(w)
	w.user.pos = w.pos
	w.user.forward = w.facing
	w.user.vel = dir * w.v
	w.human.global_transform = Transform3D(Basis.looking_at(w.facing, Vector3.UP), w.pos)
	if w.human.anim in [&"idle", &"walk", &"run", &"stagger", &"startle"] and (w.v > 0.1 or w.human.anim in [&"walk", &"run"]):
		w.human.walk_at(w.v)


func _go_back(w: Walker) -> void:
	var a := w.curb_a
	w.curb_a = w.curb_b
	w.curb_b = a
	var across := _flat(w.curb_b - w.curb_a).normalized()
	w.goal = w.curb_b + across
	if w.edge >= 0:
		var back := w.from
		w.from = w.to
		w.to = back
		w.side_push = -w.side_push
		w.goal = net.walk_nodes[w.to] + across.cross(Vector3.UP) * w.side_push
	w.goal.y = w.home.y


## Na pista a pessoa pisa no nível da rua; a guia sobe em 30 cm.
func _height(w: Walker) -> float:
	if w.state == S.ROAM or w.state == S.CHAT:
		return w.pos.y
	if w.state == S.CROSS:
		var ab := _flat(w.curb_b - w.curb_a)
		var len := ab.length()
		var s := _flat(w.pos - w.curb_a).dot(ab / maxf(len, 0.01))
		var road := lerpf(w.curb_a.y, w.curb_b.y, clampf(s / maxf(len, 0.01), 0.0, 1.0))
		var walk := w.goal.y if s > len * 0.5 else w.home.y
		return lerpf(walk, road, smoothstep(-0.15, 0.15, minf(s, len - s)))
	if w.leader or w.to < 0 or w.from < 0:
		return lerpf(w.pos.y, w.goal.y, 0.2)
	var a := net.walk_nodes[w.from]
	if w.state == S.WAIT:
		w.home.y = a.y
		return a.y
	var b := net.walk_nodes[w.to]
	var ab := _flat(b - a)
	w.home.y = lerpf(a.y, b.y, clampf(_flat(w.pos - a).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0))
	return w.home.y


## (desvio lateral, fração da velocidade) por causa de quem está no caminho.
func _room(w: Walker, dir: Vector3) -> Vector2:
	var right := dir.cross(Vector3.UP)
	var out := Vector2(0, 1)
	for u in sys.nearby(w):
		var d := _flat(u.pos - w.pos)
		var along := d.dot(dir)
		var side := d.dot(right)
		if u.kind == &"ped":
			if along > -0.1 and along < 1.6 and absf(side) < 0.6 and (w.leader == null or u != w.leader.user):
				out.x += (-0.5 if side >= 0.0 else 0.5) * (1.7 - along)
				if along < 0.5 and absf(side) < 0.3:
					out.y = minf(out.y, 0.35)
			continue
		# Veículo na calçada ou parado na faixa: contorna se der, senão espera.
		var c := absf(u.forward.dot(dir))
		var sn := sqrt(maxf(1.0 - c * c, 0.0))
		var deep := c * u.half_len + sn * u.half_width + 0.35
		var wide := sn * u.half_len + c * u.half_width + 0.35
		if along > -deep and along < deep + 1.4 and absf(side) < wide:
			if wide - absf(side) < 1.1:
				out.x += -0.9 if side >= 0.0 else 0.9
			if along > 0.0 and along < deep + 0.25:      # o que ficou para trás não prende
				out.y = 0.0 if wide - absf(side) > 0.5 else 0.4
	out.x = clampf(out.x, -1.2, 1.2)
	return out


static func _turn(w: Walker, dir: Vector3, k: float) -> void:
	var a := lerp_angle(atan2(-w.facing.x, -w.facing.z), atan2(-dir.x, -dir.z), k)
	w.facing = Vector3(-sin(a), 0, -cos(a))


static func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0, p.z)
