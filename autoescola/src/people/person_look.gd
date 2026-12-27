class_name PersonLook
extends RefCounted
## Aparências sorteadas: idade, corpo, pele, cabelo e roupa de rua brasileira.

const BASE := {"age": "adulto", "tall": 1.0, "head": 1.0, "build": 1, "top": "camiseta", "bottom": "calca", "hair": "curto", "hat": "", "beard": false, "bag": "", "helmet": false,
	"skin": "#b98463", "hair_color": "#1a1210", "top_color": "#3f6f95", "legs_color": "#2b3346", "feet_color": "#2a2a2c"}
const SKINS := ["#f0cdb2", "#e2b592", "#cf9b76", "#b98463", "#9c6a4b", "#7d5138", "#5f3c2a", "#452b1f"]
const HAIRS := ["#120d0b", "#1d1411", "#2e1d14", "#4a2f1d", "#6e4a2a", "#a47c4a"]
const GREYS := ["#d9d7d3", "#b5b2ad", "#8d8a86"]
const TOPS := ["#f1efe9", "#22252b", "#7d1f28", "#2d5d8c", "#e3b341", "#3f7a55", "#8a8f98", "#d77a5a", "#5a4a86", "#c9d6df", "#b8436b", "#33475b"]
const BOTTOMS := ["#24304a", "#3a4d6b", "#1d1e22", "#6b6455", "#8b8d90", "#4a3b31"]
const SHOES := ["#1e1e20", "#efeeea", "#5b3a26", "#7a7d82", "#a3313a"]


## `age`: "adulto", "idoso", "crianca" ou "" para sortear.
static func pick(rng: RandomNumberGenerator, age := "") -> Dictionary:
	if age == "":
		var r := rng.randf()
		age = "crianca" if r < 0.12 else ("idoso" if r < 0.30 else "adulto")
	var out := BASE.duplicate()
	var woman := rng.randf() < 0.5
	out.age = age
	out.build = [0, 1, 1, 1, 2][rng.randi() % 5]
	out.tall = rng.randf_range(0.90, 0.98) if woman else rng.randf_range(0.96, 1.07)
	out.skin = _any(rng, SKINS)
	out.hair_color = _any(rng, HAIRS)
	out.top_color = _any(rng, TOPS)
	out.legs_color = _any(rng, BOTTOMS)
	out.feet_color = _any(rng, SHOES)
	out.hair = _any(rng, ["longo", "coque", "rabo", "crespo", "longo"] if woman else ["curto", "curto", "crespo", "careca"])
	out.top = _any(rng, ["camiseta", "camiseta", "camisa", "regata", "jaqueta"] if woman else ["camiseta", "camiseta", "camisa", "jaqueta"])
	out.bottom = _any(rng, ["calca", "calca", "saia", "bermuda"] if woman else ["calca", "calca", "bermuda"])
	out.beard = not woman and age != "crianca" and rng.randf() < 0.35
	if rng.randf() < 0.12:
		out.hat = "bone"
	if age == "idoso":
		out.hair_color = _any(rng, GREYS)
		out.tall -= 0.03
		out.bottom = "calca" if out.bottom == "bermuda" else out.bottom
	elif age == "crianca":
		out.tall = rng.randf_range(0.66, 0.80)
		out.head = 1.0 + (1.0 - out.tall) * 0.75
		out.build = rng.randi() % 2
		out.hair = "curto" if out.hair == "careca" else out.hair
		out.bag = "mochila" if rng.randf() < 0.7 else ""
	elif rng.randf() < 0.15:
		out.bag = "mochila"
	return out


## Agente de trânsito: camisa clara, colete refletivo e boné.
static func agent() -> Dictionary:
	var out := BASE.duplicate()
	out.merge({"top": "colete", "top_color": "#c9d3da", "legs_color": "#1c2433", "hat": "agente", "feet_color": "#17171a"}, true)
	return out


static func _any(rng: RandomNumberGenerator, from: Array) -> Variant:
	return from[rng.randi() % from.size()]
