class_name SoundLibrary
extends RefCounted
## Sons por id (data/sounds.json), com apelidos, variações e carregamento aos
## poucos para não travar a abertura do jogo.

var _defs: Dictionary = {}       # id ou apelido -> definição
var _streams: Dictionary = {}    # caminho -> AudioStream
var _last: Dictionary = {}       # id -> última variação tocada
var _played: Dictionary = {}     # id -> instante (ms) da última vez
var _queue: PackedStringArray = []
var _loops: Dictionary = {}      # caminhos que são laço
var _warned: Dictionary = {}


func _init() -> void:
	for def: Dictionary in Catalog.all("sounds"):
		_defs[def.id] = def
		for alias: String in def.get("aliases", []):
			_defs[alias] = def
		for path: String in def.files:
			_queue.append(path)
			if def.get("loop", false):
				_loops[path] = true


## Carrega alguns arquivos por chamada. Devolve se ainda falta.
func load_some(count: int) -> bool:
	for i in mini(count, _queue.size()):
		_stream(_queue[_queue.size() - 1])
		_queue.remove_at(_queue.size() - 1)
	return not _queue.is_empty()


func pending() -> int:
	return _queue.size()


func has(id: String) -> bool:
	return _defs.has(id)


## {} se não existir (avisa uma vez: id errado é erro de quem chama).
func get_def(id: String) -> Dictionary:
	if _defs.has(id):
		return _defs[id]
	if not _warned.has(id):
		_warned[id] = true
		push_warning("Sfx: som desconhecido '%s'" % id)
	return {}


## Respeita o intervalo mínimo entre dois iguais. Marca como tocado.
func take_turn(def: Dictionary) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_played.get(def.id, -100000)) < float(def.get("gap", 0.0)) * 1000.0:
		return false
	_played[def.id] = now
	return true


## Variação sorteada, nunca a mesma duas vezes seguidas.
func pick(def: Dictionary) -> AudioStream:
	var files: Array = def.files
	var i := 0
	if files.size() > 1:
		i = randi() % (files.size() - 1)
		if i >= int(_last.get(def.id, files.size())):
			i += 1
		_last[def.id] = i
	return _stream(files[i])


func stream_at(def: Dictionary, index: int) -> AudioStream:
	return _stream(def.files[clampi(index, 0, (def.files as Array).size() - 1)])


func pitch_for(def: Dictionary) -> float:
	var v := float(def.get("pitch_var", 0.0))
	return randf_range(1.0 - v, 1.0 + v)


func _stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = load(path)
	if s == null:
		push_error("Sfx: arquivo não carregou: %s" % path)
	_streams[path] = s
	_mark_loop(path, s)
	return s


## O laço é decidido pelo JSON, não pelo diálogo de importação.
func _mark_loop(path: String, s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = _loops.has(path)
