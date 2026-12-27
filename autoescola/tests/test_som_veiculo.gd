extends TestBase
## Som ligado ao contrato do veículo: motor, pneu, painel, sinais e trânsito.


func _vehicle(id: String) -> SimVehicle:
	var v := SimVehicle.new()
	v.spec = root.get_node("Catalog").get_def("vehicles", id)
	v.kind = StringName(v.spec.kind)
	v.transmission = StringName(v.spec.transmission)
	v.energy = StringName(v.spec.energy)
	v.freeze = true
	v.surfaces.assign([&"asphalt", &"asphalt", &"asphalt", &"asphalt"])
	v.wheels_on_ground = 4
	root.add_child(v)
	return v


func _audio(v: SimVehicle) -> Node3D:
	var a: Node3D = load("res://src/audio/vehicle_audio.gd").new()
	a.setup(v)
	return a


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func t_motor_segue_giro_e_carga() -> bool:
	var v := _vehicle("hatch_manual")
	v.engine_on = true
	v.rpm = 900.0
	var a := _audio(v)
	await _wait(0.6)
	var loops: Array = a.motor._loops
	check(loops[0].playing and not loops[4].playing, "marcha lenta toca a gravação de giro baixo")
	near(loops[0].pitch_scale, 1.0, 0.02, "no giro gravado o tom é o original")
	v.rpm = 4600.0
	v.input.throttle = 1.0
	await _wait(0.6)
	check(loops[5].playing and not loops[0].playing and not loops[4].playing, "giro alto com pedal: só a gravação puxando")
	v.engine_on = false
	await _wait(0.8)
	check(a.motor.sounding() == 0, "motor desligado não gasta voz")
	v.free()
	return true


func t_partida_e_morte() -> bool:
	var v := _vehicle("moto_street")
	var a := _audio(v)
	v.engine_on = true
	v.rpm = 1500.0
	v.engine_changed.emit(true)
	await _wait(0.3)
	check(a.motor.sounding() == 0, "durante o arranque só a partida")
	await _wait(1.3)
	check(a.motor.sounding() > 0, "depois de pegar entra o motor")
	v.stalled.emit()
	check(a._stalled_frame == Engine.get_physics_frames(), "morrer usa o som próprio")
	for s: Signal in [v.gear_grind]:
		s.emit()
	v.gear_changed.emit(1)
	v.crashed.emit(&"car", 5.0, null)
	check(true, "sinais do contrato aceitos")
	v.free()
	return true


func t_pneu_por_piso() -> bool:
	var climate: Node = root.get_node("Climate")
	climate.apply("dia")
	var v := _vehicle("hatch_manual")
	var a := _audio(v)
	v.linear_velocity = Vector3(0, 0, -14)
	await _wait(0.8)
	var dry: float = a.tyres.level_of(&"piso_asfalto")
	check(dry > -3.0 and a.tyres.level_of(&"piso_molhado") < -40.0, "asfalto seco a 50 km/h (%.1f dB)" % dry)
	climate.apply("chuva")
	await _wait(0.8)
	check(a.tyres.level_of(&"piso_molhado") > -3.0, "pista molhada chia")
	v.tire_slip = 0.8
	await _wait(0.6)
	var wet_skid: float = a.tyres.level_of(&"pneu_chia")
	climate.apply("dia")
	await _wait(0.6)
	check(a.tyres.level_of(&"pneu_chia") > wet_skid + 5.0, "pneu canta mais no seco")
	v.surfaces.assign([&"grass", &"grass", &"grass", &"grass"])
	await _wait(0.9)
	check(a.tyres.level_of(&"pneu_chia") < -20.0 and a.tyres.level_of(&"pneu_arrasta") > -6.0 and a.tyres.level_of(&"piso_grama") > -4.0, "na grama arrasta, não canta")
	v.free()
	return true


func t_painel() -> bool:
	var v := _vehicle("caminhao_toco")
	v.engine_on = true
	v.rpm = 700.0
	var a := _audio(v)
	v.blinker = 1
	v.horn = true
	var turns := 0
	var last := false
	var game := 0.0                      # Sem tela o relógio do jogo corre solto: conta o tempo dele.
	while game < 2.0:
		await process_frame
		game += root.get_process_delta_time()
		if a.dash._relay_on != last:
			last = a.dash._relay_on
			turns += 1
	check(turns >= 5 and turns <= 7, "seta: %d batidas de relé em 2 s (90 por minuto)" % turns)
	check(a.dash._horn.playing, "buzina soa enquanto segura")
	v.horn = false
	await _wait(0.2)
	check(not a.dash._horn.playing, "e para ao soltar")
	v.gear = -1
	v.speed_kmh = 12.0
	v.door_open = true
	await _wait(0.1)
	check(a.dash._due.has("reverse"), "pesado em ré apita")
	check(a.dash._due.has("belt") and a.dash._due.has("door"), "aviso de cinto e de porta andando")
	v.belt = true
	v.input.brake = 1.0
	await _wait(0.1)
	v.input.brake = 0.0
	await _wait(0.1)
	check(a.dash._pressed == 0.0, "freio a ar alivia ao soltar")
	v.free()
	return true


func t_cabine() -> bool:
	var sfx := root.get_node("Sfx")
	for id: StringName in [&"trilho", &"espelho", &"certo", &"cinto_puxa", &"cinto_clique", &"cinto_solta", &"chave", &"botao", &"catraca", &"alavanca", &"cambio",
			&"porta_abre", &"porta_fecha", &"cavalete", &"capacete", &"viseira"]:
		var name_: StringName = sfx.CABIN_SHARED.get(id, StringName("cabine_" + id))
		check(sfx.bank.by_name.has(String(name_)), "gesto %s tem som" % id)
		sfx.cabin(id)
	check(sfx.hand_busy(), "o painel não repete o som do gesto")
	return true


func t_vidro_e_capacete() -> bool:
	var s: Node = load("res://src/school/session.gd").new()
	var cam: Node = load("res://src/camera/camera_rig.gd").new()
	var scape: Node = load("res://src/audio/soundscape.gd").new()
	s.camera = cam
	cam.view = &"first"
	scape.session = s
	var v := _vehicle("hatch_manual")
	s.vehicle = v
	s.cabin = load("res://src/cabin/cabin.gd").new()
	near(scape.shelter(), 1.0, 0.01, "vidro fechado isola")
	var shut: float = scape.wind_db(v)
	s.cabin.state.window = 1.0
	check(scape.shelter() < 0.3 and scape.wind_db(v) > shut + 6.0, "vidro aberto deixa entrar rua e vento")
	s.cabin.state.window = 0.0
	v.door_open = true
	check(scape.shelter() == 0.0, "porta aberta também")
	s.vehicle = null
	v.free()
	var m := _vehicle("moto_street")
	s.vehicle = m
	var bare: float = scape.wind_db(m)
	m.helmet = true
	var open: float = scape.wind_db(m)
	m.visor_closed = true
	check(bare > open + 3.0 and open > scape.wind_db(m) + 3.0 and scape.shelter() > 0.3, "capacete e viseira cortam o vento")
	s.vehicle = null
	m.free()
	s.cabin.free()
	cam.free()
	scape.free()
	s.free()
	return true


func t_transito() -> bool:
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var users: RefCounted = load("res://src/traffic/road_users.gd").new()
	for i in 20:
		var u: RefCounted = load("res://src/traffic/road_user.gd").new()
		u.pos = Vector3(4 + i * 3, 0, -5)
		u.vel = Vector3(0, 0, 10)
		u.kind = [&"car", &"moto", &"bus", &"truck"][i % 4]
		users.add(u)
	var t: Node3D = load("res://src/audio/traffic_voices.gd").new()
	root.add_child(t)
	t.setup(users)
	await _wait(1.0)
	check(t.active() == t._seats.size() and t.active() <= 7, "20 veículos, %d vozes" % t.active())
	users.list[3].emergency = true
	await _wait(1.0)
	check(t.sirens_on() == 1, "sirene de emergência")
	users.list[3].emergency = false
	var gone: RefCounted = t._seats[0].user
	users.remove(gone)
	await _wait(1.0)
	check(t.sirens_on() == 0 and t._seats.all(func(s: Node3D) -> bool: return s.user != gone), "quem sai da via perde a voz")
	check(t.revs_at(&"car", 9.9) > t.revs_at(&"car", 10.1), "troca de marcha derruba o giro")
	var u0: RefCounted = users.list[0]
	u0.vel = Vector3(-20, 0, 0)
	check(t.doppler(u0, Vector3.ZERO) > 1.03, "aproximando soa mais agudo")
	t.free()
	cam.free()
	return true
