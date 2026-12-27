class_name SoundBank
extends RefCounted
## Tabela de sons (data/sounds.json) pronta para tocar. Os arquivos entram pela
## carga em segundo plano do motor; quem pedir antes da hora espera só aquele.

class Sound:
	extends RefCounted
	var id: String
	var kind: String            ## motor | laco | fundo | mundo | perto | ui
	var db: float
	var radius: float
	var detune: float           ## Sorteio de tom, em semitons para cada lado.
	var weight: int             ## Quem é mais importante fica com a voz.
	var spacing_ms: int
	var revs: Array             ## Só motor: giro em que cada par foi gravado.
	var files: PackedStringArray
	var streams: Array[AudioStream] = []
	var next_ms := 0
	var turn := 0

	## A volta dos laços é propriedade do tipo, não do diálogo de importação.
	func stream(i: int) -> AudioStream:
		if streams[i] == null:
			streams[i] = ResourceLoader.load_threaded_get(files[i]) if ResourceLoader.load_threaded_get_status(files[i]) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(files[i])
			if streams[i] is AudioStreamOggVorbis:
				streams[i].loop = kind in ["motor", "laco", "fundo"]
		return streams[i]

	## Passa pelas variações em rodízio, pulando uma de vez em quando.
	func any() -> AudioStream:
		turn += 1 + randi() % maxi(files.size() - 1, 1)
		return stream(turn % files.size())

	func pitch() -> float:
		return 2.0 ** (randf_range(-detune, detune) / 12.0)

	## Dois iguais colados viram um borrão: o segundo é ignorado.
	func ready_to_play() -> bool:
		var t := Time.get_ticks_msec()
		if t < next_ms:
			return false
		next_ms = t + spacing_ms
		return true


var by_name: Dictionary = {}
var _unknown: Dictionary = {}


func _init(rows: Array) -> void:
	for row: Dictionary in rows:
		var s := Sound.new()
		s.id = row.id
		s.kind = row.tipo
		s.db = row.db
		s.radius = row.get("raio", 0.0)
		s.detune = row.get("varia", 0.0)
		s.weight = row.get("peso", 1)
		s.spacing_ms = roundi(1000.0 * float(row.get("espera", 0.0)))
		s.revs = row.get("giros", [])
		s.files = PackedStringArray(row.files)
		s.streams.resize(s.files.size())
		by_name[s.id] = s
		for other: String in row.get("nomes", []):
			by_name[other] = s


## Pede ao motor todos os arquivos dos tipos dados, sem esperar.
func prefetch(kinds: Array) -> void:
	for n: String in by_name:
		var s: Sound = by_name[n]
		if n == s.id and s.kind in kinds:
			for i in s.files.size():
				if s.streams[i] == null:
					ResourceLoader.load_threaded_request(s.files[i])


## null para nome errado, com um aviso só por nome.
func find(sound: StringName) -> Sound:
	var s: Sound = by_name.get(String(sound))
	if s == null and not _unknown.has(sound):
		_unknown[sound] = true
		push_warning("Som desconhecido: %s" % sound)
	return s
