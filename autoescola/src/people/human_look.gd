class_name HumanLook
extends RefCounted
## Aparência de uma pessoa: um dicionário simples, que também serve para salvar
## o aluno. Chaves ausentes ou desconhecidas caem no padrão.
##   age: adulto|idoso|crianca · skin, hair_color, top_color, bottom_color, shoes_color, hat_color: "#rrggbb"
##   hair, hat, face, top, bottom, shoes: ids de PARTS · height 0.9..1.1 · build 0.9..1.15 · helmet: bool

const DEFAULT := {
	"age": "adulto", "skin": "#b9774a", "hair": "cabelo_curto", "hair_color": "#3a2116", "hat": "sem_chapeu", "face": "sem_oculos",
	"top": "camiseta", "top_color": "#2f6fd6", "bottom": "calca", "bottom_color": "#3b5486", "shoes": "tenis", "shoes_color": "#e8e4da",
	"hat_color": "#1d2536", "height": 1.0, "build": 1.0, "helmet": false,
}
## slot -> id -> {name, mesh, body: pele que aparece}
const PARTS := {
	"hair": {
		"careca": {"name": "Careca", "mesh": ""},
		"cabelo_curto": {"name": "Curto", "mesh": "hair_curto"},
		"cabelo_cacheado": {"name": "Cacheado", "mesh": "hair_cacheado"},
		"cabelo_comprido": {"name": "Comprido", "mesh": "hair_comprido"},
		"cabelo_topete": {"name": "Topete", "mesh": "hair_topete"},
	},
	"hat": {
		"sem_chapeu": {"name": "Sem chapéu", "mesh": ""},
		"bone": {"name": "Boné", "mesh": "hat_bone"},
		"chapeu_palha": {"name": "Chapéu de palha", "mesh": "hat_palha"},
	},
	"face": {
		"sem_oculos": {"name": "Sem óculos", "mesh": ""},
		"oculos": {"name": "Óculos de grau", "mesh": "face_oculos"},
		"oculos_escuros": {"name": "Óculos escuros", "mesh": "face_escuros"},
	},
	"top": {
		"camiseta": {"name": "Camiseta", "mesh": "top_camiseta", "body": "pele_bracos"},
		"camisa": {"name": "Camisa listrada", "mesh": "top_camisa", "body": "pele_bracos"},
		"sueter": {"name": "Suéter", "mesh": "top_moletom", "body": "pele_maos"},
		"jaqueta": {"name": "Jaqueta", "mesh": "top_jaqueta", "body": "pele_maos"},
		"colete": {"name": "Colete", "mesh": "top_colete", "body": "pele_bracos"},
	},
	"bottom": {
		"calca": {"name": "Calça jeans", "mesh": "bottom_calca"},
		"bermuda": {"name": "Bermuda", "mesh": "bottom_bermuda", "body": "pele_pernas"},
		"moletom": {"name": "Calça de moletom", "mesh": "bottom_moletom"},
		"cargo": {"name": "Calça cargo", "mesh": "bottom_cargo"},
	},
	"shoes": {
		"tenis": {"name": "Tênis", "mesh": "shoes_tenis"},
		"bota": {"name": "Bota", "mesh": "shoes_bota"},
		"cano_alto": {"name": "Tênis cano alto", "mesh": "shoes_cano_alto"},
		"chinelo": {"name": "Chinelo", "mesh": "shoes_chinelo"},
	},
}
const SKINS: Array[String] = ["#f3c7a3", "#e5ab80", "#d2935f", "#b9774a", "#96592f", "#784423", "#573019", "#3f2413"]
const HAIR_COLORS: Array[String] = ["#14100e", "#241610", "#3a2116", "#6b3e20", "#a8662c", "#d9a441", "#8f3a1e"]
const GRAY_HAIR: Array[String] = ["#8f8f96", "#c9c8c4", "#6d6a68"]
const CLOTH_COLORS: Array[String] = ["#f4f1e8", "#23262e", "#2f6fd6", "#1f7a6d", "#c7402f", "#6b7f93", "#d98a2b", "#7a3f5e", "#8fa66b", "#d8b7a6", "#3d5a80", "#e9c46a"]
const PANTS_COLORS: Array[String] = ["#3b5486", "#23262e", "#8a7350", "#5d6470", "#2f4a3f", "#54433a"]
const SHOE_COLORS: Array[String] = ["#e8e4da", "#23262e", "#7a4a26", "#4a5a78", "#b5493a"]


static func full(look: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate()
	out.merge(look, true)
	for slot: String in PARTS:
		if not PARTS[slot].has(out[slot]):
			out[slot] = DEFAULT[slot]
	return out


## Malhas de PersonMesh para esta aparência.
static func meshes(look: Dictionary) -> PackedStringArray:
	var out := PackedStringArray(["rosto"])
	var hair: String = PARTS.hair[look.hair].mesh
	var hat: String = PARTS.hat[look.hat].mesh
	if look.helmet:
		hair = ""
		hat = "hat_moto"
	elif hat and hair:
		hair += "_chapeu"      # versão achatada que cabe dentro do chapéu
	var face: String = "" if look.helmet else String(PARTS.face[look.face].mesh)
	for m: String in [hair, hat, face, PARTS.top[look.top].mesh, PARTS.top[look.top].body,
			PARTS.bottom[look.bottom].mesh, PARTS.bottom[look.bottom].get("body", ""), PARTS.shoes[look.shoes].mesh]:
		if m:
			out.append(m)
	return out


## Aparência variada para quem passa na rua.
static func random(rng: RandomNumberGenerator, age := "adulto") -> Dictionary:
	var hot := rng.randf() < 0.55          # calor: camiseta e bermuda
	var out := {"age": age, "skin": _pick(rng, SKINS), "hair_color": _pick(rng, HAIR_COLORS)}
	out.hair = _pick(rng, ["cabelo_curto", "cabelo_curto", "cabelo_cacheado", "cabelo_comprido", "cabelo_comprido", "cabelo_topete", "careca"])
	out.top = _pick(rng, ["camiseta", "camiseta", "camisa"] if hot else ["camisa", "sueter", "jaqueta", "camiseta"])
	out.bottom = _pick(rng, ["bermuda", "calca", "cargo"] if hot else ["calca", "calca", "moletom", "cargo"])
	out.shoes = _pick(rng, ["tenis", "chinelo", "cano_alto"] if out.bottom == "bermuda" else ["tenis", "tenis", "bota", "cano_alto"])
	if rng.randf() < 0.18:
		out.hat = "bone" if rng.randf() < 0.8 else "chapeu_palha"
	if rng.randf() < 0.25:
		out.face = _pick(rng, ["oculos", "oculos_escuros"])
	if age == "idoso":
		out.hair_color = _pick(rng, GRAY_HAIR)
		out.hair = _pick(rng, ["cabelo_curto", "careca", "cabelo_curto", "cabelo_comprido"])
		out.top = _pick(rng, ["camisa", "sueter"])
		out.bottom = "calca"
		out.shoes = _pick(rng, ["tenis", "bota"])
		out.face = "oculos" if rng.randf() < 0.55 else "sem_oculos"
	elif age == "crianca":
		out.hair = _pick(rng, ["cabelo_curto", "cabelo_cacheado", "cabelo_comprido"])
		out.top = _pick(rng, ["camiseta", "camiseta", "sueter"])
		out.bottom = _pick(rng, ["bermuda", "moletom"])
		out.shoes = "tenis"
		out.erase("hat")
		out.erase("face")
	out.top_color = _pick(rng, CLOTH_COLORS)
	out.bottom_color = _pick(rng, PANTS_COLORS)
	out.shoes_color = _pick(rng, SHOE_COLORS)
	out.hat_color = _pick(rng, CLOTH_COLORS)
	out.height = snappedf(rng.randf_range(0.93, 1.06), 0.01)
	out.build = snappedf(rng.randf_range(0.92, 1.14), 0.01)
	return out


static func traffic_agent() -> Dictionary:
	return {"top": "colete", "top_color": "#d9e021", "bottom": "cargo", "bottom_color": "#1f2a44", "shoes": "bota", "shoes_color": "#17181c",
		"hat": "bone", "hat_color": "#1f2a44", "hair": "cabelo_curto", "hair_color": "#14100e"}


static func _pick(rng: RandomNumberGenerator, list: Array) -> String:
	return list[rng.randi() % list.size()]
