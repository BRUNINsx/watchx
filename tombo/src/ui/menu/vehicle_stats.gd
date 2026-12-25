class_name VehicleStats
extends RefCounted
## Barras da garagem e da loja: atributo de fábrica somado ao efeito das
## melhorias. É a mesma tabela de `mods` que a física usa, resumida em 0..1.

const KEYS := ["speed", "accel", "grip", "armor"]
const NAMES := {"speed": "Velocidade", "accel": "Aceleração", "grip": "Aderência", "armor": "Resistência"}


static func effective(def: Dictionary, upgrades: Dictionary) -> Dictionary:
	var m := mods(upgrades)
	var base: Dictionary = def.get("stats", {})
	var torque: float = m.get("engine_torque", 1.0)
	var mass: float = m.get("mass", 1.0)
	return {
		# Mais motor rende tudo na arrancada e só parte na velocidade final.
		"speed": _cap(base.get("speed", 0.0), lerpf(1.0, torque, 0.4)),
		"accel": _cap(base.get("accel", 0.0), torque / mass),
		"grip": _cap(base.get("grip", 0.0), float(m.get("grip", 1.0)) * lerpf(1.0, m.get("downforce", 1.0), 0.1)),
		"armor": _cap(base.get("armor", 0.0), m.get("armor", 1.0)),
	}


## Multiplicadores das melhorias instaladas (o nível já traz o valor total).
static func mods(upgrades: Dictionary) -> Dictionary:
	var out := {}
	for entry: Dictionary in Catalog.all("upgrades"):
		var tiers: Array = entry.get("tiers", [])
		var tier := mini(int(upgrades.get(entry.get("slot", ""), 0)), tiers.size())
		if tier > 0:
			var t: Dictionary = (tiers[tier - 1] as Dictionary).get("mods", {})
			for key: String in t:
				out[key] = float(out.get(key, 1.0)) * float(t[key])
	return out


static func _cap(base: Variant, factor: float) -> float:
	return clampf(float(base) * factor, 0.0, 1.0)


## Quatro barras. `reference` = atributos do veículo em uso, para comparar.
static func bars(parent: Control, def: Dictionary, upgrades: Dictionary, reference := {}, preview := {}) -> void:
	var now := effective(def, upgrades)
	var next: Dictionary = effective(def, preview) if not preview.is_empty() else now
	for key: String in KEYS:
		var bar := StatBar.new(NAMES[key])
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(bar)
		bar.show_value(now[key], float(next[key]) - float(now[key]), float(reference.get(key, -1.0)))
