class_name SoundMixer
extends RefCounted
## Mesa de som. Mestre <- SFX, UI, Voice, Ambiente; e SFX <- Motor, Rua.
## O volume de cada barramento é a soma, em dB, de três coisas: a preferência do
## jogador, o vidro do carro entre o ouvido e a fonte e a fala de alguém.

## barramento: [destino, preferência ("" = nenhuma), dB através do vidro, sobra de agudo atrás do vidro (0..1), dB durante a fala]
const DESK := {
	&"Master": [&"", "audio/master", 0.0, 1.0, 0.0],
	&"SFX": [&"Master", "audio/sfx", 0.0, 1.0, 0.0],
	&"UI": [&"Master", "audio/ui", 0.0, 1.0, 0.0],
	&"Voice": [&"Master", "audio/voice", 0.0, 1.0, 0.0],
	&"Ambiente": [&"Master", "audio/sfx", -5.0, 0.12, -6.0],
	&"Motor": [&"SFX", "", -1.5, 0.35, -4.0],
	&"Rua": [&"SFX", "", -4.0, 0.16, -4.0],
}
const GLASS_HZ := 850.0                 ## O vidro barra daqui para cima.

static var glass := 0.0: set = set_glass
static var speech := 0.0: set = set_speech


static func build() -> void:
	for bus: StringName in DESK:
		var at := AudioServer.get_bus_index(bus)
		if at < 0:
			at = AudioServer.bus_count
			AudioServer.add_bus(at)
			AudioServer.set_bus_name(at, bus)
			AudioServer.set_bus_send(at, DESK[bus][0])
		if DESK[bus][3] < 1.0 and AudioServer.get_bus_effect_count(at) == 0:
			var shelf := AudioEffectHighShelfFilter.new()
			shelf.cutoff_hz = GLASS_HZ
			AudioServer.add_bus_effect(at, shelf)
	if AudioServer.get_bus_effect_count(0) == 0:
		var guard := AudioEffectHardLimiter.new()
		guard.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, guard)
	refresh()


## Volume da preferência (0..1) em dB: metade do curso soa como metade.
static func slider_db(value: float) -> float:
	return 33.2 * log(maxf(value, 0.001)) / log(10.0)


static func refresh() -> void:
	for bus: StringName in DESK:
		var row: Array = DESK[bus]
		var at := AudioServer.get_bus_index(bus)
		if at < 0:
			continue
		var wish := 1.0 if row[1] == "" else float(Settings.get_value(row[1]))
		AudioServer.set_bus_mute(at, wish < 0.005)
		AudioServer.set_bus_volume_db(at, slider_db(wish) + row[2] * glass + row[4] * speech)
		if row[3] < 1.0:
			(AudioServer.get_bus_effect(at, 0) as AudioEffectHighShelfFilter).gain = lerpf(1.0, row[3], glass)
			AudioServer.set_bus_effect_enabled(at, 0, glass > 0.0)


static func set_glass(v: float) -> void:
	if v != glass:
		glass = clampf(v, 0.0, 1.0)
		refresh()


static func set_speech(v: float) -> void:
	if v != speech:
		speech = clampf(v, 0.0, 1.0)
		refresh()
