class_name SoundLoop
extends AudioStreamPlayer3D
## Som contínuo controlado em decibéis: quem usa diz o nível desejado e o tom, e o
## nível anda até lá numa velocidade fixa (dB/s). Abaixo de SILENCE ele para.

const SILENCE := -46.0
const SLEW := 90.0

var base_db := 0.0
var level := SILENCE
var radius := 60.0
var _sound: SoundBank.Sound


static func make(parent: Node, sound: StringName, on_bus: StringName, index := 0) -> SoundLoop:
	var l := SoundLoop.new()
	l._sound = Sfx.bank.find(sound)
	l.stream = l._sound.stream(index)
	l.base_db = l._sound.db
	l.radius = l._sound.radius
	l.bus = on_bus
	l.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	l.panning_strength = 0.6
	parent.add_child(l)
	return l


func aim(db: float, pitch: float, delta: float, slew := SLEW) -> void:
	level = move_toward(level, maxf(db, SILENCE), slew * delta)
	if level <= SILENCE:
		if playing:
			stop()
		return
	volume_db = base_db + level
	pitch_scale = clampf(pitch, 0.1, 4.0)
	if not playing:
		# Cada um entra num ponto: dois iguais juntos não somam em fase.
		play(randf() * stream.get_length())


## Igual, com a perda da distância até o ouvido.
func aim_from(ear: Vector3, db: float, pitch: float, delta: float) -> void:
	aim(db + Sfx.distance_db(ear.distance_to(global_position), radius), pitch, delta)
