extends Node3D
## Som da sessão: cria o do veículo do jogador e o do trânsito, mistura os fundos
## (rua, pássaros, noite, avenida, chuva) e toca o semáforo sonoro de pedestre.

const CROSS_HEAR := 26.0
const CROSS_RATE := {&"green": 0.5, &"yellow": 0.18}
const BEDS: Array[StringName] = [&"fundo_dia", &"fundo_passaros", &"fundo_noite", &"fundo_avenida", &"chuva_rua", &"chuva_teto"]
const OFF := -60.0

var session: Session
var vehicle_audio: VehicleAudio
var traffic: TrafficVoices
var _beds: Dictionary = {}                ## id -> AudioStreamPlayer
var _level: Dictionary = {}               ## id -> dB atual, sem o do catálogo
var _downtown := true
var _heads: Array[Dictionary] = []        ## Sinaleiras de pedestre: {pos, group}.
var _head := {}
var _look := 0.0
var _tick := 0.0


func setup(s: Session) -> void:
	session = s
	_downtown = s.config.get("map", "") == "cidade"
	for id in BEDS:
		var p := AudioStreamPlayer.new()
		p.stream = Sfx.bank.find(id).stream(0)
		# A chuva no teto já é som de dentro: não passa pelo vidro.
		p.bus = &"SFX" if id == &"chuva_teto" else &"Ambiente"
		add_child(p)
		_beds[id] = p
		_level[id] = OFF
	traffic = TrafficVoices.new()
	add_child(traffic)
	traffic.setup(s.users)
	if s.net:
		for set_: Dictionary in s.net.lights:
			for h: Dictionary in set_.get("heads", []):
				if h.get("kind") == "ped":
					_heads.append({"pos": RoadNet.v3(h.pos), "group": StringName(h.group)})


func _exit_tree() -> void:
	SoundMixer.glass = 0.0
	SoundMixer.speech = 0.0
	Sfx.hush()


func _process(delta: float) -> void:
	if session == null:
		return
	# O modo livre troca de veículo no meio da sessão: o novo precisa do próprio som.
	var v := session.vehicle
	if v and (not is_instance_valid(vehicle_audio) or vehicle_audio.vehicle != v):
		vehicle_audio = VehicleAudio.new()
		vehicle_audio.setup(v)
	SoundMixer.glass = move_toward(SoundMixer.glass, shelter(), delta * 4.0)
	if v:
		vehicle_audio.tyres.wind_db = wind_db(v)
	SoundMixer.speech = move_toward(SoundMixer.speech, 1.0 if Voice.is_speaking() else 0.0, delta * 3.0)
	_mix(delta)
	_crossing(delta)


## Ouvido dentro de um veículo fechado, com a porta fechada.
func is_enclosed() -> bool:
	return session.camera != null and session.camera.view == &"first" and session.vehicle != null \
		and not session.vehicle.is_moto() and not session.vehicle.door_open


## Quanto há entre o ouvido e a rua: 1 = carro fechado, 0 = ar livre.
func shelter() -> float:
	var v := session.vehicle
	if v == null or session.camera == null or session.camera.view != &"first":
		return 0.0
	if v.is_moto():
		return (0.45 if v.visor_closed else 0.2) if v.helmet else 0.0
	# Uma fresta já deixa entrar quase todo o barulho.
	return 1.0 - 0.8 * sqrt(window()) if is_enclosed() else 0.0


func window() -> float:
	return session.cabin.state.window if session.cabin else 0.0


func wind_db(v: SimVehicle) -> float:
	if v.is_moto():
		return 6.0 - (5.0 if v.helmet else 0.0) - (6.0 if v.helmet and v.visor_closed else 0.0)
	return lerpf(-4.0, 5.0, sqrt(window())) if is_enclosed() else -3.0


func bed_db(id: StringName) -> float:
	return _level[id]


func _mix(delta: float) -> void:
	var h := Climate.hour
	var day := smoothstep(5.0, 6.5, h) * (1.0 - smoothstep(18.0, 19.5, h))
	var dawn := smoothstep(4.8, 5.8, h) * (1.0 - smoothstep(7.5, 9.5, h))
	# A chuva espanta bicho e gente antes de ficar forte.
	var hush := -26.0 * smoothstep(0.0, 0.5, Climate.rain)
	var rain := -80.0 if not Climate.is_raining() else -14.0 * (1.0 - Climate.rain)
	var speed := session.vehicle.speed_kmh if session.vehicle else 0.0
	_bed(&"fundo_dia", TyreSound.share_db(day) + hush, delta)
	_bed(&"fundo_passaros", TyreSound.share_db(maxf(dawn, day * 0.12)) + hush - 8.0 * Climate.fog, delta)
	_bed(&"fundo_noite", TyreSound.share_db(1.0 - day) + hush, delta)
	_bed(&"fundo_avenida", lerpf(-9.0, 0.0, day) + (0.0 if _downtown else -10.0), delta)
	_bed(&"chuva_rua", rain, delta)
	_bed(&"chuva_teto", rain + lerpf(-50.0, 0.0, SoundMixer.glass) + minf(speed * 0.05, 4.0), delta)


func _bed(id: StringName, db: float, delta: float) -> void:
	var now: float = move_toward(_level[id], maxf(db, OFF), delta * 22.0)
	_level[id] = now
	var p: AudioStreamPlayer = _beds[id]
	if now <= OFF:
		p.stop()
		return
	p.volume_db = Sfx.bank.find(id).db + now
	if not p.playing:
		p.play(randf() * p.stream.get_length())


## Sinaleira de pedestre mais próxima: toque pausado no verde e apressado quando
## o tempo está acabando.
func _crossing(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _heads.is_empty():
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		_head = {}
		var nearest := CROSS_HEAR
		for h in _heads:
			var d := cam.global_position.distance_to(h.pos)
			if d < nearest and CROSS_RATE.has(session.net.light(h.group)):
				nearest = d
				_head = h
	_tick -= delta
	if _tick <= 0.0 and not _head.is_empty():
		_tick = CROSS_RATE.get(session.net.light(_head.group), 0.4)
		if CROSS_RATE.has(session.net.light(_head.group)):
			Sfx.at(&"pedestre_toque", _head.pos)
