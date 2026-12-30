class_name NpcVoice
extends RefCounted
## Escolhe a fala (data/npc_lines.json) e a hora de falar: não atropela a própria
## frase com coisa menos importante e não repete o que alguém acabou de dizer.

const RECENT := 14
## Mais longe da câmera do que isto ninguém lê.
const REACH := 32.0

static var _recent: Array[String] = []

var a: Actor
var persona: NpcPersona
var last_topic := ""

var _left := 0.0
var _prio := 0


func _init(actor: Actor, who: NpcPersona) -> void:
	a = actor
	persona = who


func tick(delta: float) -> void:
	_left -= delta


func is_free() -> bool:
	return _left <= 0.0


## Devolve true se falou. `prio` maior corta a frase atual. `other` troca {nome}.
func say(topic: String, prio := 1, chance := 1.0, other := "") -> bool:
	if (_left > 0.0 and prio <= _prio) or randf() > chance:
		return false
	var lines: Array = Catalog.get_def("npc_lines", topic).get("lines", [])
	if lines.is_empty():
		push_warning("NpcVoice: sem falas para '%s'" % topic)
		return false
	var fresh := lines.filter(func(l: String) -> bool: return not _recent.has(l) and (other != "" or not l.contains("{nome}")))
	if fresh.is_empty():
		fresh = lines.filter(func(l: String) -> bool: return other != "" or not l.contains("{nome}"))
	if fresh.is_empty():
		return false
	var line: String = fresh.pick_random()
	_recent.append(line)
	if _recent.size() > RECENT:
		_recent.pop_front()
	last_topic = topic
	speak(line.replace("{nome}", other), prio)
	return true


func speak(text: String, prio := 1) -> void:
	var seconds := 1.3 + text.length() * 0.05
	_left = seconds + 0.25
	_prio = prio
	var cam := a.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(a.global_position) < REACH * REACH:
		Events.said.emit(a, text, seconds)


func shout(sound: String, loud := 0.8) -> void:
	Sfx.play_3d(sound, a.focus_point(), loud, persona.pitch)
