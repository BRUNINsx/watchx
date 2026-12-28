class_name StreetHorn
extends Node3D
## A buzina dos outros: um toque curto por vez, na posição de quem reclamou.

const TOOT := 0.45
const SOUND := {&"moto": &"buzina_moto", &"bus": &"buzina_pesado", &"truck": &"buzina_pesado"}

var _left := 0.0
var _voice: SoundLoop


func sound(c: TrafficCar) -> void:
	if _voice:
		_voice.queue_free()
	_voice = SoundLoop.make(self, SOUND.get(c.kind, &"buzina_carro"), &"Rua")
	_voice.global_position = c.user.pos + c.user.forward * c.length * 0.5 + Vector3.UP * 0.6
	_left = TOOT


func _process(dt: float) -> void:
	if _voice == null:
		return
	_left -= dt
	var cam := get_viewport().get_camera_3d()
	if cam:
		_voice.aim_from(cam.global_position, 0.0 if _left > 0.0 else -80.0, 1.0, dt)
	if _left < -0.5:
		_voice.queue_free()
		_voice = null
