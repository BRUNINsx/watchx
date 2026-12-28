extends TestBase
## O que segura o custo do quadro no celular: poucos desenhos, consulta barata às zonas
## e nenhuma malha feita no meio da direção.


func _net(id: String) -> RoadNet:
	return load("res://src/world/road_net.gd").load_map(id)


func t_ruas_do_mapa_num_desenho() -> bool:
	var net := _net("cidade")
	var m: ArrayMesh = load("res://src/ui/hud/minimap.gd").ribbons(net.lanes)
	check(m.get_surface_count() == 1, "as ruas do mapa pequeno são uma malha só")
	var box := m.get_aabb().grow(2.0)
	var out := 0
	for l in net.lanes:
		for p in l.pts:
			out += int(not box.has_point(Vector3(p.x, p.z, 0)))
	check(out == 0, "toda faixa cabe no desenho")
	check((m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector2Array).size() < 24000, "pontos retos somem da malha")
	return true


func t_zona_pela_grade_igual_a_lista() -> bool:
	for id: String in ["cidade", "serra"]:
		var net := _net(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var wrong := 0
		for i in 1500:
			var z: Dictionary = net.zones[rng.randi() % net.zones.size()]
			var r: Rect2 = (z.rect as Rect2).grow(3.0)
			var p := Vector3(rng.randf_range(r.position.x, r.end.x), 0, rng.randf_range(r.position.y, r.end.y))
			var lane := net.lanes[i % net.lanes.size()]
			var limit := lane.limit
			var first := {}
			for o in net.zones:
				if not (o.rect as Rect2).has_point(Vector2(p.x, p.z)):
					continue
				if o.limit > 0.0:
					limit = minf(limit, o.limit)
				if first.is_empty() and o.kind == z.kind:
					first = o
			wrong += int(net.limit_at(lane, p) != limit or net.zone_at(p, z.kind) != first)
		check(wrong == 0, "%s: a grade responde como a lista inteira" % id)
	return true


func t_arvores_nenhuma_some() -> bool:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/cidade_cena.json"))
	var green: Node3D = load("res://src/world/vegetation.gd").new()
	root.add_child(green)
	green.setup(data.arvores, null)
	var close := 0
	var loose := 0
	for n: Node in green.get_children():
		if n is MultiMeshInstance3D:
			close += (n as MultiMeshInstance3D).multimesh.instance_count
			var mid: Node = n.get_node(n.visibility_parent)
			loose += int(mid.get_node(mid.visibility_parent) is not MeshInstance3D)
	check(close == data.arvores.size(), "todas as árvores estão no nível de perto")
	check(loose == 0, "cada bloco tem o nível do meio e o de longe")
	green.free()
	return true


func t_malha_da_pessoa_fora_do_quadro() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var human: GDScript = load("res://src/people/human.gd")
	human.patient = true
	var h: Node3D = human.create(human.random_look(rng, "crianca"), false)
	root.add_child(h)
	check(h.body.mesh == null, "dirigindo, criar a pessoa não espera a malha")
	var t := Time.get_ticks_msec()
	while h.body.mesh == null and Time.get_ticks_msec() - t < 8000:
		await process_frame
	check(h.body.mesh != null and h.body.mesh.get_surface_count() == 1, "a malha chega logo depois")
	human.patient = false
	var other: Node3D = human.create(h.look, false)
	check(other.body.mesh == h.body.mesh, "a mesma combinação usa a mesma malha")
	other.free()
	h.free()
	return true


func t_espelho_ve_o_necessario() -> bool:
	var v: Node3D = load("res://src/vehicles/visual/vehicle_visual.gd").create("hatch_manual", 0)
	root.add_child(v)
	v.split_for_mirrors()
	var lite: Node3D = v._lite
	check(lite.get_parent() == v.rig, "o carro leve inclina junto com o inteiro")
	for side: String in ["l", "c"]:
		var g: Node3D = load("res://src/cabin/mirror_glass.gd").new()
		root.add_child(g)
		g.setup(side, Vector2(0.2, 0.1), 0.02, root)
		g.set_sight(false)
		var own: bool = g.cam.cull_mask & Layers.VIEW_OWN != 0
		var light: bool = g.cam.cull_mask & Layers.VIEW_OWN_LITE != 0
		check(own == (side == "c") and light == (side == "l"), "espelho %s: %s" % [side, "carro inteiro" if side == "c" else "carro leve"])
		check(g.cam.cull_mask & Layers.VIEW_WORLD == 0 and g.cam.cull_mask & Layers.VIEW_MIRROR != 0, "espelho %s: vê a rua sem o mapa de sombra dela" % side)
		g.set_sight(true)
		check(g.cam.cull_mask == Layers.VIEW_COMMON, "espelho %s em ajuste: tudo" % side)
		g.free()
	var ordinary := Camera3D.new()
	var body: MeshInstance3D = lite.find_children("*", "MeshInstance3D", true, false)[0]
	check(ordinary.cull_mask & body.layers == 0, "a câmera comum não vê o carro leve")
	ordinary.free()
	v.set_look({"color": "#ff0000"})
	check(body.get_instance_shader_parameter(&"paint") == Color("#ff0000"), "a cor da garagem vai para os dois")
	v.free()
	return true
