extends TestBase
## Céu: responde a cada predefinição, muda aos poucos e some com o que não cabe.

var climate: Node
var stage: Node
var sky: Node3D


func _sky() -> void:
	climate = root.get_node("Climate")
	climate.apply("dia")
	stage = load("res://src/school/session.gd").new()
	root.add_child(stage)
	sky = load("res://src/env/sky_env.gd").new()
	stage.add_child(sky)
	sky.setup(stage)


func t_cada_predefinicao_tem_seu_ceu() -> bool:
	_sky()
	var seen := {}
	for id: String in climate.PRESETS:
		climate.apply(id)
		sky.jump()
		seen[id] = {"horizon": sky.env.fog_light_color, "fog": sky.env.fog_density, "light": sky.sun.light_energy, "rain": sky.rain_field.visible}
		check(sky.sun.global_basis.z.y > 0.05, "%s: a luz vem de cima" % id)
		check(sky.env.ambient_light_energy * sky.env.ambient_light_color.get_luminance() > 0.06, "%s: a sombra não fica preta" % id)
		check(sky.rain_field.visible == climate.is_raining(), "%s: chuva só quando chove" % id)
	for a: String in seen:
		for b: String in seen:
			check(a == b or seen[a].horizon != seen[b].horizon, "%s e %s têm cores diferentes" % [a, b])
	check(seen.neblina.fog > seen.chuva.fog and seen.chuva.fog > seen.dia.fog * 5.0, "névoa cresce de dia a chuva a neblina")
	check(seen.noite.light < seen.dia.light * 0.4, "noite mais escura")
	return true


func t_nevoa_segue_a_visibilidade() -> bool:
	for fog: float in [0.4, 0.7, 1.0]:
		near(SkyKeys.visual_range(0.0, fog), lerpf(400.0, 45.0, fog), 1.0, "alcance com névoa %.1f" % fog)
	check(SkyKeys.visual_range(0.0, 0.0) > 2000.0, "ar limpo mostra o horizonte")
	return true


func t_transicao_suave() -> bool:
	climate.apply("dia")
	sky.jump()
	var from: float = sky.env.fog_density
	climate.apply("neblina")
	check(sky.in_transition() and sky.env.fog_density == from, "a mudança não é de estalo")
	await create_timer(1.5).timeout
	var mid: float = sky.env.fog_density
	await create_timer(2.0).timeout
	check(mid > from and sky.env.fog_density > mid and not sky.in_transition(), "névoa fecha aos poucos")
	return true


func t_dia_inteiro_sem_salto() -> bool:
	var last := SkyKeys.sample(0.0, 0.0, 0.0)
	for i in range(1, 24 * 20 + 1):
		var now := SkyKeys.sample(i / 20.0, 0.0, 0.0)
		for n: String in ["zenith", "horizon", "ambient"]:
			var d: Color = now[n] - last[n]
			if absf(d.r) + absf(d.g) + absf(d.b) > 0.16:
				check(false, "salto de %s às %.2f h" % [n, i / 20.0])
		if absf(now.light_energy - last.light_energy) > 0.12:
			check(false, "salto de luz às %.2f h" % (i / 20.0))
		last = now
	var noon := SkyKeys.sun_direction(12.0)
	check(noon.y > 0.85 and noon.z < 0.0, "ao meio-dia o sol está alto, ao norte")
	check(SkyKeys.sun_direction(7.0).x > 0.5 and SkyKeys.sun_direction(17.0).x < -0.5, "nasce a leste e se põe a oeste")
	return true


func t_so_uma_luz_e_niveis() -> bool:
	check(sky.find_children("*", "DirectionalLight3D", true, false).size() == 1, "uma luz direcional")
	var parts := 0
	for n in stage.find_children("*", "MeshInstance3D", true, false):
		parts += 1
	check(parts <= 3, "chuva, respingo e vidro: %d malhas" % parts)
	return true


func t_agua_no_vidro() -> bool:
	var v := SimVehicle.new()
	v.spec = root.get_node("Catalog").get_def("vehicles", "hatch_manual")
	v.freeze = true
	stage.add_child(v)
	stage.vehicle = v
	climate.apply("chuva")
	sky.jump()
	var w: Node = sky.glass_rain
	await create_timer(8.0).timeout
	var dirty: float = w.water_at(0.5)
	check(dirty > 0.8, "sem limpador o vidro enche (%.2f)" % dirty)
	v.wiper = 2
	await create_timer(4.0).timeout
	var worst := 0.0
	for i in 30:
		await process_frame
		worst = maxf(worst, w.water_at(0.5))
	check(worst < 0.35, "o limpador mantém limpo (%.2f)" % worst)
	v.wiper = 0
	await create_timer(1.5).timeout
	check(not w.wiper.moving(), "desligado, a borracha volta ao repouso")
	climate.apply("dia")
	sky.jump()
	await create_timer(10.0).timeout
	check(w.level < 0.01 and not w.visible, "seca depois da chuva")
	stage.free()
	return true
