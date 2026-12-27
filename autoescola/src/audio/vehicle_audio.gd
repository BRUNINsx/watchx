class_name VehicleAudio
extends Node3D
## Tudo que se ouve do veículo do jogador: motor, pneu, piso, vento, painel,
## buzina, limpador e avisos. Filho do veículo; só lê o contrato SimVehicle.

const BLINK_PERIOD := 60.0 / 90.0        ## O mesmo ritmo do VehicleVisual.set_lights.
const START_DELAY := {&"moto": 0.45, &"car": 0.75}
const HEAVY_START := 1.0
const ROLLS: Array[StringName] = [&"rolagem_asfalto", &"rolagem_molhada", &"rolagem_terra", &"rolagem_grama", &"rolagem_pedra"]
const ROLL_OF := {&"grass": 3, &"dirt": 2, &"sand": 2, &"cobble": 4}
const REVERSE_BEEP := 0.95
const BELT_CHIME := 0.95
const DOOR_CHIME := 1.4

var vehicle: SimVehicle
var engine: EngineVoice
var _hum: EngineVoice                    ## Motor elétrico do híbrido.
var _loops: Dictionary = {}              ## nome -> LoopVoice
var _horn: LoopVoice
var _start_t := 1.0                      ## Conta da partida; 1+ = laço cheio.
var _start_len := 0.75
var _blink_t := 0.0
var _blink_on := false
var _beep_t := 0.0
var _belt_t := 0.0
var _door_t := 0.0
var _heavy := false
var _was := {}                           ## Última leitura de cada comando do painel.
var _wheel_was: Array[StringName] = []
var _brake_peak := 0.0
var _stalled := false
var _wiper := WiperClock.new()


func setup(v: SimVehicle) -> void:
	vehicle = v
	name = "VehicleAudio"
	_heavy = v.kind in [&"truck", &"bus", &"articulated"]
	position = Vector3(0, 0.7, 0.45 * v.size().z if v.kind == &"bus" else -0.25 * v.size().z)
	v.add_child(self)
	var fam := EngineVoice.family_of(v.spec)
	engine = EngineVoice.new(self, fam[0], fam[1], AudioBuses.ENGINE)
	if v.energy == &"hibrido":
		_hum = EngineVoice.new(self, EngineVoice.ELECTRIC, 1.0, AudioBuses.ENGINE)
	for id: StringName in ROLLS:
		_loops[id] = LoopVoice.new(self, id, AudioBuses.ENGINE, true)
	for id: StringName in [&"pneu_cantando", &"pneu_solto", &"vento", &"raspando"]:
		_loops[id] = LoopVoice.new(self, id, AudioBuses.ENGINE, true)
	_horn = LoopVoice.new(self, &"buzina_moto" if v.is_moto() else (&"buzina_pesado" if _heavy else &"buzina_carro"), AudioBuses.ENGINE, true)
	_start_len = HEAVY_START if _heavy else float(START_DELAY.get(v.kind, 0.75))
	_start_t = 1.0 if v.engine_on else 0.0
	_was = _panel()
	v.engine_changed.connect(_on_engine)
	v.stalled.connect(_on_stalled)
	v.gear_grind.connect(func() -> void: Sfx.flat(&"arranhar"))
	v.gear_changed.connect(_on_gear)
	v.crashed.connect(func(kind: StringName, speed: float, _other: Node) -> void: Sfx.crash(kind, speed, front()))


func front() -> Vector3:
	return vehicle.front_point() + Vector3.UP * 0.5


func _process(delta: float) -> void:
	_run_engine(delta)
	_run_tyres(delta)
	_run_panel(delta)
	_run_warnings(delta)


# --- Motor --------------------------------------------------------------------

func is_electric() -> bool:
	return engine.family == EngineVoice.ELECTRIC


func _run_engine(delta: float) -> void:
	if vehicle.engine_on:
		_start_t = minf(_start_t + delta / (_start_len + 0.6), 1.0)
	else:
		_start_t = maxf(_start_t - delta * 5.0, 0.0)
	var pedal := vehicle.input.throttle
	if is_electric():
		_run_electric(engine, pedal, delta)
		return
	if _hum:
		_run_electric(_hum, pedal, delta)
	# O laço só entra depois que o arranque pegou: antes disso quem toca é a partida.
	var alive := clampf((_start_t * (_start_len + 0.6) - _start_len) / 0.6, 0.0, 1.0)
	# Híbrido andando só no elétrico: giro zero, sem marcha lenta fantasma.
	alive *= clampf(vehicle.rpm / 300.0, 0.0, 1.0)
	engine.update(vehicle.rpm, pedal, alive * (0.85 if _heavy or vehicle.is_moto() else 0.75), delta)


## Zumbido cresce com a velocidade e com a força, inclusive a da regeneração.
func _run_electric(voice: EngineVoice, pedal: float, delta: float) -> void:
	var v := clampf(vehicle.speed_kmh / 60.0, 0.0, 1.0)
	var turn := vehicle.rpm if vehicle.rpm > 50.0 and is_electric() else vehicle.speed_kmh * 95.0
	var effort := maxf(pedal, vehicle.regen)
	var gain := (0.25 + 0.75 * effort) * sqrt(v) * (1.0 if vehicle.engine_on else 0.0)
	voice.update(turn, effort, gain * 0.9, delta)


func _on_engine(on: bool) -> void:
	if on:
		_start_t = 0.0
		if is_electric():
			Sfx.flat(&"aviso_cinto", -3.0, 1.5)
		else:
			Sfx.flat(&"partida_moto" if vehicle.is_moto() else (&"partida_pesado" if _heavy else &"partida_carro"))
	else:
		# `stalled` pode chegar antes ou depois neste mesmo passo.
		_after_off.call_deferred()


func _on_stalled() -> void:
	_stalled = true
	Sfx.flat(&"motor_morre")


func _after_off() -> void:
	if not _stalled and not is_electric():
		Sfx.flat(&"motor_desliga")
	_stalled = false


func _on_gear(_gear: int) -> void:
	if vehicle.transmission in [&"manual", &"semi"]:
		Sfx.flat(&"engate_moto" if vehicle.is_moto() else &"engate")


# --- Pneus, piso e vento --------------------------------------------------------

func _run_tyres(delta: float) -> void:
	var speed := vehicle.linear_velocity.length()
	var share := PackedFloat32Array([0, 0, 0, 0, 0])
	var total := maxf(vehicle.surfaces.size(), 1.0)
	for i in vehicle.surfaces.size():
		share[ROLL_OF.get(vehicle.surfaces[i], 0)] += 1.0 / total
	_note_bumps(speed)
	var hard := share[0] + share[4]
	# Pista molhada: o chiado da água cobre o ronco do asfalto.
	share[1] = share[0] * Climate.wet
	share[0] *= 1.0 - 0.65 * Climate.wet
	var upright := vehicle.global_basis.y.y > 0.5
	var on_ground := float(vehicle.wheels_on_ground > 0 and upright)
	var k := clampf(speed / 28.0, 0.0, 1.0)
	for i in ROLLS.size():
		(_loops[ROLLS[i]] as LoopVoice).drive(share[i] * on_ground * pow(k, 0.7) * 0.85, 0.72 + 0.55 * k, delta)
	var skid := skid_amount() * on_ground * clampf(speed / 3.0, 0.0, 1.0)
	var sing := pow(skid, 0.7) * lerpf(1.0, 0.35, Climate.wet)
	(_loops[&"pneu_cantando"] as LoopVoice).drive(sing * hard, 0.86 + 0.26 * clampf(speed / 25.0, 0.0, 1.0), delta)
	(_loops[&"pneu_solto"] as LoopVoice).drive(skid * (1.0 - hard), 0.8 + 0.3 * k, delta)
	var air := pow(clampf((speed - 6.0) / 32.0, 0.0, 1.0), 1.4) * (1.0 if vehicle.is_moto() else 0.55)
	(_loops[&"vento"] as LoopVoice).drive(air, 0.8 + 0.45 * k, delta)
	var fallen := 0.0 if upright else clampf((speed - 0.8) / 8.0, 0.0, 1.0)
	(_loops[&"raspando"] as LoopVoice).drive(fallen, 0.85 + 0.3 * k, delta)


## Quanto o pneu escorrega, 0..1. A física pode dar o número pronto em
## `skid_amount()`; sem ele, vale o quanto o veículo anda de lado.
func skid_amount() -> float:
	if vehicle.has_method(&"skid_amount"):
		return clampf(float(vehicle.call(&"skid_amount")), 0.0, 1.0)
	return clampf((absf(vehicle.linear_velocity.dot(vehicle.global_basis.x)) - 1.2) / 5.0, 0.0, 1.0)


## Roda que passou da rua para a guia ou para a lombada.
func _note_bumps(speed: float) -> void:
	var now := vehicle.surfaces
	if speed > 0.6 and now.size() == _wheel_was.size():
		for i in now.size():
			if now[i] != _wheel_was[i]:
				var db := lerpf(-14.0, 0.0, clampf(speed / 9.0, 0.0, 1.0))
				if (now[i] == &"sidewalk") != (_wheel_was[i] == &"sidewalk"):
					Sfx.flat(&"guia", db)
				elif now[i] == &"bump":
					Sfx.flat(&"suspensao", db)
	_wheel_was.assign(now)


# --- Painel ---------------------------------------------------------------------

func _panel() -> Dictionary:
	var v := vehicle
	return {&"belt": v.belt, &"door": v.door_open, &"hand": v.handbrake > 0.5, &"stand": v.stand_down,
		&"helmet": v.helmet, &"visor": v.visor_closed, &"sel": v.selector}


func _run_panel(delta: float) -> void:
	var v := vehicle
	var now := _panel()
	if now != _was:
		_panel_changed(now)
		_was = now
	_horn.drive(1.0 if v.horn else 0.0, 1.0, delta, 60.0)
	if v.blinker != 0 or v.hazard:
		if _blink_t <= 0.0:
			_blink_on = not _blink_on
			_blink_t += BLINK_PERIOD * 0.5
			Sfx.flat(&"seta_tique" if _blink_on else &"seta_taque")
		_blink_t -= delta
	else:
		_blink_on = false
		_blink_t = 0.0
	if not v.is_moto() and _wiper.advance(v.wiper, delta):
		Sfx.flat(&"limpador", 0.0 if Climate.is_raining() else 3.0, 1.0 if v.wiper == 1 else 1.12)
	if _heavy:
		_run_air(delta)


func _panel_changed(now: Dictionary) -> void:
	if now.belt != _was.belt:
		Sfx.flat(&"cinto")
	if now.door != _was.door:
		Sfx.flat(&"porta_abre" if now.door else &"porta_fecha")
	if now.hand != _was.hand:
		Sfx.flat(&"freio_ar" if _heavy else &"freio_mao")
	if now.stand != _was.stand:
		Sfx.flat(&"cavalete")
	if now.helmet != _was.helmet:
		Sfx.flat(&"capacete")
	elif now.visor != _was.visor:
		Sfx.flat(&"engate_moto", -6.0, 1.4)
	if now.sel != _was.sel and vehicle.transmission not in [&"manual", &"semi"]:
		Sfx.flat(&"engate", -3.0)


## Freio a ar: soltar o pedal depois de uma pisada alivia a pressão.
func _run_air(_delta: float) -> void:
	var b := vehicle.input.brake
	_brake_peak = maxf(_brake_peak, b)
	if b < 0.06:
		if _brake_peak > 0.3 and vehicle.engine_on:
			Sfx.flat(&"freio_ar", lerpf(-12.0, 0.0, _brake_peak))
		_brake_peak = 0.0


# --- Avisos -----------------------------------------------------------------------

func _run_warnings(delta: float) -> void:
	var v := vehicle
	var reversing := v.gear < 0 or v.selector == &"R"
	_beep_t -= delta
	if _heavy and v.engine_on and reversing:
		if _beep_t <= 0.0:
			_beep_t = REVERSE_BEEP
			Sfx.at(&"bipe_re", v.rear_point() + Vector3.UP)
	else:
		_beep_t = 0.0
	if v.is_moto() or not v.engine_on:
		_belt_t = 0.0
		_door_t = 0.0
		return
	_belt_t -= delta
	if not v.belt and _belt_t <= 0.0 and v.speed_kmh > 5.0:
		_belt_t = BELT_CHIME
		Sfx.flat(&"aviso_cinto")
	_door_t -= delta
	if v.door_open and _door_t <= 0.0:
		_door_t = DOOR_CHIME
		Sfx.flat(&"aviso_porta")
