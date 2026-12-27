class_name EngineVoice
extends RefCounted
## Motor de uma família: quatro faixas de giro cruzadas, cada uma com e sem carga
## (art/audio/engines.py). A faixa toca no tom do giro real, então a ordem do
## motor (quantos cilindros) fica certa do começo ao fim da escala.

const FAMILY := {
	"hatch_manual": [&"motor_flex", 1.0], "compacto": [&"motor_flex", 1.05], "sedan_auto": [&"motor_quatro", 1.0], "perua": [&"motor_quatro", 1.0],
	"suv_hibrido": [&"motor_quatro", 0.96], "picape_diesel": [&"motor_diesel", 0.96], "furgao": [&"motor_diesel", 1.04], "esportivo": [&"motor_esportivo", 1.0],
	"moto_street": [&"motor_moto160", 1.0], "motoneta": [&"motor_moto160", 1.10], "moto_trail": [&"motor_moto160", 0.88],
	"moto_naked": [&"motor_bicilindrica", 1.0], "moto_custom": [&"motor_bicilindrica", 0.80], "moto_sport": [&"motor_moto4", 1.0],
	"scooter": [&"motor_scooter", 1.0], "ciclomotor": [&"motor_scooter", 1.16],
	"caminhao_leve": [&"motor_caminhao", 1.16], "caminhao_toco": [&"motor_caminhao", 1.04], "caminhao_truck": [&"motor_caminhao", 0.98], "carreta": [&"motor_caminhao", 0.92],
	"micro_onibus": [&"motor_onibus", 1.18], "onibus_urbano": [&"motor_onibus", 1.0], "onibus_rodoviario": [&"motor_onibus", 0.94], "onibus_articulado": [&"motor_onibus", 0.96],
}
const ELECTRIC := &"motor_eletrico"

var family := &"motor_flex"
var tune := 1.0
var rpm := 0.0
var load := 0.0
var _bands: Array[LoopVoice] = []       # [lenta, sem1, com1, sem2, com2, sem3, com3]
var _gains := PackedFloat32Array()
var _rpms: Array = []
var _redline := 6000.0


## Família e afinação pela ficha do veículo (modelo novo cai no tipo e na energia).
static func family_of(spec: Dictionary) -> Array:
	if spec.get("energy", "") == "eletrico":
		return [ELECTRIC, 0.8 if spec.get("kind", "car") == "bus" else 1.0]
	var id := String(spec.get("id", ""))
	if FAMILY.has(id):
		return FAMILY[id]
	match String(spec.get("kind", "car")):
		"moto": return [&"motor_moto160", 1.0]
		"truck", "articulated": return [&"motor_caminhao", 1.0]
		"bus": return [&"motor_onibus", 1.0]
	return [&"motor_diesel" if spec.get("energy", "") == "diesel" else &"motor_quatro", 1.0]


func _init(parent: Node3D, sound: StringName, pitch: float, bus: StringName) -> void:
	family = sound
	tune = pitch
	var def: Dictionary = Sfx.library.get_def(String(sound))
	_rpms = def.rpms
	_redline = float(def.redline)
	for i in (def.files as Array).size():
		_bands.append(LoopVoice.new(parent, sound, bus, true, i))
	_gains.resize(_bands.size())


## `volume` 0..1 já conta partida e morte; `accel` é o pedal (0..1).
func update(target_rpm: float, accel: float, volume: float, delta: float) -> void:
	rpm = lerpf(rpm, target_rpm, 1.0 - exp(-delta * 22.0))
	load = lerpf(load, clampf(accel, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	_gains.fill(0.0)
	# Entre duas faixas vizinhas, cruzamento de energia igual.
	var top := _rpms.size() - 1
	var low := 0
	while low < top - 1 and rpm >= float(_rpms[low + 1]):
		low += 1
	var t := clampf(inverse_lerp(float(_rpms[low]), float(_rpms[low + 1]), rpm), 0.0, 1.0)
	_mix_band(low, cos(t * PI * 0.5))
	_mix_band(low + 1, sin(t * PI * 0.5))
	var loud := volume * (0.42 + 0.26 * load + 0.32 * clampf(rpm / _redline, 0.0, 1.1))
	for i in _bands.size():
		@warning_ignore("integer_division")
		_bands[i].apply(_gains[i] * loud, tune * maxf(rpm, 60.0) / float(_rpms[(i + 1) / 2]))


func stop() -> void:
	rpm = 0.0
	load = 0.0
	for b in _bands:
		b.stop()


## A faixa 0 só tem um laço; as outras têm par sem carga / com carga.
func _mix_band(band: int, gain: float) -> void:
	if band == 0:
		_gains[0] = gain
	else:
		_gains[band * 2 - 1] = gain * cos(load * PI * 0.5)
		_gains[band * 2] = gain * sin(load * PI * 0.5)
