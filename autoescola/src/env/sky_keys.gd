class_name SkyKeys
extends RefCounted
## Paleta do céu ao longo do dia e a conta que junta hora, chuva e neblina num
## retrato só. Sem nós: serve ao céu, à chuva e aos testes.

const SUNRISE := 5.55
const SUNSET := 18.45
const SUN_TOP := deg_to_rad(64.0)
const COLORS := ["zenith", "horizon", "glow", "light", "ambient", "cloud_lit", "cloud_dark"]
const NUMBERS := ["light_energy", "ambient_energy", "stars", "glow_amount", "overcast", "cover", "haze", "sun_disc", "moon_disc"]
## hora, [zênite, horizonte, clarão, luz, ambiente, nuvem clara, nuvem escura], energia da luz, do ambiente, estrelas, clarão
const KEYS := [
	[0.0, ["0a1020", "1b2333", "2a3348", "9db4e6", "4a5a80", "2c3548", "121826"], 0.30, 0.62, 1.0, 0.0],
	[4.7, ["0b1224", "20283c", "3a3a50", "9db4e6", "4c5a80", "2e374c", "141a2a"], 0.28, 0.62, 0.9, 0.1],
	[5.6, ["26365f", "b07f78", "ff9a5e", "ffb48a", "7d7f9c", "c98f88", "4b4b66"], 0.18, 0.75, 0.25, 0.8],
	[6.2, ["4a6da6", "e8b492", "ffb870", "ffc690", "9a9fb8", "ffd9bd", "7f7c90"], 0.95, 0.80, 0.0, 0.9],
	[7.6, ["3f74bd", "cbd6dc", "ffe2b4", "ffe3bd", "a9bacb", "fff3e2", "8e9aac"], 1.60, 0.62, 0.0, 0.5],
	[10.0, ["2b66b8", "b4cde2", "fff3da", "fff4e0", "aebfd4", "ffffff", "9aa8bb"], 1.95, 0.60, 0.0, 0.3],
	[14.0, ["2b66b8", "b4cde2", "fff3da", "fff4e0", "aebfd4", "ffffff", "9aa8bb"], 1.95, 0.60, 0.0, 0.3],
	[16.2, ["3a6db0", "cbd2d2", "ffdfa8", "ffe2b0", "b0b8c6", "fff0d8", "8f96a6"], 1.70, 0.62, 0.0, 0.5],
	[17.7, ["45609a", "efa777", "ffa14c", "ffb06a", "a3939f", "ffcb98", "7a6c80"], 1.25, 0.72, 0.0, 0.95],
	[18.4, ["2c3866", "bb7068", "ff7e48", "ff9c70", "80789a", "b57878", "423f5c"], 0.18, 0.74, 0.2, 0.85],
	[19.3, ["101a34", "323a55", "5a4a5c", "9db4e6", "525f86", "3a4259", "181e30"], 0.24, 0.64, 0.8, 0.15],
	[24.0, ["0a1020", "1b2333", "2a3348", "9db4e6", "4a5a80", "2c3548", "121826"], 0.30, 0.62, 1.0, 0.0],
]


static func sample(hour: float, rain: float, fog: float) -> Dictionary:
	var h := fposmod(hour, 24.0)
	var i := 0
	while float(KEYS[i + 1][0]) < h:
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var t := (h - float(a[0])) / (float(b[0]) - float(a[0]))
	var out := {}
	for n in COLORS.size():
		out[COLORS[n]] = Color(a[1][n]).lerp(Color(b[1][n]), t)
	for n in 4:
		out[NUMBERS[n]] = lerpf(a[2 + n], b[2 + n], t)
	var lid := smoothstep(0.05, 0.55, rain)
	var thick := smoothstep(0.1, 0.8, fog)
	for n: String in COLORS:
		var c: Color = out[n]
		var grey := c.get_luminance()
		# Debaixo de nuvem ou névoa a cor morre; de noite o cinza puxa para o azul.
		var flat := Color(grey * 0.94, grey * 0.99, grey * 1.07)
		out[n] = c.lerp(flat, 0.8 * maxf(lid, thick * 0.9))
	out.zenith = (out.zenith as Color).lerp(out.horizon, maxf(lid * 0.35, thick * 0.75))
	out.horizon = (out.horizon as Color).lerp((out.horizon as Color).darkened(0.18), lid)
	out.light_energy *= lerpf(1.0, 0.24, lid) * lerpf(1.0, 0.30, thick)
	out.ambient_energy *= lerpf(1.0, 1.25, lid) * lerpf(1.0, 1.35, thick)
	out.stars *= (1.0 - lid) * (1.0 - thick)
	out.overcast = maxf(lid, thick * 0.6)
	out.cover = 0.95
	out.haze = clampf(0.12 + fog * 0.95 + rain * 0.15, 0.0, 1.0)
	out.range = visual_range(rain, fog)
	var day := is_day(h)
	out.day = 1.0 if day else 0.0
	out.sun = sun_direction(h)
	out.moon = moon_direction(h)
	out.sun_disc = (1.0 - lid) * (1.0 - thick) if day else 0.0
	out.moon_disc = 0.0 if day else (1.0 - lid) * (1.0 - thick)
	return out


static func is_day(h: float) -> bool:
	return h > SUNRISE and h < SUNSET


## Para onde está o sol. Nasce em +X, passa pelo norte (-Z), como no Brasil.
static func sun_direction(h: float) -> Vector3:
	var k := (h - SUNRISE) / (SUNSET - SUNRISE)
	var up := sin(clampf(k, -0.08, 1.08) * PI)
	var el := SUN_TOP * signf(up) * pow(absf(up), 0.75)
	var az := lerpf(0.0, PI, clampf(k, 0.0, 1.0))
	return Vector3(cos(az) * cos(el), sin(el), -sin(az) * cos(el)).normalized()


## A lua faz o caminho no escuro; nunca desce tanto que a sombra vire risco.
static func moon_direction(h: float) -> Vector3:
	var k := clampf(fposmod(h - SUNSET, 24.0) / (24.0 - SUNSET + SUNRISE), 0.0, 1.0)
	var el := lerpf(0.36, 0.95, sin(k * PI))
	var az := lerpf(0.35, PI - 0.35, k)
	return Vector3(cos(az) * cos(el), sin(el), -sin(az) * cos(el)).normalized()


## Metros até a névoa esconder quase tudo. Segue Climate.visibility(), mas com ar
## limpo deixa ver os prédios ao longe.
static func visual_range(rain: float, fog: float) -> float:
	var near := lerpf(400.0, 45.0, fog) * lerpf(1.0, 0.65, rain)
	return lerpf(2600.0, near, smoothstep(0.0, 0.30, maxf(fog, rain * 0.6)))


static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for n: String in COLORS:
		out[n] = (a[n] as Color).lerp(b[n], t)
	for n: String in NUMBERS:
		out[n] = lerpf(a[n], b[n], t)
	# Névoa mistura em densidade: em metros ela fecharia tarde demais.
	out.range = 1.0 / lerpf(1.0 / float(a.range), 1.0 / float(b.range), t)
	out.sun = _turn(a.sun, b.sun, t)
	out.moon = _turn(a.moon, b.moon, t)
	out.day = b.day if t > 0.5 else a.day
	# Sol e lua não trocam de lugar com a luz acesa.
	if a.day != b.day:
		out.light_energy = float(a.light_energy if t < 0.5 else b.light_energy) * absf(1.0 - 2.0 * t)
	return out


static func _turn(a: Vector3, b: Vector3, t: float) -> Vector3:
	return b if a.dot(b) < -0.99 else a.slerp(b, t).normalized()
