class_name SandboxLinks
extends Node3D
## Cria, remove e guarda as ligações, e resolve cordas e elásticos por impulso
## a cada passo de física.

signal changed()

const ITERATIONS := 4
const STIFF := 0.35          ## fração do excesso corrigida por passo
const MAX_CORRECTION := 6.0  ## m/s: corda muito esticada volta sem dar tranco
const ELASTIC_HZ := 0.9
const ELASTIC_DAMPING := 0.3

var world: SandboxWorld

var _links: Dictionary = {}  # uid -> SandboxLink
var _next := 1


func all() -> Array[SandboxLink]:
	var out: Array[SandboxLink] = []
	for l: SandboxLink in _links.values():
		out.append(l)
	return out


func find(uid: int) -> SandboxLink:
	return _links.get(uid)


func links_of(uid: int) -> Array[SandboxLink]:
	return all().filter(func(l: SandboxLink) -> bool: return l.a_uid == uid or l.b_uid == uid)


## Tudo que anda junto com `uid`. `rigid_only`: só solda, dobradiça e eixo.
func group_of(uid: int, rigid_only := true) -> Array[int]:
	var seen: Array[int] = [uid]
	var i := 0
	while i < seen.size():
		for l: SandboxLink in links_of(seen[i]):
			if rigid_only and l.is_flexible():
				continue
			for other: int in [l.a_uid, l.b_uid]:
				if other != 0 and not seen.has(other):
					seen.append(other)
		i += 1
	return seen


## `body_b` null prende ao mapa. Pontos e eixo em coordenadas do mundo.
func connect_bodies(type: String, body_a: PhysicsBody3D, at_a: Vector3, body_b: PhysicsBody3D, at_b: Vector3,
		world_axis := Vector3.UP, motor := 0.0) -> SandboxLink:
	var l := SandboxLink.new()
	l.type = type
	l.a = body_a
	l.b = body_b
	l.a_uid = world.uid_of(SandboxItem.entity_of(body_a))
	l.b_uid = world.uid_of(SandboxItem.entity_of(body_b)) if body_b else 0
	l.a_local = body_a.global_transform.affine_inverse() * at_a
	l.b_local = body_b.global_transform.affine_inverse() * at_b if body_b else at_b
	l.axis = (body_a.global_basis.inverse() * world_axis).normalized()
	l.length = maxf(at_a.distance_to(at_b), 0.1)
	l.motor = motor
	_add(l, _next)
	return l


func remove(uid: int) -> void:
	var l := find(uid)
	if l == null:
		return
	_links.erase(uid)
	l.queue_free()
	# O corpo que estava pendurado pode estar dormindo.
	for body: PhysicsBody3D in [l.a, l.b]:
		if is_instance_valid(body):
			SandboxItem.wake(body)
	for end: int in [l.a_uid, l.b_uid]:
		var e := world.find(end)
		if e is Actor and links_of(end).is_empty() and not SandboxItem.is_frozen(e):
			SandboxActors.let_go(e as Actor)
	changed.emit()


func remove_of(uid: int) -> void:
	for l: SandboxLink in links_of(uid):
		remove(l.uid)


func clear() -> void:
	for uid: int in _links.keys():
		remove(uid)
	_next = 1


# --- Retrato --------------------------------------------------------------------

func capture(l: SandboxLink) -> Dictionary:
	return {
		"uid": l.uid, "type": l.type, "a": l.a_uid, "b": l.b_uid,
		"a_body": _body_key(l.a_uid, l.a), "b_body": _body_key(l.b_uid, l.b),
		"a_local": SandboxJson.from_vec(l.a_local), "b_local": SandboxJson.from_vec(l.b_local),
		"axis": SandboxJson.from_vec(l.axis), "length": l.length, "motor": l.motor,
	}


## Refaz a ligação se as duas pontas existirem. null = pulada.
func restore(raw: Dictionary) -> SandboxLink:
	var type := SandboxJson.text(raw.get("type"))
	if not SandboxLink.TYPES.has(type):
		return null
	var uid := int(SandboxJson.num(raw.get("uid"), _next))
	if find(uid):
		remove(uid)
	var l := SandboxLink.new()
	l.type = type
	l.a_uid = int(SandboxJson.num(raw.get("a")))
	l.b_uid = int(SandboxJson.num(raw.get("b")))
	l.a = _body_of(l.a_uid, SandboxJson.text(raw.get("a_body")))
	l.b = _body_of(l.b_uid, SandboxJson.text(raw.get("b_body"))) if l.b_uid != 0 else null
	if l.a == null or (l.b_uid != 0 and l.b == null):
		l.free()
		return null
	l.a_local = SandboxJson.to_vec(raw.get("a_local"))
	l.b_local = SandboxJson.to_vec(raw.get("b_local"))
	l.axis = SandboxJson.to_vec(raw.get("axis"), Vector3.UP).normalized()
	if l.axis.is_zero_approx():
		l.axis = Vector3.UP
	l.length = maxf(SandboxJson.num(raw.get("length"), 1.0), 0.1)
	l.motor = clampf(SandboxJson.num(raw.get("motor")), -40.0, 40.0)
	_add(l, uid)
	return l


## Refaz várias. As presas a um osso esperam o ragdoll assumir a pose, senão a
## junta guardaria a posição errada. Devolve quantas não deu para refazer.
func restore_all(raws: Array) -> int:
	var skipped := 0
	var late: Array[Dictionary] = []
	for raw: Variant in raws:
		var data := SandboxJson.dict(raw)
		var b_uid := int(SandboxJson.num(data.get("b")))
		var a := world.find(int(SandboxJson.num(data.get("a"))))
		var b := world.find(b_uid)
		if a == null or (b == null and b_uid != 0) or not SandboxLink.TYPES.has(SandboxJson.text(data.get("type"))):
			skipped += 1
		elif a is Actor or b is Actor:
			late.append(data)
		elif restore(data) == null:
			skipped += 1
	if not late.is_empty():
		_restore_late(late)
	return skipped


func _restore_late(late: Array[Dictionary]) -> void:
	for i in 4:
		await get_tree().physics_frame
	if is_inside_tree():
		for data: Dictionary in late:
			restore(data)


## Vazio = o corpo raiz; senão o caminho do osso dentro do personagem.
func _body_key(uid: int, body: PhysicsBody3D) -> String:
	var e := world.find(uid) if uid != 0 else null
	return String(e.get_path_to(body)) if e and body and e != body else ""


func _body_of(uid: int, key: String) -> PhysicsBody3D:
	var e := world.find(uid)
	if e == null:
		return null
	if key.is_empty():
		return e as RigidBody3D
	return e.get_node_or_null(key) as PhysicsBody3D


func _add(l: SandboxLink, uid: int) -> void:
	l.uid = uid
	_next = maxi(_next, uid + 1)
	_links[uid] = l
	add_child(l)
	l.build()
	changed.emit()


# --- Cordas e elásticos -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	var flexible: Array[SandboxLink] = []
	for l: SandboxLink in all():
		if not l.is_alive():
			remove(l.uid)
		elif l.is_flexible() and _is_awake(l):
			flexible.append(l)
	# Várias passadas: numa corrente de cordas, uma puxa a outra.
	for i in ITERATIONS if flexible.size() > 1 else 1:
		for l: SandboxLink in flexible:
			# A mola já é exata numa passada; repetir a deixaria mais dura.
			if i == 0 or l.type == "rope":
				_solve(l, delta)


func _is_awake(l: SandboxLink) -> bool:
	for body: PhysicsBody3D in [l.a, l.b]:
		if body and not _is_static(body) and not PhysicsServer3D.body_get_state(body.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING):
			return true
	return false


static func _is_static(body: PhysicsBody3D) -> bool:
	return PhysicsServer3D.body_get_mode(body.get_rid()) == PhysicsServer3D.BODY_MODE_STATIC


## Impulso só de puxar ao longo da corda, calculado com a massa efetiva nas duas
## pontas. No elástico, a mesma conta com mola implícita (não explode).
func _solve(l: SandboxLink, dt: float) -> void:
	var pa := l.anchor_a()
	var pb := l.anchor_b()
	var line := pb - pa
	var dist := line.length()
	if dist < 0.001:
		return
	var n := line / dist
	var ends: Array = []
	var k := 0.0        # inverso da massa efetiva
	var speed := 0.0    # velocidade de afastamento, com a gravidade do próximo passo
	for side: Array in [[l.a, pa, -1.0], [l.b, pb, 1.0]]:
		var body: PhysicsBody3D = side[0]
		if body == null or _is_static(body):
			continue
		var s := PhysicsServer3D.body_get_direct_state(body.get_rid())
		var com := s.transform.origin + s.center_of_mass
		var r: Vector3 = side[1] - com
		var rn := r.cross(n)
		k += s.inverse_mass + rn.dot(s.inverse_inertia_tensor * rn)
		speed += side[2] * n.dot(s.linear_velocity + s.angular_velocity.cross(r) + s.total_gravity * dt)
		ends.append([s, side[1] - s.transform.origin, side[2]])
	if k <= 0.0:
		return
	var stretch := dist - l.length
	var pull := 0.0
	if l.type == "elastic":
		if stretch <= 0.0:
			return
		var omega := TAU * ELASTIC_HZ
		var stiffness := omega * omega / k
		var damping := 2.0 * ELASTIC_DAMPING * omega / k
		var gamma := 1.0 / (dt * (damping + dt * stiffness))
		pull = (speed + stretch * dt * stiffness * gamma) / (k + gamma)
	else:
		var bias := minf(stretch * STIFF / dt, MAX_CORRECTION) if stretch > 0.0 else stretch / dt
		pull = (speed + bias) / k
	if pull <= 0.0:
		return
	for end: Array in ends:
		var state: PhysicsDirectBodyState3D = end[0]
		state.apply_impulse(n * (-end[2] * pull), end[1])
