extends Node3D
## Som da sessão: veículo do jogador, trânsito perto, semáforo sonoro e os
## ambientes (rua de dia, pássaros, noite, trânsito ao longe, chuva).

const PED_RADIUS := 26.0
const PED_EVERY := {&"green": 0.5, &"yellow": 0.18}
const LAYERS: Array[StringName] = [&"amb_dia", &"amb_passaros", &"amb_noite", &"amb_transito", &"chuva_fora", &"chuva_dentro"]

var session: Session
var vehicle_audio: VehicleAudio
var traffic: TrafficVoices
var _ambient: Dictionary = {}             ## id -> AudioStreamPlayer
var _gain: Dictionary = {}
var _level: Dictionary = {}
var _cabin := 0.0
var _duck := 0.0
var _ped_heads: Array[Dictionary] = []    ## {pos, group}
var _ped: Dictionary = {}
var _ped_scan := 0.0
var _ped_t := 0.0
var _city := 1.0


func setup(s: Session) -> void:
	session = s
	_city = 1.0 if s.config.get("map", "") == "cidade" else 0.45
	for id in LAYERS:
		var def: Dictionary = Sfx.library.get_def(String(id))
		var p := AudioStreamPlayer.new()
		p.stream = Sfx.library.stream_at(def, 0)
		# A chuva no teto se ouve de dentro: não passa pelo filtro da cabine.
		p.bus = &"SFX" if id == &"chuva_dentro" else AudioBuses.AMBIENT
		add_child(p)
		_ambient[id] = p
		_gain[id] = 0.0
		_level[id] = float(def.volume)
	traffic = TrafficVoices.new()
	add_child(traffic)
	traffic.setup(s.users)
	if s.net:
		for l in s.net.lights:
			for h: Dictionary in l.get("heads", []):
				if h.get("kind", "car") == "ped":
					_ped_heads.append({"pos": RoadNet.v3(h.pos), "group": StringName(h.group)})


func _exit_tree() -> void:
	AudioBuses.set_cabin(0.0)
	AudioBuses.set_duck(0.0)
	Sfx.stop_world()


func _process(delta: float) -> void:
	if session == null:
		return
	# O modo livre troca de veículo no meio da sessão: o som nasce com o novo.
	if session.vehicle and (not is_instance_valid(vehicle_audio) or vehicle_audio.vehicle != session.vehicle):
		vehicle_audio = VehicleAudio.new()
		vehicle_audio.setup(session.vehicle)
	_cabin = move_toward(_cabin, 1.0 if is_enclosed() else 0.0, delta * 4.0)
	AudioBuses.set_cabin(_cabin)
	_duck = move_toward(_duck, 1.0 if Voice.is_speaking() else 0.0, delta * 3.0)
	AudioBuses.set_duck(_duck)
	_mix_ambient(delta)
	_pedestrian_light(delta)


## Câmera dentro de um veículo fechado, com a porta fechada.
func is_enclosed() -> bool:
	return session.camera != null and session.camera.view == &"first" and session.vehicle != null \
		and not session.vehicle.is_moto() and not session.vehicle.door_open


func ambient_gain(id: StringName) -> float:
	return _gain[id]


func _mix_ambient(delta: float) -> void:
	var h := Climate.hour
	var day := smoothstep(5.0, 6.5, h) * (1.0 - smoothstep(18.0, 19.5, h))
	var dawn := smoothstep(4.8, 5.8, h) * (1.0 - smoothstep(7.5, 9.5, h))
	var dry := 1.0 - 0.85 * Climate.rain
	var rush := 0.45 + 0.55 * day
	var speed := clampf(session.vehicle.linear_velocity.length() / 20.0, 0.0, 1.0) if session.vehicle else 0.0
	var fall := pow(Climate.rain, 0.6)
	_fade(&"amb_dia", day * dry * 0.9, delta)
	_fade(&"amb_passaros", clampf(0.30 * day + 0.70 * dawn, 0.0, 1.0) * dry * (1.0 - 0.5 * Climate.fog), delta)
	_fade(&"amb_noite", (1.0 - day) * dry, delta)
	_fade(&"amb_transito", rush * _city * (1.0 - 0.4 * Climate.fog), delta)
	_fade(&"chuva_fora", fall * (1.0 - 0.6 * _cabin), delta)
	_fade(&"chuva_dentro", fall * _cabin * (0.7 + 0.3 * speed), delta)


func _fade(id: StringName, target: float, delta: float) -> void:
	var g := lerpf(_gain[id], target, 1.0 - exp(-delta * 1.8))
	_gain[id] = g
	var p: AudioStreamPlayer = _ambient[id]
	if g < 0.01:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(g * float(_level[id]))
	if not p.playing:
		p.play(randf() * p.stream.get_length() * 0.9)


## Toque do semáforo de pedestre mais próximo: lento com o verde, rápido quando
## o tempo está acabando.
func _pedestrian_light(delta: float) -> void:
	_ped_scan -= delta
	var cam := get_viewport().get_camera_3d()
	if cam == null or _ped_heads.is_empty():
		return
	if _ped_scan <= 0.0:
		_ped_scan = 0.4
		_ped = {}
		var best := PED_RADIUS * PED_RADIUS
		for h in _ped_heads:
			var d := cam.global_position.distance_squared_to(h.pos)
			if d < best and PED_EVERY.has(session.net.light(h.group)):
				best = d
				_ped = h
	_ped_t -= delta
	if _ped.is_empty() or _ped_t > 0.0:
		return
	var state := session.net.light(_ped.group)
	if PED_EVERY.has(state):
		_ped_t = PED_EVERY[state]
		Sfx.at(&"semaforo_pedestre", _ped.pos)
