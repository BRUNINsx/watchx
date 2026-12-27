class_name WeatherGlobals
extends RefCounted
## Parâmetros globais de shader do clima: `global uniform float wetness;` (pista
## molhada, 0..1) e `rain_amount` (chuva caindo agora, 0..1). O shader que os usa só
## compila se já existirem: quem carrega um deles antes do céu chama `ensure()`.

const NAMES: Array[StringName] = [&"wetness", &"rain_amount"]
static var _made := false


static func ensure() -> void:
	if _made:
		return
	_made = true
	for n in NAMES:
		if not ProjectSettings.has_setting("shader_globals/" + n):
			RenderingServer.global_shader_parameter_add(n, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)


static func apply(wet: float, rain: float) -> void:
	ensure()
	RenderingServer.global_shader_parameter_set(&"wetness", wet)
	RenderingServer.global_shader_parameter_set(&"rain_amount", rain)
