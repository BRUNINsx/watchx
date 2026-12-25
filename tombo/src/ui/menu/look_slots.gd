class_name LookSlots
extends RefCounted
## As partes da aparência (contrato `look`): nome, pictograma, cor ligada a cada
## peça e o enquadramento que mostra melhor.

## slot -> [nome, ícone, chave da cor, paleta, vista]
const SLOTS := {
	"skin": ["Pele", "pele", "skin", Swatches.SKIN, &"face"],
	"hair": ["Cabelo", "cabelo", "hair_color", Swatches.HAIR, &"face"],
	"face": ["Rosto", "rosto", "", [], &"face"],
	"hat": ["Cabeça", "chapeu", "", [], &"face"],
	"top": ["Tronco", "camisa", "top_color", Swatches.CLOTH, &"actor"],
	"bottom": ["Pernas", "calca", "bottom_color", Swatches.CLOTH, &"actor"],
	"shoes": ["Pés", "calcado", "shoes_color", Swatches.CLOTH, &"actor"],
	"body": ["Corpo", "corpo", "", [], &"actor"],
}


static func name_of(slot: String) -> String:
	return SLOTS[slot][0] if SLOTS.has(slot) else slot.capitalize()


static func icon_of(slot: String) -> String:
	return SLOTS[slot][1] if SLOTS.has(slot) else "personagem"


static func view_of(slot: String) -> StringName:
	return SLOTS[slot][4] if SLOTS.has(slot) else &"actor"


static func with_item(look: Dictionary, def: Dictionary) -> Dictionary:
	var out := look.duplicate(true)
	out[String(def.get("slot", ""))] = def.id
	return out


## Peças de um slot, com as gratuitas e as do jogador antes.
static func items(slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def: Dictionary in Catalog.all("cosmetics"):
		if def.get("slot", "") == slot:
			out.append(def)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("price", 0)) < int(b.get("price", 0)))
	return out
