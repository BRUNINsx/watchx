class_name MusicPlayer
extends Node
## Duas trilhas (música e ambiente) com troca suave.

const FADE := 0.9
const SILENT := -45.0

var current := ""

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _tween: Tween


func setup(bus: StringName) -> void:
	_a = _make(bus)
	_b = _make(bus)


## "" para a música.
func play(id: String, stream: AudioStream, volume: float) -> void:
	if id == current:
		return
	current = id
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	var old := _a
	_a = _b
	_b = old
	if old.playing:
		_tween.tween_property(old, "volume_db", SILENT, FADE)
	if stream:
		_a.stream = stream
		_a.volume_db = SILENT
		_a.play()
		_tween.tween_property(_a, "volume_db", linear_to_db(volume), FADE * 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	else:
		_a.stop()
	_tween.chain().tween_callback(old.stop)


func is_playing() -> bool:
	return _a.playing


func _make(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p
