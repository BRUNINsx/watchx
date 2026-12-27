class_name SpeechText
extends RefCounted
## Deixa o texto da legenda no jeito que o sintetizador lê bem em português:
## unidades por extenso, códigos de placa soletrados, siglas e sinais.

const UNITS := [
	["km/h", "quilômetro por hora", "quilômetros por hora"], ["m/s", "metro por segundo", "metros por segundo"],
	["km", "quilômetro", "quilômetros"], ["cm", "centímetro", "centímetros"], ["mm", "milímetro", "milímetros"], ["kg", "quilo", "quilos"],
	["cm³", "centímetro cúbico", "centímetros cúbicos"], ["m", "metro", "metros"], ["min", "minuto", "minutos"], ["s", "segundo", "segundos"],
	["h", "hora", "horas"], ["rpm", "rotação por minuto", "rotações por minuto"], ["%", "por cento", "por cento"],
]
## Palavra inteira -> como se fala.
const WORDS := {
	"CNH": "cê ene agá", "CTB": "cê tê bê", "CONTRAN": "Contrán", "SENATRAN": "Senatrán", "DETRAN": "Detrán", "Detran": "Detrán", "ACC": "á cê cê", "PPD": "pê pê dê",
	"PCD": "pê cê dê", "ABS": "á bê ésse", "CVT": "cê vê tê", "RPM": "giro", "art.": "artigo", "Art.": "Artigo", "nº": "número", "Av.": "Avenida", "R.": "Rua",
	"ex.": "exemplo", "x": "por", "ok": "oquei", "OK": "oquei",
}
const PLATE := {"R": "érre", "A": "á", "I": "í", "S": "ésse"}

static var _units: Array = []
static var _plate: RegEx
static var _thousand: RegEx
static var _spaces: RegEx


static func normalize(text: String) -> String:
	_prepare()
	var out := text.replace("\n", ". ").replace(".. ", ". ").replace("!. ", "! ").replace("?. ", "? ").replace(":. ", ": ").replace(" — ", ", ").replace("—", ", ").replace("–", ", ").replace("…", "...").replace("•", "")
	for mark in ["*", "_", "[b]", "[/b]", "[i]", "[/i]", "\"", "“", "”"]:
		out = out.replace(mark, "")
	# Placas: "R-1" vira "érre 1"; "A-32b" vira "á 32 b".
	for m in _backwards(_plate.search_all(out)):
		var tail := m.get_string(3)
		out = _swap(out, m, "%s %s%s" % [PLATE[m.get_string(1)], m.get_string(2), " " + tail if tail else ""])
	# 3.500 é três mil e quinhentos, não três ponto quinhentos.
	for m in _backwards(_thousand.search_all(out)):
		out = _swap(out, m, m.get_string().replace(".", ""))
	for u: Array in _units:
		for m in _backwards((u[0] as RegEx).search_all(out)):
			var n := m.get_string(1)
			out = _swap(out, m, "%s %s" % [n, u[1] if n == "1" else u[2]])
	var words := out.split(" ", false)
	for i in words.size():
		words[i] = _word(words[i])
	out = " ".join(words).replace("km/h", "quilômetros por hora")
	return _spaces.sub(out, "$1", true).strip_edges()


## Troca a palavra guardando a pontuação grudada nela.
static func _word(w: String) -> String:
	if WORDS.has(w):
		return WORDS[w]
	var core := w.rstrip(".,;:!?)")
	var bare := core.lstrip("(")
	if WORDS.has(bare):
		return core.substr(0, core.length() - bare.length()) + String(WORDS[bare]) + w.substr(core.length())
	return w


static func _swap(s: String, m: RegExMatch, by: String) -> String:
	return s.substr(0, m.get_start()) + by + s.substr(m.get_end())


static func _backwards(found: Array[RegExMatch]) -> Array[RegExMatch]:
	found.reverse()
	return found


static func _prepare() -> void:
	if _plate:
		return
	for u: Array in UNITS:
		var end := "" if u[0] == "%" else "(?![\\p{L}\\d³²/])"
		_units.append([RegEx.create_from_string("(\\d+(?:[.,]\\d+)?)\\s?" + String(u[0]) + end), u[1], u[2]])
	_plate = RegEx.create_from_string("\\b([RAIS])-(\\d+)([a-z]?)\\b")
	_thousand = RegEx.create_from_string("\\b\\d{1,3}(?:\\.\\d{3})+\\b")
	_spaces = RegEx.create_from_string("\\s+([,.;:!?])")
