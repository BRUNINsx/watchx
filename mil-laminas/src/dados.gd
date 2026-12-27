extends Node
## Catálogo de armas e raridades (autoload Dados).

var RAR: Array = []
var ARMAS: Array = []
var POR_ID := {}
var PUNHO: Dictionary
var POOL: Array = []


func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/armas.json"))
	RAR = d.raridades; ARMAS = d.armas
	for r in RAR: POOL.append([])
	for i in ARMAS.size():
		var a: Dictionary = ARMAS[i]
		a.i = i; a.rar = int(a.rar); POR_ID[a.id] = a
		if i > 0: POOL[a.rar].append(a)
	PUNHO = ARMAS[0]


## Sorte multiplica de Épico para cima (no máximo 4x) e o excesso sai do Comum.
func chances(sorte := 1.0) -> Array:
	sorte = clampf(sorte, 1.0, 4.0)
	var p := []; var soma := 0.0; var base := 0.0
	for i in RAR.size():
		var v: float = RAR[i].p * (sorte if i >= 3 else 1.0)
		p.append(v); soma += v; base += RAR[i].p
	p[0] -= soma - base
	return p


func sortear(sorte := 1.0) -> Dictionary:
	var p := chances(sorte); var t := 0.0
	for v in p: t += v
	var x := (float(randi()) + float(randi()) / 4294967296.0) / 4294967296.0 * t
	# do mais raro para o mais comum, para não perder as chances minúsculas em arredondamento
	for r in range(p.size() - 1, 0, -1):
		if x < p[r]: return POOL[r].pick_random()
		x -= p[r]
	return POOL[0].pick_random()


func cor(a: Dictionary, variacao := false) -> Color:
	if variacao: return Color(a.skin.c2)
	if a.i == 0: return Color("fff2d8")
	return Color(a.c1) if Color(a.c1).get_luminance() > 0.3 else Color(a.c2)
