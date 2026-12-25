extends SceneTree
## Captura de tela para conferência visual (precisa de display: use tools/shot.sh).
## Args: --scene=res://x.tscn  ou  --free/--level/--sandbox (passam pelo boot)
##       --out=/caminho/base --at=1.5,4 (segundos) --size=1280x720
##       --cam=x,y,z --look=x,y,z  (câmera própria no lugar da do jogo)
##       --hold=acao:de:ate,acao2:de:ate   (segura ações do InputMap)
##       --preset=low|medium|high|ultra   (sem gravar nas preferências)
##       --look-delta=x,y (radianos/s somados à câmera)   --hide-ui

var opt := {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else ""
	var size := String(opt.get("size", "1280x720")).split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	await process_frame
	if opt.has("preset"):
		var settings := root.get_node("Settings")
		settings.set("_dirty", true)
		settings.call("set_value", "gfx/dynamic_resolution", false)
		settings.call("set_value", "gfx/preset", opt.preset)
	change_scene_to_file(opt.get("scene", "res://scenes/boot.tscn"))
	var game: Node = root.get_node("Game")
	if opt.has("free") or opt.has("level") or opt.has("sandbox"):
		for i in 3000:
			await process_frame
			var gp: Node = game.get("gameplay")
			if gp and gp.get("is_ready") and not game.get("_busy"):
				break
	var cam: Camera3D
	if opt.has("cam"):
		cam = Camera3D.new()
		cam.fov = float(opt.get("fov", "60"))
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.add_child(cam)
		cam.position = _v(opt.cam)
		cam.look_at(_v(opt.get("look", "0,1,0")))
		cam.make_current()
	if opt.has("hide-ui"):
		for c: Node in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
	var holds := []
	for h: String in String(opt.get("hold", "")).split(",", false):
		holds.append(h.split(":"))
	var t := 0.0
	var shot := 0
	var times := String(opt.get("at", "1")).split(",")
	var ld := String(opt.get("look-delta", "0,0")).split(",")
	while shot < times.size():
		await process_frame
		var dt := root.get_process_delta_time()
		t += dt
		root.get_node("Controls").call("add_look", Vector2(float(ld[0]), float(ld[1])) * dt)
		for h: PackedStringArray in holds:
			var on := t >= float(h[1]) and t < float(h[2])
			if on and not Input.is_action_pressed(h[0]):
				Input.action_press(h[0])
			elif not on and Input.is_action_pressed(h[0]) and t >= float(h[2]):
				Input.action_release(h[0])
		if cam:
			cam.make_current()
		if t >= float(times[shot]):
			await RenderingServer.frame_post_draw
			var path := "%s_%d.png" % [opt.get("out", "/tmp/shot"), shot]
			root.get_texture().get_image().save_png(path)
			print("shot ", path, " t=%.2f fps=%d" % [t, Engine.get_frames_per_second()])
			shot += 1
	quit()


func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
