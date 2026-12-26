extends SceneTree
## Folha de conferência do personagem. Lê um JSON com as células:
##   {"cols": 6, "cel": [largura, altura em m], "px": 200, "centro_y": 0.95, "persp": false,
##    "recorta": 1 (close, uma célula por vez; "alvo": osso no centro),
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
	# A resolução dinâmica cairia no meio da folha, e a cada mudança o GL desenha um quadro preto.
	var quality := root.get_node_or_null("Quality")
	if quality:
		quality.set_process(false)
	root.scaling_3d_scale = 1.0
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
			(load("res://src/character/ik_math.gd") as GDScript).call("settle_shoulders", skel)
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
	if cfg.get("recorta", false):   # close: uma célula por vez, sem a vizinha aparecer
		await _one_by_one(cfg, stage, cam, cel, px, cols, rows, a[1])
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	print("ok ", a[1])
	quit()


func _one_by_one(cfg: Dictionary, stage: Node3D, cam: Camera3D, cel: Vector2, px: float, cols: int, rows: int, path: String) -> void:
	var size := Vector2i(int(px), int(px * cel.y / cel.x))
	root.size = size
	cam.size = cel.y
	var sheet := Image.create(size.x * cols, size.y * rows, false, Image.FORMAT_RGB8)
	var models: Array[Node] = stage.get_children().filter(func(n: Node) -> bool: return n.has_method("skeleton"))
	# Afasta em vez de esconder: malha com morfos escondida demora a voltar no GL Compatibility.
	for i in models.size():
		(models[i] as Node3D).position = Vector3(i * 20.0, 0, 0)
	for i in models.size():
		var m: Node3D = models[i]
		var c: Dictionary = cfg.cells[i]
		var skel: Skeleton3D = m.call("skeleton")
		var bone := String(c.get("alvo", cfg.get("alvo", "")))
		var at := m.global_position + Vector3(0, float(cfg.get("centro_y", 0.95)), 0)
		if bone:
			at = skel.global_transform * skel.get_bone_global_pose(skel.find_bone(bone)).origin
			at += Vector3(0, float(cfg.get("centro_y", 0)), 0)
		var tilt := deg_to_rad(float(c.get("cima", 0)))
		cam.position = at + Vector3(0, sin(tilt), cos(tilt)) * 6.0
		cam.rotation = Vector3(-tilt, 0, 0)
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, size), Vector2i(i % cols * size.x, i / cols * size.y))
	sheet.save_png(path)
	print("ok ", path)
	quit()
