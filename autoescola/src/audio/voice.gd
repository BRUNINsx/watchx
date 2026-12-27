extends Node
## Fala do instrutor e do examinador pela voz do próprio aparelho, em português
## do Brasil, sem internet. Contrato: `speak(quem, texto)`, `stop()`,
## `available()`, `is_speaking()`. Sem voz em português instalada, fica a legenda.

## Aviso que não pode esperar: interrompe a fala em curso.
const URGENT := ["pare", "freie", "freia", "cuidado", "atenção", "reduza", "devagar", "olha", "olhe", "segure"]
## Fala na fila há mais tempo que isto (ms) já não vale: o carro andou.
const STALE_MS := 6000
const QUEUE_MAX := 3
const RETRY_EVERY := 2.0
## Tom e ritmo por quem fala; separa os papéis até com uma voz só no aparelho.
const TONE := {&"instrutor": [1.0, 1.05], &"examinador": [0.86, 1.0], &"agente": [0.92, 1.05], &"sistema": [1.08, 1.05]}

## Troca nos testes; no jogo é o DisplayServer.
var engine: RefCounted = DeviceTts.new()
var _voices: PackedStringArray = []       ## Vozes pt, as do Brasil primeiro.
var _queue: Array[Dictionary] = []        ## {who, text, at, urgent}
var _current := {}
var _next_id := 1
var _retry := 0.0


func _ready() -> void:
	# Pausar o jogo pausa a fala junto.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	engine.connect_events(_on_done)
	Settings.changed.connect(func(key: String) -> void:
		if key in ["audio/tts", "audio/voice", "audio/master"] and not _wanted():
			stop())


## `urgent` corta o que está sendo dito. Sem ele, o próprio texto decide: ordem
## curta como "Pare!" ou "Cuidado com o pedestre" passa na frente.
func speak(who: StringName, text: String, urgent := false) -> void:
	if text.strip_edges().is_empty() or not _wanted() or not available():
		return
	urgent = urgent or is_urgent(text)
	if urgent:
		_queue.clear()
		if not _current.is_empty() and not _current.urgent:
			_cut()
	elif not _current.is_empty() and _current.text == text:
		return
	# Fila curta: sai a mais antiga que não seja urgente.
	while _queue.size() >= QUEUE_MAX:
		_queue.pop_front()
	_queue.append({"who": who, "text": text, "at": Time.get_ticks_msec(), "urgent": urgent})
	_advance()


func stop() -> void:
	_queue.clear()
	_cut()


## Há voz em português neste aparelho (e o recurso está ligado no projeto)?
func available() -> bool:
	if _voices.is_empty() and engine.enabled():
		_voices = rank_voices(engine.voices())
	return not _voices.is_empty()


func is_speaking() -> bool:
	return not _current.is_empty()


## Voz escolhida para cada papel: a primeira é a do instrutor, a segunda, se
## existir, é a do examinador.
func voice_for(who: StringName) -> String:
	if _voices.is_empty():
		return ""
	return _voices[1] if who in [&"examinador", &"agente"] and _voices.size() > 1 else _voices[0]


static func is_urgent(text: String) -> bool:
	var first := text.strip_edges().get_slice(" ", 0).to_lower().rstrip("!,.:;")
	return first in URGENT and text.length() < 90


## Só português, Brasil antes de Portugal; voz local antes da que usa a rede.
static func rank_voices(list: Array) -> PackedStringArray:
	var scored: Array = []
	for v: Dictionary in list:
		var lang := String(v.get("language", "")).replace("-", "_").to_lower()
		if not lang.begins_with("pt") and not lang.begins_with("por"):
			continue
		var id := String(v.get("id", ""))
		var score := 0 if lang.contains("br") else 10
		var tag := (id + String(v.get("name", ""))).to_lower()
		if tag.contains("network"):
			score += 5
		# "language" é só um atalho para uma das outras vozes.
		if tag.contains("language"):
			score += 2
		scored.append([score, scored.size(), id])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	# Com voz do Brasil instalada, a de Portugal fica fora.
	var out := PackedStringArray()
	for s: Array in scored:
		if s[0] < 10 or scored[0][0] >= 10:
			out.append(s[2])
	return out


func _process(delta: float) -> void:
	if _current.is_empty():
		return
	# Alguns aparelhos perdem o aviso de fim: confere de tempo em tempo.
	_retry += delta
	if _retry > RETRY_EVERY:
		_retry = 0.0
		if not engine.speaking():
			_on_done(_current.id)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			if is_speaking():
				engine.pause()
		NOTIFICATION_UNPAUSED:
			if is_speaking():
				engine.resume()
		NOTIFICATION_APPLICATION_PAUSED:
			stop()


func _wanted() -> bool:
	return bool(Settings.get_value("audio/tts")) and _volume() > 0


## O sintetizador toca fora dos barramentos do jogo: o volume geral entra aqui.
func _volume() -> int:
	return roundi(100.0 * float(Settings.get_value("audio/voice")) * float(Settings.get_value("audio/master")))


func _advance() -> void:
	if not _current.is_empty():
		return
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		if Time.get_ticks_msec() - int(item.at) > STALE_MS:
			continue
		item.id = _next_id
		_next_id += 1
		_current = item
		_retry = 0.0
		var tone: Array = TONE.get(item.who, TONE[&"instrutor"])
		engine.say(SpeechText.normalize(item.text), voice_for(item.who), _volume(), tone[0], tone[1], item.id)
		return


func _cut() -> void:
	if not _current.is_empty():
		_current = {}
		engine.stop()


func _on_done(id: int) -> void:
	# Aviso atrasado de uma fala já cortada não mexe na atual.
	if not _current.is_empty() and id == _current.id:
		_current = {}
		_advance()
