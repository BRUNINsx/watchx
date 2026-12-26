extends SceneTree
## Folha de conferência do personagem. Lê um JSON com as células:
##   {"cols": 6, "cel": [largura, altura em m], "px": 200, "centro_y": 0.95, "persp": false,
##    "cells": [{"look": {}, "expr": "feliz", "clip": "Roll", "t": 0.4, "yaw": 30, "pitch": 0, "dy": 0}]}
## xvfb-run godot --path . --rendering-method gl_compatibility --script res://art_src/character/folha.gd -- entrada.json saida.png


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	await process_frame
	var cells: Array = cfg.cells
	var cols := int(cfg.get("cols", 6))
	var rows := ceili(cells.size() / float(cols))
	var cel := Vector2(cfg.cel[0], cfg.cel[1])
	var px := float(cfg.get("px", 200))
	root.size = Vector2i(int(cols * px), int(rows * px * cel.y / cel.x))
	root.msaa_3d = Viewport.MSAA_4X
	var stage := Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(cfg.get("fundo", "#8fa9bf"))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfe8ff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_color = Color("fff3df")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows * cel.y
	cam.position = Vector3((cols - 1) * cel.x * 0.5, -(rows - 1) * cel.y * 0.5 + float(cfg.get("centro_y", 0.95)), 30)
	stage.add_child(cam)
	var libs: Array[AnimationLibrary] = []
	for p: String in ["res://assets/animations/base.res", "res://assets/animations/emotes.res", "res://assets/animations/movimento.res"]:
		if ResourceLoader.exists(p):
			libs.append(load(p))
	for i in cells.size():
		var c: Dictionary = cells[i]
		var m: Node3D = (load("res://assets/characters/voluntario.tscn") as PackedScene).instantiate()
		m.set("look", c.get("look", {}))
		stage.add_child(m)
		m.position = Vector3((i % cols) * cel.x, -(i / cols) * cel.y + float(c.get("dy", 0)), 0)
		m.rotation_degrees = Vector3(float(c.get("pitch", 0)), 180.0 + float(c.get("yaw", 0)), 0)
		m.set("alive", false)
		m.call("set_expression", c.get("expr", "neutro"))
		var clip := String(c.get("clip", ""))
		if clip:
			var skel: Skeleton3D = m.call("skeleton")
			var ap := AnimationPlayer.new()
			skel.get_parent().add_child(ap)
			ap.root_node = ap.get_path_to(skel.get_parent())
			for l in libs.size():
				ap.add_animation_library("l%d" % l, libs[l])
				if libs[l].has_animation(clip):
					ap.play("l%d/%s" % [l, clip])
					ap.seek(libs[l].get_animation(clip).length * float(c.get("t", 0)), true)
			ap.pause()
		if cfg.get("chao", true):
			var bar := MeshInstance3D.new()
			bar.mesh = PlaneMesh.new()
			(bar.mesh as PlaneMesh).size = Vector2(cel.x * 0.92, 1.6)
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color("6d7f8f")
			bar.material_override = bm
			bar.position = m.position - Vector3(0, float(c.get("dy", 0)), 0)
			stage.add_child(bar)
	if cfg.has("inclina"):  # câmera um pouco de cima, por linha
		cam.rotation_degrees.x = -float(cfg.inclina)
		cam.position.y += 30 * tan(deg_to_rad(float(cfg.inclina)))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	print("ok ", a[1])
	quit()
