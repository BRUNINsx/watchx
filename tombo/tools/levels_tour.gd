extends SceneTree
## Uma foto do começo de cada fase, mais a checagem de spawn, zonas e alvos.
## --out=/x.png --at=2 (segundos de jogo antes da foto)


func _initialize() -> void:
	var opt := {"out": "/tmp/fases.png", "at": "1.2"}
	for arg: String in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else ""
	root.size = Vector2i(960, 540)
	await process_frame
	var game: Node = root.get_node("Game")
	var levels: Array = root.get_node("Catalog").call("all", "levels")
	var sheet := Image.create(1920, 540 * ceili(levels.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in levels.size():
		var def: Dictionary = levels[i]
		await game.call("start_level", def.id)
		var gp: Variant = game.get("gameplay")
		for f in int(float(opt.at) * 60):
			await physics_frame
		var spawn := "spawn_" + String(def.get("spawn", "player"))
		print(def.id, " spawn=", get_nodes_in_group(spawn).size(), " jogador=", gp.player.global_position.snapped(Vector3.ONE * 0.1), " modo=", gp.player.mode, " veiculo=", is_instance_valid(gp.vehicle), " objetivos=", JSON.stringify(def.objectives).left(260))
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	sheet.save_png(opt.out)
	quit()
