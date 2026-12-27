extends Node
## Legislação como dado: infrações, pesos, limites e requisitos vêm de data/lei.
## Trocar uma regra é editar o JSON (ou baixar um pacote em user://lei). Nenhum
## outro arquivo do jogo guarda gravidade, ponto ou limite de aprovação.
## Fontes e datas: docs/LEGISLACAO.md.

const DIR := "res://data/lei/"
const OVERRIDE_DIR := "user://lei/"     ## Pacote atualizado substitui o do jogo.
const GRAVITY_NAMES := {"leve": "leve", "media": "média", "grave": "grave", "gravissima": "gravíssima"}

var _inf: Dictionary = {}
var _order: Array[String] = []
var _p: Dictionary = {}
var _rules_cache: Dictionary = {}


func _enter_tree() -> void:
	reload()


func reload() -> void:
	_inf.clear()
	_order.clear()
	_rules_cache.clear()
	for e: Dictionary in _read("infracoes.json", []):
		_inf[e.id] = e
		_order.append(e.id)
	_p = _read("perfis.json", {})


func _read(file: String, fallback: Variant) -> Variant:
	for dir: String in [OVERRIDE_DIR, DIR]:
		if FileAccess.file_exists(dir + file):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + file))
			if typeof(v) == typeof(fallback):
				return v
			push_error("Law: %s inválido" % (dir + file))
	return fallback


# --- Infrações --------------------------------------------------------------------

## {id, art, gravity, page, title, why, how, detected, fine_mult, cats}
func infraction(id: String) -> Dictionary:
	return _inf.get(id, {})


func infractions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _order:
		out.append(_inf[id])
	return out


func gravity_name(gravity: String) -> String:
	return GRAVITY_NAMES.get(gravity, gravity)


func fine(id: String) -> float:
	var e := infraction(id)
	return 0.0 if e.is_empty() else float(_p.fines[e.gravity]) * float(e.fine_mult)


func cnh_points(gravity: String) -> int:
	return int(_p.cnh_points[gravity])


# --- Perfis -----------------------------------------------------------------------

func states() -> Array:
	return _p.states


func state(id: String) -> Dictionary:
	for s: Dictionary in _p.states:
		if s.id == id:
			return s
	return _p.states[0]


func state_note(id: String) -> String:
	var s := state(id)
	return ("%s %s" % [s.get("note", ""), _p.status_text[s.status]]).strip_edges()


## Regras federais com o que o estado mudar por cima ("overrides" no perfil).
func rules(state_id := "BR") -> Dictionary:
	if not _rules_cache.has(state_id):
		_rules_cache[state_id] = _merged(_p.federal, state(state_id).get("overrides", {}))
	return _rules_cache[state_id]


func _merged(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k: String in over:
		out[k] = _merged(out[k], over[k]) if out.get(k) is Dictionary and over[k] is Dictionary else over[k]
	return out


func theory(state_id := "BR") -> Dictionary:
	return rules(state_id).theory


func practical(state_id := "BR") -> Dictionary:
	return rules(state_id).practical


func weight(gravity: String, state_id := "BR") -> int:
	return int(practical(state_id).weights[gravity])


func max_points(state_id := "BR") -> int:
	return int(practical(state_id).max_points)


func lesson_minutes(cat: String, state_id := "BR") -> int:
	return int(rules(state_id).lesson_minutes[cat])


func requirement(cat: String, state_id := "BR") -> Dictionary:
	return rules(state_id).requirements[cat]


## Taxa simulada da tentativa nº `attempt` (1 = primeira). A segunda é gratuita.
func attempt_fee(kind: String, attempt: int, state_id := "BR") -> int:
	var r: Dictionary = theory(state_id) if kind == "teorico" else practical(state_id)
	if attempt == 2 and r.free_second_try:
		return 0
	return int(_p.simulated_fees[kind])


func sources() -> Dictionary:
	return _p.sources


func version() -> String:
	return "%s (conferida em %s)" % [_p.version, _p.checked_on]


## Registro de uma infração cometida, pronto para somar e mostrar.
func record(id: String, note := "", state_id := "BR") -> Dictionary:
	var e := infraction(id)
	if e.is_empty():
		push_error("Law: infração desconhecida '%s'" % id)
		return {}
	return {"id": id, "art": e.art, "gravity": e.gravity, "weight": weight(e.gravity, state_id),
		"title": e.title, "why": e.why, "how": e.how, "note": note}


## {points, max, approved, blocked_by}: resultado de uma lista de registros.
func verdict(records: Array, state_id := "BR") -> Dictionary:
	var points := 0
	var elim: Array = practical(state_id).eliminatory
	var blocked := ""
	for r: Dictionary in records:
		points += int(r.weight)
		if r.id in elim or r.gravity in elim:
			blocked = r.id
	return {"points": points, "max": max_points(state_id), "blocked_by": blocked,
		"approved": points <= max_points(state_id) and blocked.is_empty()}
