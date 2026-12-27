class_name VehicleAudio
extends Node3D
## Som do veículo do jogador: liga os sinais do contrato SimVehicle e roda motor,
## pneus e painel a cada quadro. Fica preso ao veículo e morre com ele.

## Até o motor pegar (s), por tipo: enquanto isso quem toca é a gravação da partida.
const CRANK := {&"moto": 0.5, &"car": 0.8, &"truck": 1.0, &"bus": 1.0, &"articulated": 1.0}
const START_SOUND := {&"moto": &"partida_moto", &"car": &"partida_carro"}
const SETTLE := 0.9                      ## Fusão da partida com o laço do motor (s).

var vehicle: SimVehicle
var motor: MotorSound
var tyres: TyreSound
var dash: DashSound
var _electric: MotorSound                ## O segundo motor do híbrido.
var _running := 99.0                     ## s desde que ligou.
var _dying := 99.0
var _stalled_frame := -10


func setup(v: SimVehicle) -> void:
	vehicle = v
	name = "VehicleAudio"
	v.add_child(self)
	var which := MotorSound.family_for(v.spec)
	motor = MotorSound.new(self, which, &"Motor")
	if v.energy == &"hibrido":
		_electric = MotorSound.new(self, ["eletrico", 1.0], &"Motor")
	tyres = TyreSound.new(v, self)
	dash = DashSound.new(v, self)
	v.engine_changed.connect(_switched)
	v.stalled.connect(_stalled)
	v.gear_grind.connect(func() -> void: Sfx.near(&"marcha_arranha"))
	v.gear_changed.connect(_shifted)
	v.crashed.connect(func(kind: StringName, speed: float, _other: Node) -> void:
		Sfx.crash(kind, speed, v.front_point() + Vector3.UP * 0.5))


func is_electric() -> bool:
	return motor.family == "eletrico"


func _process(delta: float) -> void:
	_running += delta
	_dying += delta
	if is_electric():
		_hum(motor, delta)
	else:
		_burn(delta)
		if _electric:
			_hum(_electric, delta)
	tyres.run(delta)
	dash.run(delta)


func _burn(delta: float) -> void:
	var db := 0.0
	if not vehicle.engine_on:
		db = -120.0 * _dying - 6.0
	else:
		var caught := (_running - float(CRANK.get(vehicle.kind, 0.8))) / SETTLE
		db = -80.0 if caught <= 0.0 else lerpf(-24.0, 0.0, clampf(caught, 0.0, 1.0))
	# Híbrido rodando só no elétrico chega com giro zero: nada de marcha lenta.
	if vehicle.rpm < 200.0:
		db = -80.0
	motor.run(vehicle.rpm, vehicle.input.throttle, db, delta)


## Elétrico parado é mudo; o zumbido vem com a velocidade e com a força, para
## acelerar ou para regenerar.
func _hum(m: MotorSound, delta: float) -> void:
	var effort := maxf(vehicle.input.throttle, vehicle.regen)
	var db := -80.0 if not vehicle.engine_on else TyreSound.decades(vehicle.speed_kmh, 45.0, 24.0) + 6.0 * effort
	var turns := vehicle.rpm if is_electric() and vehicle.rpm > 100.0 else vehicle.speed_kmh * 90.0
	m.run(turns, effort, minf(db, 5.0), delta)


func _switched(on: bool) -> void:
	if on:
		_running = 0.0
		Sfx.near(&"painel_pronto" if is_electric() else START_SOUND.get(vehicle.kind, &"partida_pesado"))
	else:
		_dying = 0.0
		if not is_electric() and _stalled_frame != Engine.get_physics_frames():
			_quiet_stop.call_deferred()


## `stalled` pode vir antes ou depois de `engine_changed` no mesmo passo.
func _quiet_stop() -> void:
	if _stalled_frame != Engine.get_physics_frames():
		Sfx.near(&"motor_desliga")


func _stalled() -> void:
	_stalled_frame = Engine.get_physics_frames()
	Sfx.near(&"motor_morre")


func _shifted(_gear: int) -> void:
	if vehicle.transmission in [&"manual", &"semi"]:
		Sfx.near(&"marcha_moto" if vehicle.is_moto() else &"marcha_entra")
