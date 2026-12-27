class_name DashSound
extends RefCounted
## Painel e comandos do veículo do jogador: relé da seta, buzina, limpador, avisos,
## portas, cinto, freio de mão e bipe de ré. Compara com a leitura anterior.

const BLINK_HALF := 30.0 / 90.0          ## 90 ciclos por minuto, como as lanternas.
const HORN := {&"moto": &"buzina_moto", &"truck": &"buzina_pesado", &"bus": &"buzina_pesado", &"articulated": &"buzina_pesado"}

var vehicle: SimVehicle
var heavy: bool
var wiper := WiperClock.new()
var _horn: SoundLoop
var _last := {}
var _relay_on := false
var _due := {}                           ## aviso -> s até repetir
var _pressed := 0.0


func _init(v: SimVehicle, parent: Node3D) -> void:
	vehicle = v
	heavy = v.kind in [&"truck", &"bus", &"articulated"]
	_horn = SoundLoop.make(parent, HORN.get(v.kind, &"buzina_carro"), &"Motor")
	_last = _read()


func _read() -> Dictionary:
	return {"belt": vehicle.belt, "door": vehicle.door_open, "park": vehicle.handbrake > 0.5, "stand": vehicle.stand_down,
		"helmet": vehicle.helmet, "visor": vehicle.visor_closed, "lever": vehicle.selector, "lights": vehicle.headlight}


func run(delta: float) -> void:
	var now := _read()
	for key: String in now:
		if now[key] != _last[key] and not Sfx.hand_busy():
			_moved(key, now[key])
	if heavy and now.park and not _last.park:
		Sfx.near(&"ar_alivia")
	_last = now
	_horn.aim(0.0 if vehicle.horn else -80.0, 1.0, delta, 700.0)
	if vehicle.blinker != 0 or vehicle.hazard:
		if _every("relay", BLINK_HALF, delta):
			_relay_on = not _relay_on
			Sfx.near(&"seta_liga" if _relay_on else &"seta_solta")
	else:
		_due.erase("relay")
		_relay_on = false
	if not vehicle.is_moto() and wiper.advance(vehicle.wiper, delta):
		# No vidro seco a borracha arrasta mais.
		Sfx.near(&"limpador_passa", 0.0 if Climate.is_raining() else 4.0, 1.12 if vehicle.wiper == 2 else 1.0)
	if heavy:
		_air_brake()
	_reminders(delta)


func _moved(key: String, to: Variant) -> void:
	match key:
		"belt": Sfx.near(&"cinto_trava")
		"door": Sfx.near(&"porta_abre" if to else &"porta_fecha")
		"park": Sfx.near(&"freio_mao_puxa")
		"stand": Sfx.near(&"cavalete_move")
		"helmet": Sfx.near(&"capacete_poe")
		"visor": Sfx.near(&"cabine_viseira")
		"lights": Sfx.near(&"cabine_alavanca")
		"lever":
			if vehicle.transmission in [&"auto", &"cvt", &"ev"] and not vehicle.is_moto():
				Sfx.near(&"cabine_cambio")


## Soltar o pedal joga fora a pressão que a pisada usou.
func _air_brake() -> void:
	var pedal := vehicle.input.brake
	if pedal > 0.05:
		_pressed = maxf(_pressed, pedal)
	elif _pressed > 0.0:
		if _pressed > 0.25:
			Sfx.near(&"ar_alivia", -14.0 * (1.0 - _pressed))
		_pressed = 0.0


func _reminders(delta: float) -> void:
	var on := vehicle.engine_on
	if heavy and on and (vehicle.gear < 0 or vehicle.selector == &"R"):
		if _every("reverse", 0.9, delta):
			Sfx.at(&"re_bipe", vehicle.rear_point() + Vector3.UP)
	else:
		_due.erase("reverse")
	if vehicle.is_moto() or not on:
		return
	if not vehicle.belt and vehicle.speed_kmh > 5.0 and _every("belt", 1.0, delta):
		Sfx.near(&"painel_cinto")
	if vehicle.door_open and _every("door", 1.6, delta):
		Sfx.near(&"painel_porta")


## Verdadeiro na primeira vez e depois a cada `period`.
func _every(what: String, period: float, delta: float) -> bool:
	var left: float = _due.get(what, 0.0) - delta
	if left > 0.0:
		_due[what] = left
		return false
	_due[what] = maxf(left + period, 0.0) if _due.has(what) else period
	return true
