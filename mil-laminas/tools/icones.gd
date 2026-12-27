extends Node
## Fotografa cada arma para a interface: xvfb-run godot --path . --rendering-driver opengl3 res://tools/icones.tscn
func _ready() -> void:
	var v := SubViewport.new(); v.size = Vector2i(384, 384); v.transparent_bg = true; v.own_world_3d = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("b0a4c8"); e.ambient_light_energy = 0.6; var w := WorldEnvironment.new(); w.environment = e; v.add_child(w)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.7, 0.6, 0); s.light_energy = 0.72; v.add_child(s); var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; v.add_child(c); c.position = Vector3(0, 0, 10)
	var piv := Node3D.new(); v.add_child(piv); var m := MeshInstance3D.new(); m.material_override = Corpo.material(); piv.add_child(m)
	for a in Dados.ARMAS:
		for va in [false, true]:
			if a.i == 0: continue  # o punho é desenhado em arte/marca.py
			m.mesh = Armas.malha(a, va)
			var b := m.mesh.get_aabb(); m.position = -b.get_center(); var i := b.size.max_axis_index()
			piv.basis = Basis(Vector3.BACK, -0.72) * Basis(Vector3.UP, 0.35) * (Basis(Vector3.RIGHT, -PI / 2) if i == 2 else Basis.IDENTITY) * Basis(Vector3.BACK if i == 2 else Vector3.UP, 0.5 if a.fam != "leque" else 0.0); m.scale = Vector3.ONE
			if a.shape.begins_with("escudo"): piv.basis = Basis(Vector3.UP, 0.35) * Basis(Vector3.UP, PI if a.shape == "escudo" else 0.0)
			c.size = b.size.length() * 0.92
			for k in 3: await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image(); var u := im.get_used_rect()
			if u.size.x > 8:
				var l := maxi(u.size.x, u.size.y) + 14; var q := Image.create(l, l, false, Image.FORMAT_RGBA8); q.blit_rect(im, u, Vector2i((l - u.size.x) / 2, (l - u.size.y) / 2)); q.fix_alpha_edges(); q.resize(160, 160, Image.INTERPOLATE_LANCZOS); im = q
			im.save_webp("res://assets/armas/%s%s.webp" % [a.id, "_v" if va else ""], true, 0.86)
	# o herói da marca: pose de guarda com a katana, em fundo transparente
	piv.queue_free(); v.size = Vector2i(1024, 1024); c.projection = Camera3D.PROJECTION_PERSPECTIVE; c.fov = 27; c.position = Vector3(1.6, 4.9, 7.0); c.look_at(Vector3(0.0, 4.25, 0)); v.msaa_3d = Viewport.MSAA_8X
	var h := Corpo.new(); v.add_child(h); h.vestir({"pele": Boneco.PELE[0], "roupa": Boneco.ROUPA[0], "detalhe": Boneco.DETALHE[0], "calca": Boneco.CALCA[0], "chapeu": Boneco.CHAPEUS.find("Raposa"), "cabelo": Boneco.CABELO[0]}); h.armar(Dados.POR_ID["katana"], false)
	for k in 60: h.atualizar(1 / 60.0)
	h.fixa = "defesa"
	for k in 40: h.atualizar(1 / 60.0)
	for k in 3: await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png("res://arte/heroi.png")
	get_tree().quit()
