class_name Powertrain
extends RefCounted
## Base da transmissão. `solve` recebe como as rodas motrizes responderiam (giro
## `a` sem motor e ganho `b` por N·m) e devolve o torque total no eixo. Assim
## embreagem e motor fecham no mesmo passo, sem oscilar.

signal stalled()
signal gear_changed(gear: int)
signal gear_grind()

var engine: EngineUnit            ## null no elétrico.
var gears := PackedFloat32Array()
var reverse := 3.5
var final_ratio := 4.0
var gear := 0
var selector := &"D"
var on := false
var regen := 0.0
var creeps := false               ## Tem alavanca P-R-N-D e anda sozinho em D.
var top_speed := 0.0              ## m/s; 0 = sem limitador.
var fuel_j := 1.6e9               ## Energia do tanque (J).
var level := 1.0
var battery := 1.0
var _cut := 0.0                   ## Tempo sem torque (troca de marcha).


func setup(p: Dictionary, energy: StringName) -> void:
	for g: Variant in p.get("gears", []):
		gears.append(float(g))
	final_ratio = p.get("final", 4.0)
	reverse = p.get("reverse", 3.5)
	top_speed = float(p.get("top_kmh", 0.0)) / 3.6
	fuel_j = float(p.get("tank", 50.0)) * (35.8e6 if energy == &"diesel" else 27.0e6)
	if p.has("torque_curve"):
		engine = EngineUnit.new()
		engine.setup(p, energy)


func ratio() -> float:
	if gear == 0 or gears.is_empty():
		return 0.0
	return -reverse * final_ratio if gear < 0 else gears[gear - 1] * final_ratio


func start() -> bool:
	if level <= 0.0:
		return false
	on = true
	if engine:
		engine.start()
	return true


func stop() -> void:
	on = false
	if engine:
		engine.stop()


func rpm() -> float:
	return engine.omega * EngineUnit.RPM if engine else 0.0


func shift_to(_g: int, _clutch: float, _speed: float) -> bool:
	return false


## Alavanca P-R-N-D. Só sai de P ligado e com o freio pisado; P, R e D não
## entram com o veículo andando para o lado errado.
func set_selector(s: StringName, brake: float, speed: float) -> bool:
	if s == selector:
		return true
	if not creeps or s not in [&"P", &"R", &"N", &"D"]:
		return false
	if selector == &"P" and (brake < 0.15 or not on):
		return false
	if s == &"P" and absf(speed) > 0.8 or s == &"R" and speed > 1.0 or s == &"D" and speed < -1.0:
		return false
	selector = s
	_cut = 0.15
	_set_gear(-1 if s == &"R" else (1 if s == &"D" else 0))
	return true


func solve(_a: float, _b: float, _spin: float, _throttle: float, _brake: float, _clutch: float, _speed: float, _dt: float) -> float:
	return 0.0


## Trava de estacionamento (P) nas rodas motrizes.
func parked() -> bool:
	return creeps and selector == &"P"


## Maior torque no eixo motriz agora, com acelerador no fundo (o piloto usa).
func max_axle_torque(_spin: float) -> float:
	return 0.0


## Freio-motor no eixo com o acelerador solto (positivo).
func drag_axle_torque(_spin: float) -> float:
	return 0.0


## Torque com que ele anda sozinho em D ou R, pé fora de tudo (positivo).
func creep_axle_torque(_spin: float) -> float:
	return 0.0


## 1 = potência livre, 0 = no limitador de velocidade.
func _limit(speed: float) -> float:
	return clampf((top_speed - absf(speed)) / 0.6 + 0.5, 0.0, 1.0) if top_speed > 0.0 else 1.0


func _burn(dt: float) -> void:
	# Rendimento médio de 30% e o que se gasta para girar em vazio.
	level = maxf(level - (engine.power / 0.3 + engine.friction(engine.omega) * engine.omega) * dt / fuel_j, 0.0)
	if level <= 0.0:
		stop()


func _set_gear(g: int) -> void:
	if g != gear:
		gear = g
		gear_changed.emit(g)
