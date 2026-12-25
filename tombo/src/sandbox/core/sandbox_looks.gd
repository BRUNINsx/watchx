class_name SandboxLooks
extends RefCounted
## Voluntários do catálogo de pessoas: o próprio jogador e gente sorteada com
## as peças que existirem em data/cosmetics.json.

const PEOPLE := [
	{"id": "eu", "name": "Meu voluntário"},
	{"id": "sorteado", "name": "Sorteado"},
	{"id": "alto", "name": "Grandão"},
	{"id": "baixo", "name": "Baixinho"},
]
const SKINS := ["#f1c7a5", "#d9a27b", "#b57a50", "#8a5636", "#5d3a26"]
const CLOTHES := ["#ffc21a", "#35c2ff", "#ff4d3d", "#4fd17a", "#f4f1e8", "#7a5cff", "#2b303c", "#ff8f3d"]
const SLOTS := {"hair": "hair_color", "hat": "", "face": "", "top": "top_color", "bottom": "bottom_color", "shoes": "shoes_color"}


static func make(id: String) -> Dictionary:
	if id == "eu":
		return (Profile.data.look as Dictionary).duplicate(true)
	var look := {
		"skin": SKINS.pick_random(), "hair_color": ["#1d1a18", "#4a2f1d", "#8c5a2b", "#d8b25c", "#b8b8b8"].pick_random(),
		"height": randf_range(0.95, 1.05), "build": randf_range(0.95, 1.08),
	}
	if id == "alto":
		look["height"] = 1.1
		look["build"] = 1.15
	elif id == "baixo":
		look["height"] = 0.9
		look["build"] = 0.95
	for slot: String in SLOTS:
		var options := Catalog.all("cosmetics").filter(func(c: Dictionary) -> bool: return c.get("slot", "") == slot)
		if not options.is_empty():
			look[slot] = options.pick_random().id
		if SLOTS[slot] != "" and not look.has(SLOTS[slot]):
			look[SLOTS[slot]] = CLOTHES.pick_random()
	return look
