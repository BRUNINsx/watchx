class_name NpcPersona
extends RefCounted
## Jeito de ser de um boneco. Sai inteiro de um número, então salvar o número
## basta para a mesma pessoa voltar.

const NAMES := ["Zé", "Bia", "Tonho", "Lena", "Caju", "Duda", "Neco", "Rita", "Beto", "Jô", "Nando", "Cida", "Tuca",
	"Dalva", "Guto", "Iara", "Tico", "Marli", "Chico", "Lia", "Juca", "Nina", "Beco", "Sol"]

var id := 0
var name := ""
## Tudo de 0 a 1.
var courage := 0.5             # encara ou foge
var temper := 0.5              # pavio curto
var humor := 0.5               # ri, dança, brinca
var heart := 0.5               # ajuda os outros
var pitch := 1.0               # voz


static func from_id(n: int) -> NpcPersona:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var p := NpcPersona.new()
	p.id = n
	p.name = NAMES[rng.randi() % NAMES.size()]
	p.courage = rng.randf()
	p.temper = rng.randf()
	p.humor = rng.randf()
	p.heart = rng.randf()
	p.pitch = rng.randf_range(0.85, 1.22)
	return p


## Uma palavra para o painel do Sandbox: o traço que mais aparece.
func trait_name() -> String:
	var traits := {
		"valente": courage, "medroso": 1.0 - courage, "esquentado": temper, "brincalhão": humor, "prestativo": heart,
	}
	var best := ""
	for t: String in traits:
		if best.is_empty() or traits[t] > traits[best]:
			best = t
	return best
