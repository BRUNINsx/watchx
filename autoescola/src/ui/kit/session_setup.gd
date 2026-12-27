class_name SessionSetup
extends RefCounted
## Monta o pedido de sessão (`Game.start_session`) para cada modo e lê dos mapas
## só o que as telas mostram: percursos e pontos de partida.

const EXAM_MAP := "cidade"
const EXAM_TRAFFIC := 0.5
const EXAM_PEDS := 0.5
## Clima do dia no exame, com repetição como peso. Fixo por dia do calendário: sair e voltar não troca.
const DAY_CLIMATES := ["dia", "dia", "dia", "dia", "dia", "entardecer", "amanhecer", "chuva", "neblina"]

static var _maps := {}


static func map_info(map: String) -> Dictionary:
	if not _maps.has(map):
		var out := {"routes": [], "spots": []}
		var path := "res://data/maps/%s.json" % map
		if FileAccess.file_exists(path):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				out.routes = d.get("routes", [])
				out.spots = (d.get("spots", {}) as Dictionary).keys()
				_maps[map] = out
		return out
	return _maps[map]


static func has_map(map: String) -> bool:
	return FileAccess.file_exists("res://data/maps/%s.json" % map)


static func routes_for(cat: String) -> Array:
	return map_info(EXAM_MAP).routes.filter(func(r: Dictionary) -> bool: return cat in r.get("cats", []))


static func climate_of_day(day: int) -> String:
	return DAY_CLIMATES[posmod(hash("clima%d" % day), DAY_CLIMATES.size())]


static func lesson_vehicles(cat: String, lesson: Dictionary) -> Array:
	var all: Array = lesson.get("vehicles", [])
	if all.is_empty() and lesson.has("vehicle"):
		all = [lesson.vehicle]
	var fits := all.filter(func(v: String) -> bool: return Catalog.get_def("vehicles", v).get("cat", "") == cat)
	if fits.is_empty():
		fits = all
	return fits if not fits.is_empty() else Catalog.get_def("categories", cat).exam_vehicles


static func lesson(cat: String, l: Dictionary, vehicle: String) -> Dictionary:
	var cfg := {"kind": "aula", "cat": cat, "lesson": l.id, "vehicle": vehicle, "map": l.get("map", "pista")}
	for k: String in ["spot", "climate", "traffic", "peds"]:
		if l.has(k):
			cfg[k] = l[k]
	return cfg


static func practice(kind: String, cat: String, vehicle: String, route: String, climate: String) -> Dictionary:
	return {"kind": kind, "cat": cat, "vehicle": vehicle, "map": EXAM_MAP, "route": route, "climate": climate, "traffic": EXAM_TRAFFIC, "peds": EXAM_PEDS}


## O último veículo usado na categoria, para já vir escolhido.
static func last_vehicle(cat: String) -> String:
	for h: Dictionary in Student.d.history:
		if h.get("cat", "") == cat and h.has("vehicle"):
			return h.vehicle
	return ""
