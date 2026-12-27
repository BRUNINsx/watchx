class_name AudioBuses
extends RefCounted
## Cria os barramentos por código e os liga às preferências.
## Master <- SFX, UI, Voice, Ambiente. Dentro do SFX, "Motor" (veículo do jogador)
## e "Rua" (o resto do mundo) têm um filtro cada: dentro do carro fechado a rua
## fica longe e o motor perde o agudo.

const VOLUMES := {"Master": "audio/master", "SFX": "audio/sfx", "UI": "audio/ui", "Voice": "audio/voice", "Ambiente": "audio/sfx"}
const ENGINE := &"Motor"
const STREET := &"Rua"
const AMBIENT := &"Ambiente"
const OPEN_HZ := 20000.0
## Dentro do carro: corte do filtro (Hz) e perda (dB).
const CABIN := {&"Motor": [1900.0, -2.5], &"Rua": [1100.0, -6.0], &"Ambiente": [900.0, -7.0]}
## O chiado da chuva e o canto dos pássaros cedem lugar à fala do instrutor.
const DUCK_DB := -6.0

static var _cabin := 0.0
static var _duck := 0.0


static func setup() -> void:
	for bus: StringName in [&"SFX", &"UI", &"Voice", AMBIENT]:
		_add(bus, &"Master")
	_add(ENGINE, &"SFX")
	_add(STREET, &"SFX")
	for bus: StringName in CABIN:
		var i := AudioServer.get_bus_index(bus)
		if AudioServer.get_bus_effect_count(i) == 0:
			var low := AudioEffectLowPassFilter.new()
			low.cutoff_hz = OPEN_HZ
			low.db = AudioEffectFilter.FILTER_12DB
			AudioServer.add_bus_effect(i, low)
	if AudioServer.get_bus_effect_count(0) == 0:
		# Motor, chuva, sirene e batida juntos não podem estourar o alto-falante.
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.8
		limiter.release = 0.12
		AudioServer.add_bus_effect(0, limiter)
	apply_all()


static func apply_all() -> void:
	for bus: String in VOLUMES:
		var i := AudioServer.get_bus_index(bus)
		var v := clampf(float(Settings.get_value(VOLUMES[bus])), 0.0, 1.0)
		AudioServer.set_bus_mute(i, v <= 0.0)
		# Quadrado: o controle deslizante muda por igual em todo o curso.
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)))
	_apply_mix()


## 0 = ao ar livre (moto, câmera de fora), 1 = vidros fechados.
static func set_cabin(amount: float) -> void:
	if not is_equal_approx(amount, _cabin):
		_cabin = clampf(amount, 0.0, 1.0)
		_apply_mix()


## Alguém está falando: 0..1.
static func set_duck(amount: float) -> void:
	if not is_equal_approx(amount, _duck):
		_duck = clampf(amount, 0.0, 1.0)
		_apply_mix()


static func _apply_mix() -> void:
	for bus: StringName in CABIN:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		var low := AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
		# Em oitavas: metade do caminho soa como metade.
		low.cutoff_hz = OPEN_HZ * pow(float(CABIN[bus][0]) / OPEN_HZ, _cabin)
		AudioServer.set_bus_effect_enabled(i, 0, _cabin > 0.01)
		var db := float(CABIN[bus][1]) * _cabin + DUCK_DB * _duck
		if bus == AMBIENT:
			var v := float(Settings.get_value(VOLUMES["Ambiente"]))
			db += linear_to_db(maxf(v * v, 0.0001))
		AudioServer.set_bus_volume_db(i, db)


static func _add(bus: StringName, send: StringName) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, send)
