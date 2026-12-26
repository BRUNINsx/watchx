class_name AudioBuses
extends RefCounted
## Cria os barramentos por código e os liga às preferências.
## Master <- Music, SFX, UI. "SFXMacio" passa por um filtro grave e cai no SFX:
## batida fraca soa abafada, não só mais baixa.

const VOLUMES := {"Master": "audio/master", "Music": "audio/music", "SFX": "audio/sfx", "UI": "audio/ui", "Ouvido": "audio/sfx"}
const SOFT := &"SFXMacio"
## Zumbido depois da explosão: fora do SFX, que nessa hora está abafado.
const EAR := &"Ouvido"


static func setup() -> void:
	_add(&"Music", &"Master")
	_add(&"SFX", &"Master")
	_add(&"UI", &"Master")
	_add(EAR, &"Master")
	if _add(SOFT, &"SFX"):
		var low := AudioEffectLowPassFilter.new()
		low.cutoff_hz = 1500.0
		low.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(AudioServer.get_bus_index(SOFT), low)
	if AudioServer.get_bus_effect_count(0) == 0:
		# Dez batidas no mesmo instante não podem estourar o alto-falante.
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.8
		limiter.pre_gain_db = 0.0
		limiter.release = 0.12
		AudioServer.add_bus_effect(0, limiter)
	apply_all()


static func apply_all() -> void:
	for bus: String in VOLUMES:
		apply(bus)


static func apply(bus: String) -> void:
	var i := AudioServer.get_bus_index(bus)
	var v := clampf(float(Settings.get_value(VOLUMES[bus])), 0.0, 1.0)
	AudioServer.set_bus_mute(i, v <= 0.0)
	if v > 0.0:
		# Quadrado: o controle deslizante muda por igual em todo o curso.
		AudioServer.set_bus_volume_linear(i, v * v)


static func _add(bus: StringName, send: StringName) -> bool:
	if AudioServer.get_bus_index(bus) >= 0:
		return false
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, send)
	return true
