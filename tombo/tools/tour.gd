extends SceneTree
## Fotografa cada tela do menu numa folha só: --out=/caminho.png (use com xvfb).


func _initialize() -> void:
	var out := "/tmp/tour.png"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	root.size = Vector2i(1280, 720)
	await process_frame
	change_scene_to_file("res://src/ui/menu/main_menu.tscn")
	await create_timer(0.6).timeout
	var menu: Variant = current_scene
	var ids: Array = menu.SCREENS.keys()
	var sheet := Image.create(1280 * 2, 720 * ceili(ids.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in ids.size():
		menu.open(ids[i])
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, 1280, 720), Vector2i(i % 2 * 1280, i / 2 * 720))
	sheet.save_png(out)
	print("telas: ", ids)
	quit()
