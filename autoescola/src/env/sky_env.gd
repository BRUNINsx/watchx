class_name SkyEnv
extends Node3D
## Céu, sol, lua, ambiente e névoa da sessão. Ouve Climate.changed e leva o retrato
## atual até o novo em poucos segundos. Só uma luz direcional: de dia é o sol, de
## noite é a lua.

const FADE := 3.0                        ## Duração da mudança de clima (s).
const STEP := 1.0 / 15.0                 ## Intervalo entre retoques: o reflexo do céu custa caro.
const SKY_MAP := "res://assets/sky/nuvens.webp"
const THUNDER_FROM := 0.6
const NO_SHADOW := 0.35                  ## Luz mais fraca que isto não paga o mapa de sombra.

var session: Session
var sun := DirectionalLight3D.new()
var env := Environment.new()
var rain_field: RainField
var glass_rain: WindshieldRain
var look := {}                           ## Retrato que está na tela.
var _from := {}
var _goal := {}
var _fade := 1.0
var _wait := 0.0
var _wet := 0.0
var _rain := 0.0
var _was := Vector2.ZERO                 ## Molhado e chuva no começo da mudança.
var _paint := ShaderMaterial.new()
var _storm := 30.0
var _boom := -1.0
var _flash := 0.0


func setup(s: Session) -> void:
	session = s
	WeatherGlobals.ensure()
	_paint.shader = preload("res://src/env/sky.gdshader")
	_paint.set_shader_parameter("clouds", load(SKY_MAP))
	var sky := Sky.new()
	sky.sky_material = _paint
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	sun.name = "Sun"
	sun.light_angular_distance = 0.0
	add_child(sun)
	rain_field = RainField.new()
	add_child(rain_field)
	rain_field.setup(s)
	glass_rain = WindshieldRain.new()
	add_child(glass_rain)
	glass_rain.setup(s)
	Climate.changed.connect(_on_climate)
	Quality.changed.connect(_on_quality)
	_goal = SkyKeys.sample(Climate.hour, Climate.rain, Climate.fog)
	jump()


## Termina a mudança agora.
func jump() -> void:
	look = _goal
	_fade = 1.0
	_wet = Climate.wet
	_rain = Climate.rain
	_on_quality()


func in_transition() -> bool:
	return _fade < 1.0


func _on_climate() -> void:
	_from = look
	_was = Vector2(_wet, _rain)
	_goal = SkyKeys.sample(Climate.hour, Climate.rain, Climate.fog)
	_fade = 0.0
	_wait = 0.0


func _on_quality() -> void:
	Quality.setup_sun(sun, env)
	rain_field.build(Quality.particle_scale())
	_show()


func _process(delta: float) -> void:
	_thunder(delta)
	if _fade >= 1.0:
		return
	_fade = minf(_fade + delta / FADE, 1.0)
	_wait -= delta
	if _wait <= 0.0 or _fade >= 1.0:
		_wait = STEP
		var t := smoothstep(0.0, 1.0, _fade)
		look = SkyKeys.blend(_from, _goal, t)
		_wet = lerpf(_was.x, Climate.wet, t)
		_rain = lerpf(_was.y, Climate.rain, t)
		_show()


func _show() -> void:
	for n: String in SkyKeys.COLORS:
		if n not in ["light", "ambient"]:
			_paint.set_shader_parameter(n, look[n])
	for n: String in ["stars", "glow_amount", "overcast", "cover", "haze", "sun_disc", "moon_disc"]:
		_paint.set_shader_parameter(n, look[n])
	_paint.set_shader_parameter("sun_dir", look.sun)
	_paint.set_shader_parameter("moon_dir", look.moon)
	# O desenho compatível soma a luz em outra escala e sairia estourado.
	var old := Quality.old_driver()
	var from: Vector3 = look.sun if look.day > 0.5 else look.moon
	# Sol rente ao chão faz sombra infinita: a luz para um pouco acima do horizonte.
	from.y = maxf(from.y, 0.10)
	sun.look_at_from_position(from.normalized() * 10.0, Vector3.ZERO, Vector3.UP)
	sun.light_color = look.light
	sun.light_energy = float(look.light_energy) * (0.6 if old else 1.0)
	sun.shadow_enabled = look.light_energy >= (0.1 if Quality.preset in ["high", "ultra"] else NO_SHADOW)
	env.ambient_light_color = look.ambient
	env.ambient_light_energy = float(look.ambient_energy) * (1.3 if old else 1.0)
	env.fog_light_color = look.horizon
	env.fog_density = 3.0 / float(look.range)
	WeatherGlobals.apply(_wet, _rain)
	var drop: Color = (look.horizon as Color).lerp(Color.WHITE, 0.45 if look.day > 0.5 else 0.25)
	rain_field.set_weather(_rain, drop)
	glass_rain.set_weather(_rain, look.horizon)


## Clarão único e suave (nada de piscar) e o trovão alguns segundos depois.
func _thunder(delta: float) -> void:
	if _boom > 0.0:
		_boom -= delta
		if _boom <= 0.0:
			Sfx.near(&"trovao", randf_range(-8.0, 0.0))
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 1.8, 0.0)
		_paint.set_shader_parameter("flash", _flash * _flash * 0.5)
	if _rain < THUNDER_FROM or not session.running:
		return
	_storm -= delta
	if _storm <= 0.0:
		_storm = randf_range(28.0, 75.0)
		_flash = 1.0
		_boom = randf_range(2.0, 6.0)
