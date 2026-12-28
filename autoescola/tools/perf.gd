extends SceneTree
## Mede o jogo dirigindo em pontos fixos do mapa. Chame por tools/perf.sh. Opções:
##   map, vehicle, preset, climate, traffic, peds, seed, view, at=x:z:grausParaOnde,...
##   split   separa os desenhos por grupo (cabine, trânsito, prédios, sombra...)
##   cpu     em vez de desenhos, tempo de cada script por quadro

const PONTOS := {
	"cidade": ["start", "exame_2", "exame_3", "exame_moto", "lane:semaforo", "lane:avenida"],
	"serra": ["start", "start_rodovia", "start_vale", "start_serra", "start_rural"],
	"pista": ["start", "start_pesado"],
}
const V := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
const S := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
const C := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS

var _o := {}
var s: Node
var _gasto := {}                     ## nome do script -> PackedFloat32Array (us por quadro)
var _voltar: Array = []


func _opt(n: String, padrao := "") -> String:
	return _o.get(n, padrao)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var cut := a.find("=")
		_o[a.substr(2) if cut < 0 else a.substr(2, cut - 2)] = "1" if cut < 0 else a.substr(cut + 1)
	root.size = Vector2i(480, 270)          # LOD e interface seguem a tela de 1280: as contagens não mudam
	await process_frame
	root.get_node("Save").root = "user://perf%d" % OS.get_process_id()
	root.get_node("Settings").set_value("gfx/preset", _opt("preset", "medium"))
	root.get_node("Settings").set_value("gfx/dynamic_resolution", false)
	RenderingServer.render_loop_enabled = false
	var mapa := _opt("map", "cidade")
	var antes := Time.get_ticks_msec()
	await root.get_node("Game").start_session({"kind": "livre", "cat": "B", "vehicle": _opt("vehicle", "hatch_manual"), "map": mapa,
		"climate": _opt("climate", "dia"), "traffic": _opt("traffic", "0.5").to_float(), "peds": _opt("peds", "0.5").to_float(),
		"seed": _opt("seed", "7").to_int(), "hud": _o.has("hud")})
	print("carga %d ms" % (Time.get_ticks_msec() - antes))
	s = root.get_node("Game").session
	s.camera.set_view(StringName(_opt("view", "first")))
	s.cabin.auto()
	# Sem placa de vídeo, pinta o mínimo de pontos: nenhuma contagem depende deles.
	RenderingServer.directional_shadow_atlas_set_size(256, true)
	root.scaling_3d_scale = 0.4
	for g: Node in s.cabin.glasses.values():
		g.set_pixels(160)
	var nomes: Array = _opt("at").split(",", false) if _o.has("at") else PONTOS[mapa]
	for nome: String in nomes:
		s.vehicle.place(_ponto(nome))
		s.vehicle.reset_physics_interpolation()
		await _assenta()
		if _o.has("cpu"):
			await _cpu(nome)
		else:
			await _desenhos(nome)
	if _o.has("cpu"):
		_tabela()
	quit()


func _ponto(nome: String) -> Transform3D:
	if nome.contains(":") and not nome.begins_with("lane:"):
		var p := nome.split_floats(":")
		return Transform3D(Basis(Vector3.UP, deg_to_rad(p[2])), Vector3(p[0], s.net.nearest(Vector3(p[0], 0, p[1])).lane.pts[0].y, p[1]))
	if not nome.begins_with("lane:"):
		return s.net.spots[nome]
	var melhor: RoadLane = null
	for l: RoadLane in s.net.lanes:
		if l.junction >= 0 or l.length < 40.0:
			continue
		var luz: bool = s.net.stops_of(l.id).any(func(p: Dictionary) -> bool: return p.control == &"light")
		if nome == "lane:semaforo" and not luz:
			continue
		if melhor == null or l.limit > melhor.limit or l.limit == melhor.limit and l.length > melhor.length:
			melhor = l
	var a := melhor.length * (0.7 if nome == "lane:semaforo" else 0.35)
	var d := melhor.dir(a)
	return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), melhor.point(a))


## Trânsito e pedestres em volta, regiões carregadas.
func _assenta() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 420:
		await process_frame
	var r: Node = s.world.get_node_or_null("Regioes")
	while r and not r._pedidos.is_empty():
		await process_frame


# --- Desenhos -----------------------------------------------------------------------

func _desenhos(nome: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
		if _o.has("fala"):
			print("quadro ", i, " ", Time.get_ticks_msec())
	var n := 4
	var soma := PackedFloat32Array()
	soma.resize(9)
	var pico := 0
	for i in n:
		for g: Node in s.cabin.glasses.values():
			g.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		await RenderingServer.frame_post_draw
		if _o.has("fala"):
			print("quadro ", i, " ", Time.get_ticks_msec())
		var v := root.get_viewport_rid()
		var total := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var m := RenderingServer.viewport_get_render_info(v, V, 2)
		var sb := RenderingServer.viewport_get_render_info(v, S, 2)
		var cv := RenderingServer.viewport_get_render_info(v, C, 2)
		var ev := 0
		var es := 0
		var et := 0
		for g: Node in s.cabin.glasses.values():
			if g.view.render_target_update_mode == SubViewport.UPDATE_ONCE:
				ev += RenderingServer.viewport_get_render_info(g.view.get_viewport_rid(), V, 2)
				es += RenderingServer.viewport_get_render_info(g.view.get_viewport_rid(), S, 2)
				et += RenderingServer.viewport_get_render_info(g.view.get_viewport_rid(), V, 1) + RenderingServer.viewport_get_render_info(g.view.get_viewport_rid(), S, 1)
		var linha := [total, m, sb, cv, ev, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), es, et]
		for k in linha.size():
			soma[k] += float(linha[k]) / n
		pico = maxi(pico, total)
	print("%-14s total %4d (pico %4d) | vista %4d sombra %3d tela %3d espelhos v %3d s %3d (%6d tri) | prim %7d obj %4d | vram %.0f MB (tex %.0f buf %.0f)" % [nome, soma[0], pico, soma[1], soma[2], soma[3], soma[4], soma[7], soma[8], soma[5], soma[6],
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	if _o.has("split"):
		await _separa()
	RenderingServer.render_loop_enabled = false


func _conta() -> PackedInt32Array:
	for i in 2:
		await RenderingServer.frame_post_draw
	var v := root.get_viewport_rid()
	return PackedInt32Array([RenderingServer.viewport_get_render_info(v, V, 2), RenderingServer.viewport_get_render_info(v, V, 1),
		RenderingServer.viewport_get_render_info(v, S, 2), RenderingServer.viewport_get_render_info(v, S, 1)])


## Esconde um grupo por vez com o jogo parado: a diferença é o que ele custa.
func _separa() -> void:
	paused = true
	var base: PackedInt32Array = await _conta()
	print("   parado: vista %d / %d tri, sombra %d / %d tri" % [base[0], base[1], base[2], base[3]])
	var grupos := {"veiculo": [s.vehicle], "transito": [s.traffic], "pedestres": [s.people], "ceu": [s.sky], "vegetacao": [s.world.get_node_or_null("Vegetacao")],
		"regioes": [s.world.get_node_or_null("Regioes")], "chao": s.world.get_children().filter(func(n: Node) -> bool: return n is Node3D and String(n.name) not in ["Regioes", "Vegetacao", "Semaforos", "Postes"])}
	var tipos := {}
	for m: Node in s.world.find_children("*", "MeshInstance3D", true, false):
		(tipos.get_or_add("  " + String(m.name).get_slice("_", 0), []) as Array).append(m)
	grupos.merge(tipos)
	for g: String in grupos:
		var nos: Array = grupos[g].filter(func(n: Node) -> bool: return n != null and n.visible)
		for n: Node3D in nos:
			n.visible = false
		var c: PackedInt32Array = await _conta()
		for n: Node3D in nos:
			n.visible = true
		if base[0] != c[0] or base[2] != c[2]:
			print("   %-12s vista %4d / %7d tri   sombra %4d / %7d tri" % [g, base[0] - c[0], base[1] - c[1], base[2] - c[2], base[3] - c[3]])
	paused = false


# --- Processador --------------------------------------------------------------------

## Chama os scripts à mão, na ordem da árvore, com relógio em volta.
func _cpu(_nome: String) -> void:
	physics_frame.connect(_fisica)
	process_frame.connect(_quadro)
	for i in 240:
		await process_frame
	physics_frame.disconnect(_fisica)
	process_frame.disconnect(_quadro)
	await process_frame


func _fisica() -> void:
	_roda(true)


func _quadro() -> void:
	_roda(false)


func _roda(fis: bool) -> void:
	var nos: Array[Node] = []
	_junta(root, fis, nos)
	nos.sort_custom(func(a: Node, b: Node) -> bool:
		return a.process_physics_priority < b.process_physics_priority if fis else a.process_priority < b.process_priority)
	var quadro := {}
	for n in nos:
		if not is_instance_valid(n):
			continue
		var t := Time.get_ticks_usec()
		if fis:
			n._physics_process(1.0 / 60.0)
		else:
			n._process(1.0 / 60.0)
		t = Time.get_ticks_usec() - t
		var k := ("F " if fis else "P ") + String((n.get_script() as Script).get_global_name() if (n.get_script() as Script).get_global_name() else (n.get_script() as Script).resource_path.get_file())
		quadro[k] = quadro.get(k, 0.0) + t
		if not is_instance_valid(n):
			continue
		if fis:
			if n.is_physics_processing():
				n.set_physics_process(false)
				_voltar.append(n)
		elif n.is_processing():
			n.set_process(false)
			_voltar.append(n)
	(func() -> void:
		for n: Variant in _voltar:
			if is_instance_valid(n):
				if fis:
					n.set_physics_process(true)
				else:
					n.set_process(true)
		_voltar.clear()).call_deferred()
	for k: String in quadro:
		(_gasto.get_or_add(k, []) as Array).append(quadro[k])


func _junta(n: Node, fis: bool, fora: Array[Node]) -> void:
	if n.get_script() and n.can_process() and (n.is_physics_processing() and n.has_method("_physics_process") if fis else n.is_processing() and n.has_method("_process")):
		fora.append(n)
	for f in n.get_children():
		_junta(f, fis, fora)


func _tabela() -> void:
	var linhas := []
	for k: String in _gasto:
		var t: Array = _gasto[k]
		t.sort()
		linhas.append([t[t.size() / 5], t[t.size() / 2], t[int(t.size() * 0.95)], t[int(t.size() * 0.995)], k])
	linhas.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var soma := 0.0
	for l: Array in linhas:
		soma += l[0]
		print("%-26s p20 %6d us   mediana %6d   p95 %6d   p99,5 %6d" % [l[4], l[0], l[1], l[2], l[3]])
	print("soma dos p20 %d us" % soma)
