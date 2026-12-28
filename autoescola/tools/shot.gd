extends SceneTree
## Fotografa o jogo para conferência. Chame por tools/shot.sh. Opções (--nome=valor):
##   scene           cena a abrir; ou `session` para dirigir, com kind, cat, vehicle, map,
##                   spot, lesson, route, climate, traffic, peds
##   view            first, third, hood, parking, rear, free
##   focus           peça da cabine em foco (espelho_l, cinto, banco...)
##   prepared        deixa banco, espelhos e cinto prontos
##   cam, look, fov  câmera solta em x,y,z olhando para x,y,z
##   at              segundos das fotos: 1,2.5      out  caminho sem extensão
##   hold            acao:de:ate,...   head  graus,graus (virar a cabeça)
##   size, preset, hide-ui

var _o := {}


func _opt(name: String, fallback := "") -> String:
	return _o.get(name, fallback)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var cut := a.find("=")
		_o[a.substr(2) if cut < 0 else a.substr(2, cut - 2)] = "1" if cut < 0 else a.substr(cut + 1)
	var wh := _opt("size", "1280x720").split_floats("x")
	root.size = Vector2i(int(wh[0]), int(wh[1]))
	await process_frame
	root.get_node("Save").root = "user://foto"
	if _o.has("preset"):
		root.get_node("Settings").set_value("gfx/preset", _o.preset)
	root.get_node("Settings").set_value("gfx/dynamic_resolution", false)
	if _o.has("session"):
		await _drive()
	else:
		change_scene_to_file(_opt("scene", "res://src/ui/boot.tscn"))
	await _shoot()
	quit()


func _drive() -> void:
	var cfg := {"kind": "livre", "cat": "B", "vehicle": "hatch_manual", "map": "cidade", "climate": "dia", "traffic": 0.0, "peds": 0.0, "seed": 7}
	for k: String in ["kind", "cat", "vehicle", "map", "climate", "spot", "lesson", "route"]:
		if _o.has(k):
			cfg[k] = _o[k]
	for k: String in ["traffic", "peds"]:
		cfg[k] = _opt(k, "0").to_float()
	var game := root.get_node("Game")
	await game.start_session(cfg)
	var s: Node = game.session
	s.camera.set_view(StringName(_opt("view", "first")))
	if _o.has("prepared"):
		s.cabin.auto()
	if _o.has("focus"):
		s.cabin.focus(_o.focus)
	if _o.has("head"):
		var h := _o.head.split_floats(",") as PackedFloat64Array
		root.get_node("Controls").add_look(Vector2(deg_to_rad(h[0]), deg_to_rad(h[1])))


func _shoot() -> void:
	var eye: Camera3D = null
	if _o.has("cam"):
		eye = Camera3D.new()
		eye.fov = _opt("fov", "60").to_float()
		root.add_child(eye)
		eye.look_at_from_position(_xyz("cam"), _xyz("look"))
	if _o.has("hide-ui"):
		for layer in root.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
	var clock := 0.0
	var n := 0
	for moment in _opt("at", "1").split_floats(","):
		while clock < moment:
			# Sem placa de vídeo, só desenha o fim da espera (precisa de --fixed-fps).
			RenderingServer.render_loop_enabled = moment - clock < 0.45
			await process_frame
			clock += root.get_process_delta_time()
			if eye:
				eye.make_current()
			_press(clock)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var file := "%s_%d.png" % [_opt("out", "/tmp/foto"), n]
		root.get_texture().get_image().save_png(file)
		print("foto ", file, " em ", snappedf(clock, 0.01), " s")
		n += 1


func _press(clock: float) -> void:
	for h in _opt("hold").split(",", false):
		var part := h.split(":")
		if clock > part[1].to_float() and clock < part[2].to_float():
			Input.action_press(part[0])
		else:
			Input.action_release(part[0])


func _xyz(name: String) -> Vector3:
	var p := _opt(name, "0,1,0").split_floats(",")
	return Vector3(p[0], p[1], p[2])
