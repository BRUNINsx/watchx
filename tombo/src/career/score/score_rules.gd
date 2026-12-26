class_name ScoreRules
extends RefCounted
## Quanto vale cada batida e como ela se chama na tela. Só contas: quem guarda
## estado (combo, repetição) é o ScoreSystem.

const LABEL_BY_SPEED := [[25.0, "Perda total!"], [17.0, "Pancadão"], [10.0, "Batida"], [0.0, "Batidinha"]]

## Trecho do nome da região -> [rótulo, peso]. O primeiro que casar vence.
const BODY_LABELS := [
	[["head", "cabeca"], "Cabeçada", 1.6],
	[["neck", "pescoco"], "Torcicolo", 1.5],
	[["spine", "chest", "torso", "coluna", "peito"], "Costado", 1.3],
	[["hip", "pelvis", "quadril"], "De bunda", 1.2],
	[["hand", "mao"], "Mãozada", 0.8],
	[["arm", "braco"], "Cotovelada", 0.9],
	[["foot", "pes_"], "Dedinho!", 0.8],
	[["leg", "thigh", "shin", "perna", "coxa"], "Canelada", 0.9],
]

const PART_LABELS := [
	[["door", "porta"], "Tchau, porta"],
	[["wheel", "roda"], "Roda fujona"],
	[["hood", "capo"], "Voou o capô"],
	[["bumper", "choque"], "Sem para-choque"],
	[["trunk", "mala"], "Porta-malas aberto"],
	[["mirror", "retrovisor"], "Adeus, retrovisor"],
]


## Devolve {key, label, points} ou {} se a batida não vale nada.
static func from_impact(info: Impact) -> Dictionary:
	var v := info.speed
	match info.kind:
		Impact.Kind.VEHICLE:
			if v < 4.0:
				return {}
			var label := "Batidinha"
			for row: Array in LABEL_BY_SPEED:
				if v >= row[0]:
					label = row[1]
					break
			return _entry("veh", info, label, 12.0 * pow(v - 3.0, 1.35))
		Impact.Kind.BODY:
			if v < 3.0:
				return {}
			var found := _match(BODY_LABELS, String(info.tag))
			var weight: float = found[2] if found.size() > 2 else 1.0
			return _entry("body_" + String(info.tag), info, found[1] if found else "Ai!", 9.0 * pow(v - 2.0, 1.3) * weight)
		Impact.Kind.PROP:
			if v < 3.0:
				return {}
			return _entry("prop", info, "Esbarrão", 4.0 * (v - 2.0))
		Impact.Kind.PROP_BREAK:
			if info.tag == &"explosao":
				var car := is_instance_valid(info.source) and info.source is Vehicle
				return _entry("blast", info, "Carro explodiu!" if car else "Bum!", 800.0 if car else 260.0)
			return _entry("break", info, "Quebrou!", 90.0 + 4.0 * minf(v, 30.0))
		Impact.Kind.GLASS:
			return _entry("glass", info, "Vidraça", 70.0 + 3.0 * minf(v, 30.0))
		Impact.Kind.PART_LOST:
			var found := _match(PART_LABELS, String(info.tag))
			return _entry("part_" + String(info.tag), info, found[1] if found else "Perdeu peça", 160.0)
		Impact.Kind.LANDING:
			if v < 6.0:
				return {}
			return {"key": "land@" + cell(info.position, 6.0), "label": "Pouso pesado", "points": 8.0 * (v - 4.0)}
	return {}


## A chave identifica a fonte: os mesmos dois corpos batendo de novo valem cada
## vez menos. Sem o outro corpo (chão, parede), vale o quarteirão.
static func _entry(prefix: String, info: Impact, label: String, points: float) -> Dictionary:
	var a := info.source.get_instance_id() if is_instance_valid(info.source) else 0
	var b := cell(info.position, 12.0)
	if is_instance_valid(info.other):
		b = str(info.other.get_instance_id())
	return {"key": "%s:%d:%s" % [prefix, a, b], "label": label, "points": points}


static func cell(pos: Vector3, size: float) -> String:
	return "%d,%d,%d" % [floori(pos.x / size), floori(pos.y / size), floori(pos.z / size)]


static func _match(table: Array, tag: String) -> Array:
	var t := tag.to_lower()
	for row: Array in table:
		for word: String in row[0]:
			if t.contains(word):
				return row
	return []
