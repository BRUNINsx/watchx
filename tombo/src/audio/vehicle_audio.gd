class_name VehicleAudio
extends Node3D
## Som de um veículo: motor (faixas de giro cruzadas, com e sem carga), pneu,
## rolagem, vento e lataria raspando. Só cria e gasta voz com motorista a bordo.

const PROFILE := {"compacto": ["motor_compacto", 1.0], "esportivo": ["motor_esportivo", 1.0], "picape": ["motor_diesel", 1.14], "caminhao": ["motor_diesel", 0.86]}
const CHECK_EVERY := 0.25
const MUTE_BELOW := 0.015

var vehicle: Vehicle

var _bands: Array[AudioStreamPlayer3D] = []    # [marcha lenta, off1, on1, off2, on2...]
var _gains: PackedFloat32Array = []
var _rpms: Array = []
var _redline := 6000.0
var _tune := 1.0
var _level := 0.8
var _layers := {}                              # "rolagem" -> AudioStreamPlayer3D
var _layer_gain := {}
var _rpm := 0.0
var _load := 0.0
var _awake := false
var _wait := 0.0
var _scrape := 0.0


func _ready() -> void:
	_wait = randf() * CHECK_EVERY


## Batida leve repetida da mesma lataria = está raspando.
func note_scrape(amount: float) -> void:
	_scrape = minf(_scrape + amount, 1.0)


func is_awake() -> bool:
	return _awake


func _process(delta: float) -> void:
	if not _awake:
		_wait -= delta
		if _wait > 0.0:
			return
		_wait = CHECK_EVERY
		if not _wanted():
			return
		_wake()
	elif not _wanted() and _rpm < 50.0:
		_sleep()
		return
	_engine(delta)
	_surface(delta)


func _wanted() -> bool:
	return vehicle.driver != null or vehicle.throttle > 0.01 or (_scrape > 0.05 and vehicle.linear_velocity.length() > 1.0)


func _wake() -> void:
	_awake = true
	if not _bands.is_empty():
		return
	var profile: Array = PROFILE.get(vehicle.vehicle_id, ["motor_compacto", 1.0])
	var def := Sfx.library.get_def(String(vehicle.def.get("engine_sound", profile[0])))
	_tune = profile[1]
	_rpms = def.rpms
	_redline = float(def.redline)
	_level = float(def.volume)
	for i in (def.files as Array).size():
		_bands.append(_player(Sfx.library.stream_at(def, i), float(def.reach), 7.0))
	_gains.resize(_bands.size())
	for id: String in ["rolagem", "pneu_cantando", "vento", "raspando"]:
		var d := Sfx.library.get_def(id)
		_layers[id] = _player(Sfx.library.stream_at(d, 0), float(d.reach), 6.0)
		_layer_gain[id] = 0.0


func _sleep() -> void:
	_awake = false
	for p: AudioStreamPlayer3D in _bands:
		p.stop()
	for id: String in _layers:
		(_layers[id] as AudioStreamPlayer3D).stop()
		_layer_gain[id] = 0.0


func _engine(delta: float) -> void:
	var on := vehicle.driver != null or vehicle.throttle > 0.01
	var idle := float(_rpms[0])
	var target := maxf(vehicle.rpm_ratio() * _redline, idle) if on else 0.0
	_rpm = lerpf(_rpm, target, 1.0 - exp(-delta * (14.0 if target > _rpm else 9.0)))
	_load = lerpf(_load, clampf(vehicle.throttle, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	for i in _gains.size():
		_gains[i] = 0.0
	# Entre duas faixas vizinhas, cruzamento de energia igual.
	var top := _rpms.size() - 1
	var low := 0
	while low < top - 1 and _rpm >= float(_rpms[low + 1]):
		low += 1
	var t := clampf(inverse_lerp(float(_rpms[low]), float(_rpms[low + 1]), _rpm), 0.0, 1.0)
	_band_gain(low, cos(t * PI / 2.0))
	_band_gain(low + 1, sin(t * PI / 2.0))
	var health_cough := 1.0 - 0.10 * (1.0 - vehicle.health) * float(randf() < 0.3)
	var alive := clampf(_rpm / idle, 0.0, 1.0)
	var volume := _level * alive * health_cough * (0.5 + 0.22 * _load + 0.28 * _rpm / _redline)
	for i in _bands.size():
		var band := (i + 1) / 2
		_drive(_bands[i], _gains[i] * volume, _tune * maxf(_rpm, 60.0) / float(_rpms[band]))


## Faixa 0 só tem um laço; as outras têm par sem carga / com carga.
func _band_gain(band: int, gain: float) -> void:
	if band == 0:
		_gains[0] = gain
		return
	_gains[band * 2 - 1] = gain * cos(_load * PI / 2.0)
	_gains[band * 2] = gain * sin(_load * PI / 2.0)


func _surface(delta: float) -> void:
	var speed := vehicle.linear_velocity.length()
	var upright := vehicle.global_basis.y.y > 0.5
	_scrape = maxf(_scrape - delta * 2.5, 0.0)
	var skid := 0.0
	if upright and speed > 2.0:
		if vehicle.has_method(&"skid_amount"):
			skid = vehicle.call(&"skid_amount")
		else:
			skid = clampf((absf(vehicle.linear_velocity.dot(vehicle.global_basis.x)) - 2.0) / 7.0, 0.0, 1.0)
	var scrape := _scrape * clampf(speed / 9.0, 0.0, 1.0)
	if not upright:
		scrape = maxf(scrape, clampf((speed - 1.0) / 10.0, 0.0, 1.0) * float(absf(vehicle.linear_velocity.y) < 2.5))
	var roll := clampf(speed / 28.0, 0.0, 1.0) * float(upright)
	_layer("rolagem", roll * 0.75, 0.75 + 0.5 * roll, delta)
	_layer("pneu_cantando", pow(skid, 0.7) * 0.9, 0.86 + 0.26 * clampf(speed / 25.0, 0.0, 1.0), delta)
	_layer("vento", pow(clampf((speed - 8.0) / 32.0, 0.0, 1.0), 1.4) * 0.9, 0.8 + 0.45 * clampf(speed / 45.0, 0.0, 1.0), delta)
	_layer("raspando", scrape, 0.85 + 0.3 * clampf(speed / 20.0, 0.0, 1.0), delta)


func _layer(id: String, target: float, pitch: float, delta: float) -> void:
	var g := lerpf(float(_layer_gain[id]), target, 1.0 - exp(-delta * 14.0))
	_layer_gain[id] = g
	_drive(_layers[id], g * 0.8, pitch)


## Laço mudo é voz jogada fora: para e retoma de um ponto qualquer.
func _drive(p: AudioStreamPlayer3D, gain: float, pitch: float) -> void:
	if gain < MUTE_BELOW:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(gain)
	p.pitch_scale = clampf(pitch, 0.2, 3.0)
	if not p.playing:
		p.play(randf() * p.stream.get_length() * 0.9)


func _player(stream: AudioStream, reach: float, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.unit_size = unit
	p.max_distance = reach
	p.max_db = 0.0
	add_child(p)
	return p
