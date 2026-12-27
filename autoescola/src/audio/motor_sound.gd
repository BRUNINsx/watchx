class_name MotorSound
extends RefCounted
## Voz de um motor. Há três giros gravados, cada um "solto" e "puxando"; os dois
## vizinhos do giro atual tocam juntos, afinados para o mesmo número de queimas
## por segundo, e o pedal decide a proporção entre solto e puxando.

## veículo -> [família, tom]. O tom muda o tamanho aparente, não o giro.
const BY_VEHICLE := {
	"hatch_manual": ["flex", 1.0], "compacto": ["flex", 1.06], "sedan_auto": ["quatro", 1.0], "perua": ["quatro", 0.97], "suv_hibrido": ["quatro", 0.94],
	"picape_diesel": ["diesel", 0.95], "furgao": ["diesel", 1.04], "esportivo": ["esportivo", 1.0],
	"moto_street": ["moto_leve", 1.0], "motoneta": ["moto_leve", 1.12], "moto_trail": ["moto_leve", 0.86], "moto_naked": ["moto_dupla", 1.0],
	"moto_custom": ["moto_dupla", 0.78], "moto_sport": ["moto_quatro", 1.0], "scooter": ["scooter", 1.0], "ciclomotor": ["scooter", 1.18],
	"caminhao_leve": ["caminhao", 1.18], "caminhao_toco": ["caminhao", 1.03], "caminhao_truck": ["caminhao", 0.97], "carreta": ["caminhao", 0.9],
	"micro_onibus": ["onibus", 1.2], "onibus_urbano": ["onibus", 1.0], "onibus_rodoviario": ["onibus", 0.92], "onibus_articulado": ["onibus", 0.95],
}
const BY_KIND := {"moto": "moto_leve", "truck": "caminhao", "articulated": "caminhao", "bus": "onibus"}

var family: String
var tone := 1.0
var pull := 0.0                          ## Pedal suavizado, 0..1.
var _loops: Array[SoundLoop] = []        ## [solto 0, puxa 0, solto 1, puxa 1, ...]
var _revs: Array


static func family_for(spec: Dictionary) -> Array:
	if spec.get("energy") == "eletrico":
		return ["eletrico", 0.75 if spec.get("kind") == "bus" else 1.0]
	if BY_VEHICLE.has(spec.get("id")):
		return BY_VEHICLE[spec.id]
	return [BY_KIND.get(spec.get("kind"), "diesel" if spec.get("energy") == "diesel" else "quatro"), 1.0]


func _init(parent: Node3D, which: Array, bus: StringName) -> void:
	family = which[0]
	tone = which[1]
	var id := StringName("motor_" + family)
	_revs = Sfx.bank.find(id).revs
	for i in _revs.size() * 2:
		_loops.append(SoundLoop.make(parent, id, bus, i))


## `db` é o nível já com tudo (partida, distância). Mais giro e mais pedal somam.
func run(rpm: float, pedal: float, db: float, delta: float) -> void:
	pull = move_toward(pull, clampf(pedal, 0.0, 1.0), delta * 7.0)
	# Posição do giro entre as gravações, em oitavas.
	var x := log(maxf(rpm, 80.0))
	var loud := db + 5.0 * pull + 7.0 * (clampf(rpm / float(_revs[-1]), 0.0, 1.2) - 1.0)
	for i in _revs.size():
		var here := log(float(_revs[i]))
		var share := 1.0
		if x < here and i > 0:
			share = 1.0 - (here - x) / (here - log(float(_revs[i - 1])))
		elif x > here and i < _revs.size() - 1:
			share = 1.0 - (x - here) / (log(float(_revs[i + 1])) - here)
		var pitch := tone * rpm / float(_revs[i])
		_loops[i * 2].aim(loud + _db(share * (1.0 - pull)), pitch, delta, 160.0)
		_loops[i * 2 + 1].aim(loud + _db(share * pull), pitch, delta, 160.0)


## Quais laços tocam agora (depuração e testes).
func sounding() -> int:
	return _loops.filter(func(l: SoundLoop) -> bool: return l.playing).size()


## Parte da energia -> dB.
static func _db(share: float) -> float:
	return -120.0 if share < 0.001 else 10.0 * log(minf(share, 1.0)) / log(10.0)
