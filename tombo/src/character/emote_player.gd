class_name EmotePlayer
extends RefCounted
## Danças, gestos, poses e reações de data/emotes.json. Mover, pular, agachar ou
## levar um golpe interrompe.

var a: Actor
var current := ""


func _init(actor: Actor) -> void:
	a = actor
	a.animator.action_finished.connect(_on_finished)


func play(id: String) -> void:
	var def := Catalog.get_def("emotes", id)
	if def.is_empty() or not a.animator.has_clip(def.clip):
		push_warning("Emote sem definição ou clipe: %s" % id)
		return
	if a.mode not in [Actor.Mode.CONTROLLED, Actor.Mode.EMOTE] or not a.is_on_floor():
		return
	if a.locomotion.speed() > 0.6 or a.hands.is_busy():
		if def.kind == "gesto":
			a.animator.play_upper(def.clip)
			a.express(def.get("expr", "neutro"), 1.6)
		return
	a.locomotion.reset()
	a.set_capsule_height(Actor.HEIGHT)
	a.set_mode(Actor.Mode.EMOTE)
	a.animator.play_action(def.clip, 0.25)
	current = id
	a.express(def.get("expr", "neutro"))
	if a.is_player:
		Profile.add_stat("emotes", 1)


func stop() -> void:
	if a.mode == Actor.Mode.EMOTE:
		cancel()


func cancel() -> void:
	if not current.is_empty():
		a.express("neutro")
	current = ""
	if a.mode == Actor.Mode.EMOTE:
		a.set_mode(Actor.Mode.CONTROLLED)
		a.animator.set_state("stand", 0.22)


func _on_finished(clip: StringName) -> void:
	if a.mode != Actor.Mode.EMOTE or current.is_empty():
		return
	var def := Catalog.get_def("emotes", current)
	# Pose sem loop segura o último quadro; gesto e reação voltam sozinhos.
	if def.clip == clip and not def.get("loop", false) and def.kind != "pose":
		cancel()
