extends SceneTree
## Folha de contato de animações: uma linha por clipe, colunas no tempo.
## xvfb-run godot --path . --rendering-method gl_compatibility --script res://tools/anim_sheet.gd -- \
##   --clips=Walk_Loop,Roll --out=/tmp/x.png [--lib=res://assets/animations/base.res] [--model=res://...] [--yaw=35] [--cols=8]


func _initialize() -> void:
	var opt := {}
	for arg: String in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else ""
	var clips := String(opt.clips).split(",")
	var cols := int(opt.get("cols", "8"))
	var lib: AnimationLibrary = load(opt.get("lib", "res://assets/animations/base.res"))
	var model: PackedScene = load(opt.get("model", "res://assets/characters/manequim_dev.glb"))
	var cell := Vector2(2.0, 2.3)
	root.size = Vector2i(cols * 170, clips.size() * 196)
	await process_frame
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("2b303c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = clips.size() * cell.y
	cam.position = Vector3((cols - 1) * cell.x * 0.5, -(clips.size() - 1) * cell.y * 0.5 + 0.95, 20)
	stage.add_child(cam)
	for r in clips.size():
		var anim := lib.get_animation(clips[r])
		for c in cols:
			var m: Node3D = model.instantiate()
			stage.add_child(m)
			m.position = Vector3(c * cell.x, -r * cell.y, 0)
			m.rotation_degrees.y = float(opt.get("yaw", "50"))
			var skel: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
			var ap := AnimationPlayer.new()
			skel.get_parent().add_child(ap)
			ap.root_node = ap.get_path_to(skel.get_parent())
			ap.add_animation_library("", lib)
			ap.play(clips[r])
			ap.seek(anim.length * c / float(cols - 1), true)
			ap.pause()
			var bar := MeshInstance3D.new()
			bar.mesh = BoxMesh.new()
			(bar.mesh as BoxMesh).size = Vector3(1.8, 0.02, 0.02)
			bar.position = m.position
			stage.add_child(bar)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(opt.out)
	print("ok ", opt.out)
	quit()
