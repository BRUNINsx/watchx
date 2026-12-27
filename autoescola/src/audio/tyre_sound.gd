class_name TyreSound
extends RefCounted
## Pneu no piso, ar na lataria e metal no chão. Os níveis seguem a física do ruído:
## rolamento cresce uns 30 dB a cada dez vezes a velocidade, vento uns 60.

const FLOOR := {&"grass": &"piso_grama", &"dirt": &"piso_terra", &"sand": &"piso_terra", &"cobble": &"piso_pedra"}
const LOOSE: Array[StringName] = [&"piso_grama", &"piso_terra"]
const ROLL_REF := 14.0                   ## m/s em que o piso chega ao nível do catálogo.
const WIND_REF := 27.0

var vehicle: SimVehicle
var wind_db := 0.0                       ## Vidro, capacete e viseira entre o vento e o ouvido.
var _loops: Dictionary = {}
var _before: Array[StringName] = []


func _init(v: SimVehicle, parent: Node3D) -> void:
	vehicle = v
	for id: StringName in [&"piso_asfalto", &"piso_molhado", &"piso_terra", &"piso_grama", &"piso_pedra", &"pneu_chia", &"pneu_arrasta", &"vento_carro", &"metal_raspa"]:
		_loops[id] = SoundLoop.make(parent, id, &"Motor")


func run(delta: float) -> void:
	var speed := vehicle.linear_velocity.length()
	var standing := vehicle.global_basis.y.y > 0.45
	var part := {}
	var loose := 0.0
	var wheels := vehicle.surfaces.size()
	for s in vehicle.surfaces:
		var id: StringName = FLOOR.get(s, &"piso_asfalto")
		part[id] = part.get(id, 0.0) + 1.0 / wheels
		loose += 1.0 / wheels if id in LOOSE else 0.0
	var touching := standing and vehicle.wheels_on_ground > 0
	var roll := decades(speed, ROLL_REF, 30.0) if touching else -80.0
	var pitch := 0.8 + speed * 0.014
	var dry: float = part.get(&"piso_asfalto", 0.0)
	for id: StringName in [&"piso_terra", &"piso_grama", &"piso_pedra"]:
		_aim(id, roll + share_db(part.get(id, 0.0)), pitch, delta)
	_aim(&"piso_asfalto", roll + share_db(dry) - 5.0 * Climate.wet, pitch, delta)
	_aim(&"piso_molhado", roll + share_db(dry * Climate.wet) + 2.0, 0.85 + speed * 0.01, delta)
	# Escorregando: borracha canta no asfalto, arrasta na terra e quase cala na água.
	var slide := share_db(vehicle.tire_slip) * 1.6 if touching and speed > 0.8 else -80.0
	_aim(&"pneu_chia", slide + share_db(1.0 - loose) - 9.0 * Climate.wet, 0.88 + clampf(speed * 0.011, 0.0, 0.3), delta)
	_aim(&"pneu_arrasta", slide + share_db(loose), 0.85 + speed * 0.012, delta)
	_aim(&"vento_carro", decades(speed, WIND_REF, 60.0) + wind_db, 0.8 + speed * 0.012, delta)
	_aim(&"metal_raspa", -80.0 if standing else decades(speed, 7.0, 26.0), 0.8 + speed * 0.03, delta)
	_steps(speed)


func level_of(id: StringName) -> float:
	return (_loops[id] as SoundLoop).level


## Roda subindo a guia ou batendo na lombada.
func _steps(speed: float) -> void:
	var now := vehicle.surfaces
	if speed > 0.5 and _before.size() == now.size():
		for i in now.size():
			if now[i] == _before[i]:
				continue
			var db := minf(decades(speed, 8.0, 18.0), 0.0)
			if now[i] == &"sidewalk" or _before[i] == &"sidewalk":
				Sfx.near(&"guia_sobe", db)
			elif now[i] == &"bump":
				Sfx.near(&"lombada_passa", db)
	_before.assign(now)


func _aim(id: StringName, db: float, pitch: float, delta: float) -> void:
	(_loops[id] as SoundLoop).aim(minf(db, 3.0), pitch, delta)


static func share_db(k: float) -> float:
	return -120.0 if k < 0.001 else 10.0 * log(minf(k, 1.0)) / log(10.0)


static func decades(speed: float, reference: float, per_decade: float) -> float:
	return per_decade * log(maxf(speed, 0.05) / reference) / log(10.0)
