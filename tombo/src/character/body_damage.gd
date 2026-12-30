class_name BodyDamage
extends RefCounted
## Dano por região, 0..1 (1 = fratura simulada). Depende da força do tranco, da
## direção (osso comprido quebra mais de lado que no eixo) e da resistência.

## região -> [tranco mínimo m/s, dano por (m/s acima)², peso no total]
const REGIONS := {
	"cabeca": [3.2, 0.022, 3.0], "pescoco": [4.2, 0.02, 2.5], "coluna": [4.6, 0.013, 2.5], "quadril": [5.0, 0.012, 1.5],
	"bracos": [3.6, 0.018, 0.8], "antebracos": [3.4, 0.02, 0.7], "maos": [3.6, 0.018, 0.4],
	"coxas": [5.0, 0.012, 1.2], "pernas": [4.2, 0.016, 1.0], "pes": [4.8, 0.014, 0.5],
}

var actor: Actor
var values: Dictionary = {}         # região -> 0..1
var fractures: Array[StringName] = []


func _init(a: Actor) -> void:
	actor = a


func hit(region: StringName, dv: float, along_bone: float) -> void:
	_apply(region, dv, along_bone)
	# O pescoço não tem corpo próprio: sofre o tranco da cabeça.
	if region == &"cabeca":
		_apply(&"pescoco", dv * 0.9, 0.5)


func _apply(region: StringName, dv: float, along: float) -> void:
	var spec: Array = REGIONS[String(region).trim_suffix("_e").trim_suffix("_d")]
	var over := dv - float(spec[0])
	if over <= 0.0:
		return
	var was: float = values.get(region, 0.0)
	if was >= 1.0:
		return
	var now := minf(was + over * over * float(spec[1]) * lerpf(1.25, 0.7, along), 1.0)
	values[region] = now
	var broke := now >= 1.0
	if broke:
		fractures.append(region)
	if actor.is_player:
		Events.body_damaged.emit(region, now, broke)


## Machuca direto, sem passar pela resistência do osso (soco). Não fratura.
func bruise(region: StringName, amount: float) -> void:
	values[region] = maxf(values.get(region, 0.0), minf(float(values.get(region, 0.0)) + amount, 0.9))
	if actor.is_player:
		Events.body_damaged.emit(region, values[region], false)


## Cura um pouco de tudo. Devolve true quando não sobra nada.
func mend(amount: float) -> bool:
	actor.fight.health = minf(actor.fight.health + amount, 1.0)
	for region: StringName in values.keys():
		values[region] = float(values[region]) - amount
		if values[region] < 1.0:
			fractures.erase(region)
		if values[region] <= 0.0:
			values.erase(region)
		if actor.is_player:
			Events.body_damaged.emit(region, values.get(region, 0.0), false)
	return values.is_empty()


func worst() -> float:
	var w := 0.0
	for region: StringName in values:
		w = maxf(w, values[region])
	return w


## 0..1 ponderado pela importância da região.
func total() -> float:
	var sum := 0.0
	var weight := 0.0
	for key: String in REGIONS:
		var w: float = REGIONS[key][2]
		var paired := key in ["bracos", "antebracos", "maos", "coxas", "pernas", "pes"]
		for region: String in ([key + "_e", key + "_d"] if paired else [key]):
			sum += float(values.get(StringName(region), 0.0)) * w
			weight += w
	return sum / weight


func heal() -> void:
	values.clear()
	fractures.clear()
	if actor.is_player:
		Events.body_damaged.emit(&"", 0.0, false)


## Perna quebrada manca: 1 = normal.
func leg_factor() -> float:
	var worst := 0.0
	for r: StringName in [&"coxas_e", &"coxas_d", &"pernas_e", &"pernas_d", &"pes_e", &"pes_d"]:
		worst = maxf(worst, values.get(r, 0.0))
	return lerpf(1.0, 0.75, worst)


func serialize() -> Dictionary:
	var out := {}
	for k: StringName in values:
		out[String(k)] = values[k]
	return out


func apply_state(state: Dictionary) -> void:
	values.clear()
	fractures.clear()
	for k: String in state:
		values[StringName(k)] = float(state[k])
		if float(state[k]) >= 1.0:
			fractures.append(StringName(k))
