class_name SandboxCommands
extends RefCounted
## Comandos do painel do selecionado que só fazem sentido para um tipo: assumir
## personagem, sentar, dirigir, consertar.

const SIT_REACH := 20.0

var mode: SandboxMode


func possess(a: Actor) -> void:
	if a == mode.game.player and not mode.is_flying():
		return
	SandboxItem.set_frozen(a, false)
	a.set_meta(SandboxActors.EMOTE, "")
	a.stop_emote()
	mode.take_player(a)
	mode.touch()
	Events.toast.emit("Você assumiu o controle")


func toggle_ragdoll(a: Actor) -> void:
	mode.undo.begin("Ragdoll", [mode.world.uid_of(a)])
	var down := SandboxItem.is_ragdoll(a)
	SandboxItem.set_frozen(a, false)
	if down:
		mode.links.remove_of(mode.world.uid_of(a))
		a.recover()
	else:
		if a.vehicle:
			a.exit_vehicle()
		a.go_ragdoll()
	mode.undo.commit()
	mode.touch()


## Passa para a próxima ordem: ficar, passear, seguir, sem reação.
func next_orders(a: Actor) -> void:
	var brain := NpcBrain.attach(a)
	mode.undo.begin("Ordem", [mode.world.uid_of(a)])
	brain.set_orders(((brain.orders + 1) % NpcBrain.Orders.size()) as NpcBrain.Orders)
	mode.undo.commit()
	mode.touch()
	Events.toast.emit("%s: %s" % [brain.persona.name, NpcBrain.ORDER_NAMES[brain.orders].to_lower()])


func emote(a: Actor, emote_id: String) -> void:
	mode.undo.begin("Pose", [mode.world.uid_of(a)])
	SandboxActors.play(a, emote_id)
	mode.undo.commit()
	mode.touch()


## Senta no veículo selecionado ou no mais próximo, no primeiro banco livre.
func sit(a: Actor) -> void:
	if a.vehicle:
		a.exit_vehicle()
		mode.touch()
		return
	var v := _vehicle_for(a)
	if v == null:
		Events.toast.emit("Nenhum veículo por perto")
		return
	SandboxItem.set_frozen(a, false)
	if SandboxItem.is_ragdoll(a):
		a.recover()
	a.enter_vehicle(v, 0 if v.driver == null else 1)
	mode.touch()


func drive(v: Vehicle) -> void:
	var me := mode.game.player
	if SandboxItem.is_held_still(v):
		SandboxItem.set_frozen(v, false)
		SandboxItem.set_physics(v, true)
	if v.driver and v.driver != me:
		v.driver.exit_vehicle()
	mode.set_flying(false)
	if SandboxItem.is_ragdoll(me):
		me.recover()
	me.enter_vehicle(v)
	mode.touch()


func repair(v: Vehicle) -> void:
	v.repair()
	mode.touch()
	Events.toast.emit("Consertado")


func flip(v: Vehicle) -> void:
	mode.undo.begin("Desvirar", [mode.world.uid_of(v)])
	v.flip_upright()
	mode.undo.commit()
	mode.touch()


func _vehicle_for(a: Actor) -> Vehicle:
	for e: Node3D in mode.selection.items():
		if e is Vehicle:
			return e
	var best: Vehicle = null
	var best_d := SIT_REACH
	var from := a.focus_point()
	for n: Node in mode.game.find_children("*", "RigidBody3D", true, false):
		if n is Vehicle and (n as Vehicle).is_visible_in_tree():
			var d := (n as Vehicle).global_position.distance_to(from)
			if d < best_d:
				best_d = d
				best = n
	return best
