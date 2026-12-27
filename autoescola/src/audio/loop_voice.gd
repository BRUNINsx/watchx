class_name LoopVoice
extends RefCounted
## Um laço 3D com ganho e tom suavizados. Mudo, para de tocar: laço em silêncio é
## voz jogada fora. Retoma de um ponto qualquer para dois iguais não somarem em fase.

const MUTE_BELOW := 0.012
const UNIT_SIZE := 9.0

var player := AudioStreamPlayer3D.new()
var gain := 0.0
var level := 1.0                   ## Volume próprio do som no catálogo.


## `near`: som do próprio veículo do jogador. Com a câmera colada nele a atenuação
## por distância viraria ganho, então só vale o alcance máximo.
func _init(parent: Node3D, sound: StringName, bus: StringName, near := false, index := 0) -> void:
	var def: Dictionary = Sfx.library.get_def(String(sound))
	level = float(def.get("volume", 1.0))
	player.stream = Sfx.library.stream_at(def, index)
	player.bus = bus
	player.max_distance = float(def.get("reach", 60.0))
	player.unit_size = UNIT_SIZE
	if near:
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.panning_strength = 0.5
	else:
		player.attenuation_filter_cutoff_hz = 7000.0
		player.attenuation_filter_db = -18.0
	parent.add_child(player)


## Leva o ganho até `target` com rapidez `rate` (1/s) e aplica.
func drive(target: float, pitch: float, delta: float, rate := 14.0) -> void:
	gain = lerpf(gain, target, 1.0 - exp(-delta * rate))
	apply(gain, pitch)


func apply(value: float, pitch: float) -> void:
	gain = value
	var g := value * level
	if g < MUTE_BELOW:
		if player.playing:
			player.stop()
		return
	player.volume_db = linear_to_db(g)
	player.max_db = clampf(player.volume_db, -24.0, 6.0)
	player.pitch_scale = clampf(pitch, 0.2, 3.5)
	if not player.playing:
		player.play(randf() * player.stream.get_length() * 0.9)


func stop() -> void:
	gain = 0.0
	player.stop()
