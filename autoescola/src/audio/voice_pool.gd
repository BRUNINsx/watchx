class_name VoicePool
extends Node3D
## Vozes 3D reaproveitadas. Cheio, rouba a voz menos importante (prioridade,
## depois a que já tocou mais). Nunca cria nó durante a partida.

const UNIT_SIZE := 9.0

var _voices: Array[AudioStreamPlayer3D] = []
var _priority: PackedInt32Array = []
var _started: PackedInt64Array = []


func setup(count: int) -> void:
	for i in count:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = UNIT_SIZE
		p.attenuation_filter_cutoff_hz = 6500.0
		p.attenuation_filter_db = -20.0
		add_child(p)
		_voices.append(p)
	_priority.resize(count)
	_started.resize(count)


func size() -> int:
	return _voices.size()


func active_count() -> int:
	var n := 0
	for v: AudioStreamPlayer3D in _voices:
		if v.playing:
			n += 1
	return n


## Devolve null se todas as vozes tocam algo mais importante.
func play(stream: AudioStream, pos: Vector3, db: float, pitch: float, bus: StringName, reach: float, priority: int) -> AudioStreamPlayer3D:
	var i := _find(priority)
	if i < 0 or stream == null:
		return null
	var p := _voices[i]
	p.stop()
	p.stream = stream
	p.global_position = pos
	p.volume_db = db
	# Perto do ouvido a atenuação viraria ganho: o teto é o volume pedido.
	p.max_db = clampf(db, -24.0, 6.0)
	p.pitch_scale = clampf(pitch, 0.05, 4.0)
	p.bus = bus
	p.max_distance = reach
	p.play()
	_priority[i] = priority
	_started[i] = Time.get_ticks_msec()
	return p


func stop_all() -> void:
	for v: AudioStreamPlayer3D in _voices:
		v.stop()


func _find(priority: int) -> int:
	var worst := -1
	for i in _voices.size():
		if not _voices[i].playing:
			return i
		if worst < 0 or _priority[i] < _priority[worst] or (_priority[i] == _priority[worst] and _started[i] < _started[worst]):
			worst = i
	return worst if worst >= 0 and _priority[worst] <= priority else -1
