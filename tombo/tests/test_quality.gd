extends TestBase
## Presets, detector de aparelho, resolução dinâmica e sombras por distância.


func t_detector() -> bool:
	var d: Variant = load("res://src/core/device_profile.gd")
	# [GPU, RAM em GB, núcleos, sem Vulkan, preset esperado]
	for c: Array in [["Adreno (TM) 740", 11.0, 8, false, "high"], ["Adreno (TM) 660", 7.4, 8, false, "high"], ["Adreno (TM) 619", 7.4, 8, false, "medium"],
			["Adreno (TM) 710", 7.4, 8, false, "medium"], ["Adreno (TM) 610", 5.5, 8, false, "low"], ["Adreno (TM) 506", 3.6, 8, false, "low"],
			["Mali-G57 MC2", 7.4, 8, false, "medium"], ["Mali-G52 MC2", 5.6, 8, false, "low"], ["Mali-G610 MC6", 7.4, 8, false, "high"],
			["Mali-T830", 2.8, 8, false, "low"], ["Immortalis-G720", 11.0, 8, false, "high"], ["Xclipse 940", 7.4, 10, false, "high"],
			["PowerVR Rogue GE8320", 3.7, 8, false, "low"], ["Adreno (TM) 730", 4.8, 8, false, "medium"], ["Mali-G78", 7.4, 8, true, "low"],
			["GPU Nova", 5.5, 8, false, "medium"], ["GPU Nova", 11.0, 8, false, "high"]]:
		var got: String = d.preset_for(c[0], c[1], c[2], c[3])
		check(got == c[4], "%s com %.1f GB -> %s (deu %s)" % [c[0], c[1], c[4], got])
	return true


func t_presets_change_things() -> bool:
	var q := root.get_node("Quality")
	var settings := root.get_node("Settings")
	settings.set("_dirty", true)
	var last := {}
	for preset: String in ["low", "medium", "high", "ultra"]:
		settings.call("set_value", "gfx/preset", preset)
		var now := {"altura": 1440.0 * float(q.call("render_scale", Vector2i(3200, 1440))), "sombra": q.values.shadow_dist,
			"sombra de objeto": q.call("shadow_range", 1.5), "detalhe": 1.0 / float(q.call("lod_threshold", 2400.0)), "corpos": q.call("body_limit")}
		if not last.is_empty():
			for key: String in now:
				check(now[key] > last[key], "%s: %s maior que no anterior (%.2f > %.2f)" % [preset, key, now[key], last[key]])
		last = now
	settings.call("set_value", "gfx/preset", "medium")
	near(720.0 * float(q.call("render_scale", Vector2i(1600, 720))), 720.0, 0.5, "tela de 720 linhas não é ampliada nem reduzida no médio")
	near(1080.0 * float(q.call("render_scale", Vector2i(2400, 1080))), 720.0, 1.0, "tela de 1080 linhas desenha 720 no médio")
	return true


## Alimenta com um aparelho de mentira: tempo de GPU proporcional aos pixels.
func _play(dyn: Variant, seconds: float, gpu_full: float, cpu: float, measures: bool) -> int:
	var changes := 0
	var t := 0.0
	while t < seconds:
		var gpu: float = gpu_full * dyn.factor * dyn.factor
		var frame := maxf(maxf(gpu, cpu), 16.67)
		if dyn.add(frame, gpu if measures else 0.0, 16.67):
			changes += 1
		t += frame / 1000.0
	return changes


func t_dynamic_resolution() -> bool:
	var script: Variant = load("res://src/core/dynamic_resolution.gd")
	for measures: bool in [true, false]:
		var tag := "medindo GPU" if measures else "sem medida de GPU"
		var dyn: Variant = script.new()
		_play(dyn, 20.0, 8.0, 5.0, measures)
		near(dyn.factor, 1.0, 0.001, "folga: resolução cheia (%s)" % tag)
		_play(dyn, 12.0, 28.0, 5.0, measures)
		check(dyn.factor < 0.82, "GPU pesada: desce até caber (%.2f, %s)" % [dyn.factor, tag])
		var changes := _play(dyn, 60.0, 28.0, 5.0, measures)
		check(changes <= 14, "não fica oscilando (%d trocas em 60 s, %s)" % [changes, tag])
		_play(dyn, 240.0, 6.0, 5.0, measures)
		near(dyn.factor, 1.0, 0.001, "aliviou: volta à cheia (%s)" % tag)
		dyn = script.new()
		_play(dyn, 15.0, 6.0, 30.0, measures)
		near(dyn.factor, 1.0, 0.001, "gargalo na CPU: não borra a imagem à toa (%s)" % tag)
	return true


func t_shadow_by_distance() -> bool:
	var factory: Variant = load("res://src/world/prop_factory.gd")
	var p: Variant = factory.create("caixote")
	p.freeze = true
	root.add_child(p)
	await physics_frame
	var mesh: GeometryInstance3D = p.visual.get_child(0)
	p.update_shadow(Vector3(3, 1, 0))
	check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "caixote perto projeta sombra")
	p.update_shadow(Vector3(60, 1, 0))
	check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "caixote a 60 m não projeta")
	p.update_shadow(Vector3(3, 1, 0))
	check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "voltou para perto: projeta de novo")
	p.queue_free()
	return true


func t_shadow_body() -> bool:
	var model: Variant = (load("res://assets/characters/voluntario.tscn") as PackedScene).instantiate()
	root.add_child(model)
	await process_frame
	var casting := 0
	var proxy: MeshInstance3D
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			proxy = mi
		elif mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casting += 1
	check(proxy != null and proxy.mesh.get_surface_count() == 1, "personagem tem um corpo de sombra")
	check(casting == 0, "peças vestidas não projetam sombra")
	if proxy:
		near(proxy.mesh.get_aabb().size[proxy.mesh.get_aabb().get_longest_axis_index()], 1.75, 0.35, "sombra tem o tamanho do corpo")
	model.queue_free()
	return true


## Voltar ou sair do app no meio do carregamento não pode deixar o jogo parado
## sem menu; perder o foco na partida pausa.
func t_life_cycle() -> bool:
	var game := root.get_node("Game")
	game.set("pause_on_focus_loss", true)
	game.call("start_free", "campo_aberto", "compacto")
	for i in 5:
		await process_frame
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not paused, "sair do app carregando não congela o carregamento")
	for i in 100000:
		await process_frame
		if not game.get("_busy"):
			break
	check(paused, "a pausa pedida vale quando a partida abre")
	check((game.get("gameplay").get("hud") as Node).find_children("*", "PauseMenu", true, false).any(func(m: Control) -> bool: return m.visible), "com o menu de pausa à vista")
	game.call("set_paused", false)
	await process_frame
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(paused, "perder o foco pausa a partida")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	check(paused, "voltar ao app espera o jogador tocar em continuar")
	game.call("set_paused", false)
	check(root.get_node("Fx/Bursts").get_child_count() >= 11, "efeitos já criados antes da primeira batida")
	check(int(root.get_node("Fx/Bursts").call("active_count")) == 0, "nenhum efeito do aquecimento sobra na partida")
	await game.call("goto_menu")
	check(not paused and not game.get("_busy"), "volta ao menu solto")
	return true


func t_heat_guard() -> bool:
	var h: Variant = (load("res://src/core/heat_guard.gd") as GDScript).new()
	check(h.frame_cap(60, false) == 60 and h.frame_cap(60, true) == 30 and h.frame_cap(0, true) == 30, "menu parado anda a 30 quadros")
	h.report(1, 8.0)
	check(h.level == 0, "calor leve não muda nada")
	h.report(2, 8.0)
	check(h.level == 1 and h.scale() < 1.0 and h.frame_cap(60, false) == 60, "moderado baixa só a nitidez")
	h.report(4, 8.0)
	check(h.level == 2 and h.frame_cap(120, false) == 30, "grave baixa também os quadros")
	for i in 4:
		h.report(0, 8.0)
	check(h.level == 2, "não devolve antes de esfriar de verdade")
	for i in 6:
		h.report(0, 8.0)
	check(h.level < 2, "devolve qualidade aos poucos (%d)" % h.level)
	h.free()
	return true
