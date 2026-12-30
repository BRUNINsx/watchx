class_name SandboxActors
extends RefCounted
## O que o Sandbox faz só com personagens: pose de ragdoll guardada osso a osso,
## emotes, sentar no veículo.

const LOOK := &"sb_look"
const EMOTE := &"sb_emote"
## Tempo mínimo caído enquanto alguém segura ou liga o corpo a algo.
const HOLD_TIME := 3600.0


static func set_look(a: Actor, look: Dictionary) -> void:
	a.set_meta(LOOK, look.duplicate(true))
	a.apply_look(look)


static func capture(a: Actor, data: Dictionary) -> void:
	data["look"] = (a.get_meta(LOOK, {}) as Dictionary).duplicate(true)
	data["player"] = a.is_player
	data["emote"] = a.get_meta(EMOTE, "")
	var brain := NpcBrain.of(a)
	if brain:
		data["npc"] = brain.save()
	if SandboxItem.is_ragdoll(a):
		var bones := {}
		for b: PhysicsBody3D in SandboxItem.bodies(a):
			bones[String(a.get_path_to(b))] = SandboxJson.from_xf(b.global_transform)
		data["bones"] = bones


static func apply(a: Actor, raw: Dictionary) -> void:
	var look := SandboxJson.dict(raw.get("look"))
	if raw.has("look") or not a.has_meta(LOOK):
		set_look(a, look)
	var npc := SandboxJson.dict(raw.get("npc"))
	var brain := NpcBrain.attach(a, int(SandboxJson.num(npc.get("id"), 0.0)))
	brain.restore(npc)
	var state := SandboxJson.dict(raw.get("state"))
	if not state.is_empty():
		a.apply_state(state)
	var bones := SandboxJson.dict(raw.get("bones"))
	if bones.is_empty():
		var xf := SandboxJson.to_xf(raw.get("xf"), a.global_transform)
		if SandboxItem.is_ragdoll(a):
			stand_at(a, xf)
		else:
			a.teleport(xf)
	_finish(a, raw, bones)


## Os ossos só existem na física depois de o ragdoll ligar, e a pose de um emote
## só aparece depois de a animação rodar: por isso termina alguns passos depois.
static func _finish(a: Actor, raw: Dictionary, bones: Dictionary) -> void:
	var freeze := SandboxJson.flag(raw.get("frozen"))
	var emote := SandboxJson.text(raw.get("emote"))
	var tree := a.get_tree()
	if not bones.is_empty():
		a.go_ragdoll(Vector3.ZERO, Vector3.INF, HOLD_TIME if freeze else 1.5)
		await tree.physics_frame
		await tree.physics_frame
		if not is_instance_valid(a):
			return
		for b: PhysicsBody3D in SandboxItem.bodies(a):
			var key := String(a.get_path_to(b))
			if bones.has(key):
				b.global_transform = SandboxJson.to_xf(bones[key], b.global_transform)
				SandboxItem.set_velocity(b, Vector3.ZERO, Vector3.ZERO)
				b.reset_physics_interpolation()
	elif not emote.is_empty() and Catalog.has("emotes", emote):
		play(a, emote)
		if freeze:
			for i in 40:
				await tree.physics_frame
	if freeze:
		await tree.physics_frame
		if is_instance_valid(a):
			SandboxItem.set_frozen(a, true)


static func play(a: Actor, emote: String) -> void:
	SandboxItem.set_frozen(a, false)
	if SandboxItem.is_ragdoll(a):
		a.recover()
	a.set_meta(EMOTE, emote)
	if emote.is_empty():
		a.stop_emote()
	else:
		a.play_emote(emote)


## Derruba e mantém no chão enquanto houver motivo (Mão física, ligação).
static func hold_down(a: Actor, at := Vector3.INF) -> void:
	SandboxItem.set_frozen(a, false)
	if a.vehicle:
		a.exit_vehicle()
	a.go_ragdoll(Vector3.ZERO, at, HOLD_TIME)


## Fim do motivo: volta a contar o tempo normal para levantar.
static func let_go(a: Actor) -> void:
	if is_instance_valid(a) and SandboxItem.is_ragdoll(a):
		a.go_ragdoll(Vector3.ZERO, Vector3.INF, 1.0)


static func stand_at(a: Actor, xf: Transform3D) -> void:
	SandboxItem.set_frozen(a, false)
	if a.vehicle:
		a.exit_vehicle()
	if SandboxItem.is_ragdoll(a):
		a.recover()
	a.teleport(xf)


## Osso mais perto do ponto (null se ainda não há ragdoll).
static func nearest_bone(a: Actor, at: Vector3) -> PhysicsBody3D:
	var best: PhysicsBody3D = null
	var best_d := INF
	for b: PhysicsBody3D in SandboxItem.bodies(a):
		var d := b.global_position.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = b
	return best
