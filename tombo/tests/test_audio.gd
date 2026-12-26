extends TestBase
## Som e efeitos: arquivos, laços, limites, barramentos, batidas, vazamento.

func _sfx() -> Node:
	return root.get_node("Sfx")


func _fx() -> Node:
	return root.get_node("Fx")


func _hit(kind: int, material: StringName, speed: float, source: Node3D = null, tag := &"", pos := Vector3.ZERO) -> void:
	var info: RefCounted = (load("res://src/core/impact.gd") as GDScript).make(kind, pos, speed, speed * 100.0, source)
	info.set("material", material)
	info.set("tag", tag)
	root.get_node("Events").emit_signal("impact", info)


## Nomes dos arquivos tocando agora nas vozes 3D.
func _playing() -> String:
	var out := []
	for p: Node in (_sfx().get("pool") as Node).get_children():
		if (p as AudioStreamPlayer3D).playing:
			out.append((p as AudioStreamPlayer3D).stream.resource_path.get_file())
	return " ".join(out)


func _quiet() -> void:
	_sfx().get("pool").call("stop_all")
	OS.delay_msec(130)
	await physics_frame


func t_arquivos_e_lacos() -> bool:
	var sounds: Array = root.get_node("Catalog").call("all", "sounds")
	var lib: Object = _sfx().get("library")
	var bad := []
	var loops := []
	for def: Dictionary in sounds:
		for i in (def.files as Array).size():
			var s: AudioStream = lib.call("stream_at", def, i)
			if s == null or s.get_length() <= 0.02:
				bad.append(def.files[i])
				continue
			var looping: bool = s.get("loop") if s is AudioStreamOggVorbis else (s as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
			if looping != bool(def.get("loop", false)):
				loops.append(def.files[i])
			if s is AudioStreamWAV and looping and (s as AudioStreamWAV).loop_end < int(s.get_length() * (s as AudioStreamWAV).mix_rate) - 2:
				loops.append(def.files[i])
	check(sounds.size() >= 70, "%d sons no catálogo" % sounds.size())
	check(bad.is_empty(), "todo arquivo carrega %s" % [bad])
	check(loops.is_empty(), "laços configurados %s" % [loops])
	return true


func t_ids_usados_no_codigo() -> bool:
	var re := RegEx.create_from_string("Sfx\\.(?:play|play_3d|ui|music|loop_3d)\\(\"([a-z_0-9]+)\"")
	var missing := []
	var found := 0
	var dirs := ["res://src"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub: String in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + sub)
		for f: String in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(d + "/" + f)):
					found += 1
					if not _sfx().get("library").call("has", m.get_string(1)) and m.get_string(1) != "passo_":
						missing.append(m.get_string(1))
	check(found > 20 and missing.is_empty(), "%d chamadas no código, sem id órfão %s" % [found, missing])
	return true


func t_barramentos_e_preferencias() -> bool:
	for bus: String in ["Master", "Music", "SFX", "UI"]:
		check(AudioServer.get_bus_index(bus) >= 0, "barramento " + bus)
	var settings := root.get_node("Settings")
	var i := AudioServer.get_bus_index("SFX")
	settings.call("set_value", "audio/sfx", 0.5)
	near(AudioServer.get_bus_volume_linear(i), 0.25, 0.01, "metade do controle = 1/4 do volume")
	settings.call("set_value", "audio/sfx", 0.0)
	check(AudioServer.is_bus_mute(i), "zero emudece")
	settings.call("set_value", "audio/sfx", 1.0)
	check(not AudioServer.is_bus_mute(i), "volta a tocar")
	return true


func t_pool_limite_e_prioridade() -> bool:
	await _quiet()
	var pool: Object = _sfx().get("pool")
	var lib: Object = _sfx().get("library")
	var nodes: int = (pool as Node).get_child_count()
	var step: AudioStream = lib.call("stream_at", lib.call("get_def", "vento"), 0)
	for i in 80:
		pool.call("play", step, Vector3.ZERO, 0.0, 1.0, &"SFX", 50.0, 1)
	check(pool.call("active_count") <= pool.call("size"), "80 pedidos cabem em %d vozes" % pool.call("size"))
	check((pool as Node).get_child_count() == nodes, "nenhum nó novo")
	check(pool.call("play", step, Vector3.ZERO, 0.0, 1.0, &"SFX", 50.0, 0) == null, "menos importante não rouba voz")
	check(pool.call("play", step, Vector3.ZERO, 0.0, 1.0, &"SFX", 50.0, 3) != null, "mais importante rouba")
	return true


func t_distancia_e_repeticao() -> bool:
	await _quiet()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	_sfx().call("play_3d", "pulo", Vector3(400, 0, 0), 1.0)
	check(_playing() == "", "longe demais não gasta voz")
	_sfx().call("play_3d", "pulo", Vector3(3, 0, 0), 1.0)
	_sfx().call("play_3d", "pulo", Vector3(3, 0, 0), 1.0)
	check(_playing().count("pulo") == 1, "dois iguais no mesmo instante viram um")
	cam.free()
	return true


func t_batida_escolhe_som() -> bool:
	# kinds: 0 veículo, 1 corpo, 2 objeto, 3 quebra, 4 vidro, 5 peça, 6 pouso
	for c: Array in [[0, &"metal", 3.0, "lataria_leve"], [0, &"metal", 9.0, "lataria_media"], [0, &"metal", 20.0, "lataria_forte"],
			[1, &"flesh", 4.0, "corpo_leve"], [1, &"flesh", 14.0, "corpo_forte"], [2, &"wood", 6.0, "madeira_batida"], [3, &"wood", 8.0, "madeira_quebra"],
			[3, &"concrete", 8.0, "concreto_quebra"], [4, &"glass", 8.0, "vidro_estilhaca"], [5, &"metal", 8.0, "peca_solta"], [6, &"grass", 3.0, "passo_grass"]]:
		await _quiet()
		_hit(c[0], c[1], c[2])
		await physics_frame
		await physics_frame
		check(_playing().contains(c[3]), "%s a %d m/s -> %s (%s)" % [c[1], c[2], c[3], _playing()])
	return true


func t_mesma_fonte_e_enxurrada() -> bool:
	await _quiet()
	var body := Node3D.new()
	root.add_child(body)
	for i in 30:
		_hit(2, &"wood", 6.0, body)
	await physics_frame
	await physics_frame
	check(_playing().split(" ", false).size() == 1, "30 toques do mesmo corpo = 1 som")
	body.free()
	await _quiet()
	for i in 60:
		_hit(3, [&"wood", &"metal", &"glass", &"concrete"][i % 4], 10.0)
	await physics_frame
	await physics_frame
	check(_playing().split(" ", false).size() <= 5, "60 quebras no passo tocam no máximo 5")
	return true


func t_musica() -> bool:
	# Sem partida aberta o tema do menu entra sozinho, uma vez.
	for i in 90:
		await process_frame
	check(_sfx().call("current_music") == "menu", "menu tem tema")
	_sfx().call("music", "danca")
	check(_sfx().call("current_music") == "danca", "música trocou")
	_sfx().call("music", "")
	check(_sfx().call("current_music") == "", "silencia")
	return true


func t_motor_por_giro() -> bool:
	var car: Node3D = (load("res://tests/fakes/fake_engine.gd") as GDScript).new()
	root.add_child(car)
	_sfx().call("attach_vehicle", car)
	_sfx().call("attach_vehicle", car)
	check(car.get_child_count() == 1, "um só gancho por veículo")
	var audio: Node = car.get_child(0)
	await sim(0.6)
	check(audio.get_child_count() == 0, "carro parado sem motorista não cria voz")
	var heard := {}
	for r: float in [0.13, 0.5, 0.97]:
		car.set("rpm", r)
		car.set("throttle", 1.0)
		for i in 40:
			audio.call("_process", 0.05)
		var best := ""
		var db := -100.0
		for p: AudioStreamPlayer3D in audio.get_children():
			if p.playing and p.volume_db > db and p.stream.resource_path.contains("motor_"):
				db = p.volume_db
				best = p.stream.resource_path.get_file()
		heard[best] = true
		check(best != "", "giro %.2f -> %s" % [r, best])
	check(heard.size() == 3, "cada faixa de giro tem amostra própria")
	car.set("throttle", 0.0)
	for i in 80:
		audio.call("_process", 0.05)
	check(not audio.call("is_awake"), "sem motorista o motor apaga")
	car.free()
	return true


func t_fx_sem_vazar_nos() -> bool:
	var fx := _fx()
	var bursts := fx.get_node("Bursts")
	var kinds: Array = (load("res://src/fx/fx_library.gd") as GDScript).get_script_constant_map().KINDS.keys()
	for k: StringName in [&"dust", &"smoke", &"sparks", &"glass", &"wood", &"concrete", &"dirt", &"metal", &"confetti", &"stars"]:
		check(kinds.has(k), "efeito " + k)
	for n in 12:
		for k: StringName in kinds:
			fx.call("burst", k, Vector3(n, 1, 0), Vector3.UP, 0.8)
	var full := bursts.get_child_count()
	for n in 40:
		for k: StringName in kinds:
			fx.call("burst", k, Vector3(n, 1, 0), Vector3.RIGHT, 0.5)
	check(bursts.get_child_count() == full and full <= kinds.size() * 5, "pool parou em %d emissores" % full)
	var holder := Node3D.new()
	root.add_child(holder)
	var smoke: Node = fx.call("attach", &"smoke", holder, Vector3.UP)
	check(smoke is GPUParticles3D and (smoke as GPUParticles3D).emitting, "attach devolve emissor ligado")
	holder.free()
	check(not is_instance_valid(smoke), "emissor morre com o dono")
	fx.call("clear")
	check(bursts.call("active_count") == 0, "limpar apaga tudo")
	return true


func t_explosao_em_camadas() -> bool:
	var fx := _fx()
	fx.call("clear")
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await sim(0.1)
	var blasts := fx.get_node("Blasts")
	var pool := fx.get_node("Bursts")
	fx.call("burst", &"car_explosion", Vector3(0, 0.7, 0), Vector3.UP, 1.0)
	var layers: int = pool.call("active_count")
	check(layers >= 5, "%d camadas de partícula juntas" % layers)
	fx.call("burst", &"explosion", Vector3(1, 0.7, 0), Vector3.UP, 1.0)
	check(pool.call("active_count") == layers, "barril dentro da mesma explosão não soma")
	check(blasts.call("mark_count") == 1, "deixa marca no chão")
	await sim(0.5)
	check(pool.call("active_count") > layers, "coluna de fumaça vem depois")
	var nodes := blasts.get_child_count()
	for i in 40:
		fx.call("burst", &"car_explosion", Vector3(i * 9.0, 0.7, 0), Vector3.UP, 1.0)
	check(blasts.get_child_count() == nodes and blasts.call("mark_count") <= 14, "40 explosões: nenhum nó novo, marcas com teto")
	fx.call("clear")
	check(blasts.call("mark_count") == 0, "reinício apaga as marcas")
	var car := Node3D.new()
	root.add_child(car)
	var fire: GPUParticles3D = fx.call("attach", &"car_fire", car, Vector3.UP)
	fire.emitting = false
	await sim(0.1)
	check(fire.get_children().all(func(c: Node) -> bool: return not (c is GPUParticles3D) or not (c as GPUParticles3D).emitting), "apagar o fogo apaga a fumaça junto")
	car.free()
	floor_body.free()
	Engine.time_scale = 1.0
	return true


func t_detalhes_do_chao() -> bool:
	var table: Dictionary = (load("res://src/fx/surface_fx.gd") as GDScript).get_script_constant_map().TABLE
	var kinds: Dictionary = (load("res://src/fx/fx_library.gd") as GDScript).get_script_constant_map().KINDS
	for s: String in table:
		check(not (root.get_node("Sfx").get("library").call("get_def", "passo_" + s) as Dictionary).is_empty(), "chão %s tem passo" % s)
		check(table[s].bits == 0.0 or table[s].has("bit"), "chão %s: torrão tem cor" % s)
	for k: String in ["step", "step_bits", "splash", "mist", "breath"]:
		check(kinds.has(StringName(k)), "receita " + k)
	(load("res://tests/fakes/match_stub.gd") as GDScript).call("arena", true)
	await root.get_node("Game").call("start_free", "vila_tombo", "compacto")
	var gp: Node = root.get_node("Game").get("gameplay")
	var fx := _fx()
	fx.call("clear")
	var skids := fx.get_node("Skids")
	var pool := fx.get_node("Bursts")
	var who: Node3D = gp.get("player")
	await sim(0.3)
	var head: int = skids.get("_head")
	var sfx := root.get_node("Sfx")
	sfx.call("play_3d", "passo_asphalt", who.global_position, 1.0)
	check(skids.get("_head") == head, "asfalto seco não guarda pegada")
	sfx.call("play_3d", "passo_sand", who.global_position, 1.0)
	sfx.call("play_3d", "passo_snow", who.global_position, 1.0)
	check(int(skids.get("_head")) == head + 2, "areia e neve guardam pegada")
	check(int(pool.call("active_count")) >= 2, "correr levanta poeira")
	sfx.call("play_3d", "passo_water", who.global_position, 1.0)
	sfx.call("play_3d", "passo_asphalt", who.global_position, 1.0)
	check(int(skids.get("_head")) == head + 3, "saiu da água, deixa pegada molhada")
	sfx.call("play_3d", "passo_sand", who.global_position + Vector3(9, 0, 0), 1.0)
	check(int(skids.get("_head")) == head + 3, "passo de outro personagem não gasta nada")
	var nodes := pool.get_child_count()
	for i in 200:
		sfx.call("play_3d", "passo_sand", who.global_position, 1.0)
	check(pool.get_child_count() <= nodes + 8, "200 passos: emissores com teto")
	fx.call("clear")
	return true


func t_zumbido_abafa_e_volta() -> bool:
	var sfx := root.get_node("Sfx")
	var bus := AudioServer.get_bus_index("SFX")
	var slot := AudioServer.get_bus_effect_count(bus) - 1
	check(not AudioServer.is_bus_effect_enabled(bus, slot), "filtro desligado em repouso")
	sfx.call("deafen", 1.0)
	check(AudioServer.is_bus_effect_enabled(bus, slot), "estouro perto abafa")
	await sim(3.4)
	check(not AudioServer.is_bus_effect_enabled(bus, slot), "ouvido volta ao normal")
	return true


func t_mapa_tem_som_proprio() -> bool:
	var consts: Dictionary = (load("res://src/audio/sfx.gd") as GDScript).get_script_constant_map()
	var lib: Object = root.get_node("Sfx").get("library")
	for map: String in consts.AMBIENCE:
		check(not (lib.call("get_def", consts.AMBIENCE[map]) as Dictionary).is_empty(), "ambiente de " + map)
		check(not (lib.call("get_def", consts.MAP_MUSIC[map]) as Dictionary).is_empty(), "música de " + map)
	return true


func t_marca_de_pneu() -> bool:
	var fx := _fx()
	var skids := fx.get_node("Skids")
	fx.call("clear")
	for i in 3000:
		fx.call("skid", 77, Vector3(i * 0.1, 0, 0), Vector3.UP, 0.2, 0.9)
	check(skids.get_child_count() <= 5, "3000 pontos: %d nós" % skids.get_child_count())
	var c := [Vector3(1, 0, 0), Vector3(2, 0, 0.3), Vector3(1.2, 0, 1), Vector3(2.3, 0.1, 1.4)]
	var xf: Transform3D = skids.call("strip", c[0], c[1], c[2], c[3])
	var corners := [xf * Vector3.ZERO, xf * Vector3.RIGHT, xf * Vector3.UP, xf * Vector3.BACK]
	var off := 0.0
	for i in 4:
		off = maxf(off, (corners[i] as Vector3).distance_to(c[i]))
	check(off < 0.0001, "trecho encosta nos quatro cantos pedidos")
	fx.call("skid", 77, Vector3.ZERO, Vector3.UP, 0.2, 0.0)
	check(skids.call("active_wheels") == 0, "força zero encerra")
	fx.call("skid", 78, Vector3.ZERO, Vector3.UP, 0.2, 0.9)
	await sim(0.8)
	check(skids.call("active_wheels") == 0, "roda que sumiu solta a fumaça")
	fx.call("clear")
	return true


func t_tremor_por_distancia() -> bool:
	var impacts: Object = _fx().get("_impacts")
	var make := func(v: float) -> RefCounted: return (load("res://src/core/impact.gd") as GDScript).make(0, Vector3.ZERO, v, 1.0)
	var near_hit: float = impacts.call("shake_for", make.call(18.0), 2.0)
	check(near_hit > impacts.call("shake_for", make.call(18.0), 20.0), "perto treme mais")
	check(near_hit > impacts.call("shake_for", make.call(6.0), 2.0), "forte treme mais")
	check(impacts.call("shake_for", make.call(18.0), 60.0) == 0.0, "longe não treme")
	return true


func t_camera_lenta_devolve_o_tempo() -> bool:
	var slow: Node = _fx().get("slow_motion")
	Engine.time_scale = 1.0
	check(slow.call("trigger") and Engine.time_scale < 0.5, "desacelera")
	check(not slow.call("trigger"), "não empilha")
	for i in 60:
		OS.delay_msec(20)
		await process_frame
	near(Engine.time_scale, 1.0, 0.001, "tempo volta sozinho")
	check(not slow.call("trigger"), "descanso entre duas")
	slow.set("_last", -1000.0)
	slow.call("trigger")
	Engine.time_scale = 0.5
	for i in 50:
		OS.delay_msec(20)
		await process_frame
	near(Engine.time_scale, 0.5, 0.001, "não atropela quem mudou o tempo depois")
	Engine.time_scale = 1.0
	return true
