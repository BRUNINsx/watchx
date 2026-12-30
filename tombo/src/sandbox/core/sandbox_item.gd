class_name SandboxItem
extends RefCounted
## Operações que valem para tudo que o Sandbox manipula: Prop, Vehicle, Actor ou
## um RigidBody3D solto do mapa. O estado próprio do Sandbox (congelado, física,
## colisão, cor) fica em metadados do nó, para não exigir nada dos outros donos.

const FROZEN := &"sb_frozen"
const NO_PHYSICS := &"sb_no_physics"
const NO_COLLISION := &"sb_no_collision"
const SCALE := &"sb_scale"

## Corpo com a colisão desligada mora aqui: a mira ainda o acha, ninguém mais.
const GHOST_LAYER := 1 << 8
const AIM_MASK := Layers.WORLD | Layers.PROPS | Layers.VEHICLES | Layers.CHARACTER | Layers.RAGDOLL | GHOST_LAYER

## Quantos corpos cada tipo consome do orçamento de física.
const BODY_COST := {"prop": 1, "body": 1, "vehicle": 4, "actor": 12}
const MIN_SCALE := 0.25
const MAX_SCALE := 4.0


## Sobe a árvore a partir do corpo atingido até a coisa inteira.
static func entity_of(node: Node) -> Node3D:
	var loose: Node3D = null
	while node:
		if node is Prop or node is Vehicle or node is Actor:
			return node
		if node is RigidBody3D and loose == null:
			loose = node
		node = node.get_parent()
	return loose


static func kind_of(e: Node3D) -> String:
	if e is Prop:
		return "prop"
	if e is Vehicle:
		return "vehicle"
	return "actor" if e is Actor else "body"


static func id_of(e: Node3D) -> String:
	if e is Prop:
		return (e as Prop).prop_id
	return (e as Vehicle).vehicle_id if e is Vehicle else ""


static func display_name(e: Node3D) -> String:
	match kind_of(e):
		"prop":
			return String(Catalog.get_def("props", id_of(e)).get("name", "Objeto"))
		"vehicle":
			return String(Catalog.get_def("vehicles", id_of(e)).get("name", "Veículo"))
		"actor":
			return "Você" if (e as Actor).is_player else _npc_name(e as Actor)
	return "Peça solta"


static func _npc_name(a: Actor) -> String:
	var brain := NpcBrain.of(a)
	return "%s, %s" % [brain.persona.name, brain.persona.trait_name()] if brain else "Voluntário"


static func is_ragdoll(e: Node3D) -> bool:
	return e is Actor and (e as Actor).mode == Actor.Mode.RAGDOLL


## Corpos simulados: o próprio objeto, ou os ossos de um personagem em ragdoll.
static func bodies(e: Node3D) -> Array[PhysicsBody3D]:
	var out: Array[PhysicsBody3D] = []
	if e is RigidBody3D:
		out.append(e)
	elif is_ragdoll(e):
		for n: Node in e.find_children("*", "PhysicsBody3D", true, false):
			if n is RigidBody3D or n is PhysicalBone3D:
				out.append(n)
	return out


static func body_rids(e: Node3D) -> Array[RID]:
	var out: Array[RID] = []
	if e is CollisionObject3D:
		out.append((e as CollisionObject3D).get_rid())
	for n: Node in e.find_children("*", "PhysicsBody3D", true, false):
		out.append((n as PhysicsBody3D).get_rid())
	return out


static func mass_of(e: Node3D) -> float:
	var total := 0.0
	for b: PhysicsBody3D in bodies(e):
		total += float(b.get("mass"))
	return total if total > 0.0 else 75.0


# --- Posição ------------------------------------------------------------------

static func transform_of(e: Node3D) -> Transform3D:
	if is_ragdoll(e):
		return Transform3D(Basis.IDENTITY, (e as Actor).focus_point())
	return e.global_transform.orthonormalized()


## Leva a coisa inteira (ossos juntos) para `to`, parada.
static func place(e: Node3D, to: Transform3D) -> void:
	if is_ragdoll(e):
		var delta := to * transform_of(e).affine_inverse()
		for b: PhysicsBody3D in bodies(e):
			b.global_transform = delta * b.global_transform
			set_velocity(b, Vector3.ZERO, Vector3.ZERO)
			b.reset_physics_interpolation()
	elif e.has_method("teleport"):
		e.call("teleport", to)
	else:
		e.global_transform = to
		if e is RigidBody3D:
			set_velocity(e as RigidBody3D, Vector3.ZERO, Vector3.ZERO)
		e.reset_physics_interpolation()


static func set_velocity(b: PhysicsBody3D, linear: Vector3, angular: Vector3) -> void:
	b.set("linear_velocity", linear)
	b.set("angular_velocity", angular)


## Muda a velocidade de todos os corpos de uma vez (não estica as juntas).
static func add_velocity(e: Node3D, dv: Vector3) -> void:
	if e is Actor and not is_ragdoll(e):
		(e as Actor).go_ragdoll(dv)
		return
	for b: PhysicsBody3D in bodies(e):
		wake(b)
		b.set("linear_velocity", (b.get("linear_velocity") as Vector3) + dv)


static func wake(b: PhysicsBody3D) -> void:
	PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)


# --- Estados ------------------------------------------------------------------

static func is_frozen(e: Node3D) -> bool:
	return e.get_meta(FROZEN, false)


## Física desligada: vira cenário. A Mão física não pega e nada empurra.
static func has_physics(e: Node3D) -> bool:
	return not e.get_meta(NO_PHYSICS, false)


## Colisão desligada: atravessa objetos, veículos e gente, mas o mapa ainda segura
## (senão o objeto cairia para sempre).
static func is_solid(e: Node3D) -> bool:
	return not e.get_meta(NO_COLLISION, false)


static func set_frozen(e: Node3D, on: bool) -> void:
	e.set_meta(FROZEN, on)
	_apply_hold(e)


static func set_physics(e: Node3D, on: bool) -> void:
	e.set_meta(NO_PHYSICS, not on)
	_apply_hold(e)


static func is_held_still(e: Node3D) -> bool:
	return is_frozen(e) or not has_physics(e)


static func _apply_hold(e: Node3D) -> void:
	var hold := is_held_still(e)
	if e is Actor:
		_hold_actor(e as Actor, hold)
	elif e is RigidBody3D:
		var body := e as RigidBody3D
		body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		body.freeze = hold
		if not hold:
			wake(body)


## Personagem congelado para por inteiro: script, animação e ossos. O modo
## MAKE_STATIC deixa a mira e as colisões ainda o encontrarem.
static func _hold_actor(a: Actor, hold: bool) -> void:
	if hold:
		var all: Array[Node] = [a]
		all.append_array(a.find_children("*", "PhysicsBody3D", true, false))
		for n: Node in all:
			(n as CollisionObject3D).disable_mode = CollisionObject3D.DISABLE_MODE_MAKE_STATIC
	a.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT


## Devolve false se este tipo não permite (o personagem troca as próprias camadas
## ao virar ragdoll).
static func set_solid(e: Node3D, on: bool) -> bool:
	if e is not RigidBody3D:
		return false
	if is_solid(e) == on:
		return true
	var body := e as RigidBody3D
	if on:
		body.collision_layer = body.get_meta(&"sb_layer", Layers.PROPS)
		body.collision_mask = body.get_meta(&"sb_mask", Layers.MASK_PROP)
	else:
		body.set_meta(&"sb_layer", body.collision_layer)
		body.set_meta(&"sb_mask", body.collision_mask)
		body.collision_layer = GHOST_LAYER
		body.collision_mask = Layers.WORLD
	body.set_meta(NO_COLLISION, not on)
	wake(body)
	return true


static func scale_of(e: Node3D) -> float:
	return (e as Prop).scale_factor if e is Prop else 1.0


## Só objetos mudam de tamanho: roda, suspensão e esqueleto dependem da medida real.
static func set_scale(e: Node3D, s: float) -> bool:
	if e is not Prop:
		return false
	(e as Prop).set_scale_factor(clampf(s, MIN_SCALE, MAX_SCALE))
	return true
