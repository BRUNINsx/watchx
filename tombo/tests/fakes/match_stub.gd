extends RefCounted
## Regras se testam em chão vazio: `on` troca o mapa por uma arena sem objetos.
static func arena(on: bool) -> void:
	var def: Dictionary = Catalog.get_def("maps", "vila_tombo")
	if not def.has("real_scene"):
		def.real_scene = def.scene
	def.scene = "res://tests/sandbox/arena.tscn" if on else def.real_scene


## Troca jogador e veículo da partida pelos de mentira.


static func swap(gp: Node) -> void:
	for slot: String in ["player", "vehicle"]:
		var old: Variant = gp.get(slot)
		if is_instance_valid(old):
			(old as Node).queue_free()
		var script := "res://tests/fakes/fake_%s.gd" % ("actor" if slot == "player" else "vehicle")
		var node: Node3D = (load(script) as GDScript).new()
		gp.get("world").add_child(node)
		node.global_position = Vector3(0, 0, 0) if slot == "player" else Vector3(5, 0.5, 0)
		gp.set(slot, node)
	gp.get("player").set("is_player", true)
	gp.call("set_control_target", gp.get("player"))
	# A câmera do jogo consulta módulos que o ator de mentira não tem.
	(gp.get("camera") as Node).process_mode = Node.PROCESS_MODE_DISABLED
