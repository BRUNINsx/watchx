class_name PersonShape
extends RefCounted
## Desenha a pessoa pedida: corpo, roupa, cabelo, chapéu ou capacete. Uma malha
## por combinação, guardada; as cores vêm do material.

const F := preload("res://src/people/person_frame.gd")
const B := preload("res://src/people/person_builder.gd")
const SHADE := Color(0.72, 0.72, 0.72)

static var _made := {}
static var _asked := {}             ## chave -> quem espera a malha (Callable)
static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://src/people/person.gdshader")
	return _mat


static func _key(look: Dictionary, fine: bool) -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [look.build, look.top, look.bottom, look.hair, look.hat, look.beard, look.bag, look.helmet, fine]


static func mesh(look: Dictionary, fine: bool) -> ArrayMesh:
	var key := _key(look, fine)
	if not _made.has(key):
		_made[key] = _draw(look, fine).finish(material())
	return _made[key]


## A malha, se já existe; senão null, e um trabalhador a desenha e chama `then`.
## Desenhar leva de 2 a 10 ms num PC: no meio da direção seria uma travada.
static func mesh_soon(look: Dictionary, fine: bool, then: Callable) -> ArrayMesh:
	var key := _key(look, fine)
	if _made.has(key):
		return _made[key]
	if not _asked.has(key):
		var mine := look.duplicate()
		_asked[key] = [WorkerThreadPool.add_task(func() -> void: _hand_over.call_deferred(key, _draw(mine, fine)))]
	(_asked[key] as Array).append(then)
	return null


static func _hand_over(key: String, b: PersonBuilder) -> void:
	var waiting: Array = _asked[key]
	_asked.erase(key)
	WorkerThreadPool.wait_for_task_completion(waiting.pop_front())
	if not _made.has(key):
		_made[key] = b.finish(material())
	for c: Callable in waiting:
		if c.is_valid():
			c.call()


static func _draw(look: Dictionary, fine: bool) -> PersonBuilder:
	var b := PersonBuilder.new()
	b.fine = fine
	var w: float = [0.92, 1.0, 1.14][look.build]
	var belly: float = [0.0, 0.004, 0.045][look.build]
	_trunk(b, look, w, belly)
	for side: float in [-1.0, 1.0]:
		_arm(b, look, side, w)
		_leg(b, look, side, w)
	if look.bottom == "saia":
		b.tube([[Vector3(0, 1.0, 0), 0.142 * w, 0.112 * w, F.HIP, F.HIP, 0.0], [Vector3(0, 0.88, 0), 0.178 * w, 0.140 * w, F.HIP, F.HIP, 0.0],
			[Vector3(0, 0.66, 0), 0.200 * w, 0.165 * w, F.LEG_L, F.LEG_R, 0.5], [Vector3(0, 0.50, 0), 0.215 * w, 0.185 * w, F.LEG_L, F.LEG_R, 0.5]], B.LEGS, 14)
	_head(b, look, fine)
	if look.helmet:
		_helmet(b)
	elif look.hat != "":
		_hat(b, look.hat)
	if look.bag == "mochila":
		b.tube([[Vector3(0, 1.02, 0.17), 0.12, 0.055, F.CHEST, F.WAIST, 0.4], [Vector3(0, 1.08, 0.175), 0.14, 0.075, F.CHEST, F.CHEST, 0.0],
			[Vector3(0, 1.30, 0.17), 0.13, 0.065, F.CHEST, F.CHEST, 0.0], [Vector3(0, 1.38, 0.15), 0.09, 0.035, F.CHEST, F.CHEST, 0.0]], B.PLAIN, 10, Color("#27435f"), 0, 0.6)
	return b


static func _trunk(b: PersonBuilder, look: Dictionary, w: float, belly: float) -> void:
	b.tube([[Vector3(0, 0.835, 0), 0.085 * w, 0.075 * w, F.HIP, F.HIP, 0.0], [Vector3(0, 0.88, 0.004), 0.160 * w, 0.112 * w, F.HIP, F.HIP, 0.0],
		[Vector3(0, 0.95, 0.004), 0.166 * w, 0.118 * w, F.HIP, F.HIP, 0.0], [Vector3(0, 1.03, 0), 0.146 * w, 0.104 * w + belly * 0.6, F.HIP, F.WAIST, 0.4]], B.LEGS, 14, Color.WHITE, 0, 0.85)
	var loose: float = {"camiseta": 1.03, "camisa": 1.03, "jaqueta": 1.10, "colete": 1.03, "regata": 1.0}.get(look.top, 1.03)
	var hem := 0.93 if look.top != "camisa" else 1.0
	var o := w * loose
	b.tube([[Vector3(0, hem, 0.002), 0.170 * o, 0.122 * o + belly * 0.4, F.HIP, F.WAIST, 0.2], [Vector3(0, 1.03, -belly * 0.4), 0.153 * o, 0.112 * o + belly, F.WAIST, F.HIP, 0.3],
		[Vector3(0, 1.12, -belly * 0.35), 0.154 * o, 0.112 * o + belly * 0.8, F.WAIST, F.CHEST, 0.4], [Vector3(0, 1.22, -0.002), 0.166 * o, 0.120 * o + belly * 0.3, F.CHEST, F.WAIST, 0.15],
		[Vector3(0, 1.32, 0.002), 0.176 * o, 0.120 * o, F.CHEST, F.CHEST, 0.0], [Vector3(0, 1.395, 0.008), 0.166 * o, 0.098 * o, F.CHEST, F.CHEST, 0.0],
		[Vector3(0, 1.435, 0.010), 0.115 * o, 0.074 * o, F.CHEST, F.CHEST, 0.0], [Vector3(0, 1.455, 0.008), 0.068, 0.062, F.CHEST, F.HEAD, 0.2]], B.TOP, 16, Color.WHITE, 0, 0.88)
	b.tube([[Vector3(0, 1.40, 0.010), 0.060, 0.058, F.CHEST, F.CHEST, 0.0], [Vector3(0, 1.47, 0.006), 0.053, 0.054, F.CHEST, F.HEAD, 0.4], [Vector3(0, 1.545, 0.0), 0.050, 0.056, F.HEAD, F.HEAD, 0.0]], B.SKIN, 10, Color(0.9, 0.9, 0.9))
	if look.top in ["camisa", "jaqueta"]:
		b.tube([[Vector3(0, 1.435, 0.008), 0.080, 0.076, F.CHEST, F.HEAD, 0.1], [Vector3(0, 1.480, 0.012), 0.066, 0.066, F.CHEST, F.HEAD, 0.3]], B.TOP, 12, Color(0.86, 0.86, 0.86))
	if look.top in ["camisa", "jaqueta"] and b.fine:
		b.tube([[Vector3(0, 0.98, -0.121 * o - belly), 0.010, 0.004, F.WAIST, F.HIP, 0.5], [Vector3(0, 1.20, -0.123 * o - belly * 0.4), 0.010, 0.004, F.CHEST, F.WAIST, 0.3], [Vector3(0, 1.40, -0.096 * o), 0.010, 0.004, F.CHEST, F.CHEST, 0.0]], B.TOP, 4, SHADE)
	if look.top == "colete":
		var lime := Color("#d5e021")
		b.tube([[Vector3(0, 0.98, 0), 0.170 * o, 0.128 * o + belly, F.WAIST, F.HIP, 0.4], [Vector3(0, 1.20, 0), 0.177 * o, 0.131 * o + belly * 0.4, F.CHEST, F.WAIST, 0.2],
			[Vector3(0, 1.33, 0.002), 0.184 * o, 0.128 * o, F.CHEST, F.CHEST, 0.0], [Vector3(0, 1.415, 0.008), 0.150 * o, 0.096 * o, F.CHEST, F.CHEST, 0.0]], B.PLAIN, 16, lime, 0, 0.88)
		for y: float in [1.05, 1.17]:
			b.tube([[Vector3(0, y, 0), 0.180 * o, 0.137 * o + belly * 0.8, F.WAIST, F.CHEST, 0.5], [Vector3(0, y + 0.045, 0), 0.181 * o, 0.137 * o + belly * 0.7, F.WAIST, F.CHEST, 0.6]], B.PLAIN, 16, Color("#e3e6e8"), 0, 0.88)


static func _arm(b: PersonBuilder, look: Dictionary, side: float, w: float) -> void:
	var up := F.ARM_R if side > 0.0 else F.ARM_L
	var lo := up + 1
	var hand := up + 2
	var x := 0.185 * side * lerpf(1.0, w, 0.5)
	var bare: bool = look.top == "regata"
	var long: bool = look.top in ["camisa", "jaqueta"]
	var fat := 1.18 if look.top == "jaqueta" else 1.06
	if not long:
		b.tube([[Vector3(x, 1.40, 0.01), 0.044, 0.048, up, F.CHEST, 0.2], [Vector3(x, 1.27, 0.01), 0.044, 0.046, up, up, 0.0], [Vector3(x, 1.15, 0.01), 0.037, 0.040, up, lo, 0.25],
			[Vector3(x, 1.09, 0.01), 0.037, 0.040, lo, up, 0.2], [Vector3(x, 1.02, 0.008), 0.037, 0.039, lo, lo, 0.0], [Vector3(x, 0.88, 0.008), 0.025, 0.029, lo, hand, 0.4]], B.SKIN, 8)
	var end := 1.36 if bare else (0.885 if long else 1.21)
	var sleeve := [[Vector3(x * 0.90, 1.445, 0.01), 0.026, 0.034, F.CHEST, up, 0.4], [Vector3(x, 1.425, 0.01), 0.050 * fat, 0.054 * fat, up, F.CHEST, 0.35], [Vector3(x, 1.36, 0.01), 0.053 * fat, 0.057 * fat, up, F.CHEST, 0.12]]
	if not bare:
		sleeve.append([Vector3(x, 1.26, 0.01), 0.049 * fat, 0.052 * fat, up, up, 0.0])
	if long:
		sleeve.append_array([[Vector3(x, 1.15, 0.01), 0.041 * fat, 0.044 * fat, up, lo, 0.25], [Vector3(x, 1.09, 0.01), 0.041 * fat, 0.044 * fat, lo, up, 0.2], [Vector3(x, 0.99, 0.008), 0.039 * fat, 0.041 * fat, lo, lo, 0.0]])
	if not bare:
		sleeve.append([Vector3(x, end, 0.01), (0.031 if long else 0.050) * fat, (0.034 if long else 0.053) * fat, lo if long else up, lo if long else up, 0.0])
	b.tube(sleeve, B.TOP, 9)
	# Mão meio fechada, polegar para a frente.
	b.tube([[Vector3(x, 0.885, 0.008), 0.020, 0.027, hand, lo, 0.3], [Vector3(x, 0.845, 0.004), 0.020, 0.041, hand, hand, 0.0], [Vector3(x, 0.795, 0.002), 0.018, 0.041, hand, hand, 0.0],
		[Vector3(x - side * 0.010, 0.745, 0.002), 0.014, 0.036, hand, hand, 0.0], [Vector3(x - side * 0.024, 0.715, 0.002), 0.009, 0.026, hand, hand, 0.0]], B.SKIN, 8)
	if b.fine:
		b.tube([[Vector3(x, 0.850, -0.026), 0.012, 0.014, hand, hand, 0.0], [Vector3(x - side * 0.006, 0.805, -0.052), 0.010, 0.011, hand, hand, 0.0], [Vector3(x - side * 0.012, 0.775, -0.056), 0.007, 0.008, hand, hand, 0.0]], B.SKIN, 5)


static func _leg(b: PersonBuilder, look: Dictionary, side: float, w: float) -> void:
	var up := F.LEG_R if side > 0.0 else F.LEG_L
	var lo := up + 1
	var foot := up + 2
	var x := 0.092 * side
	var rings := [[Vector3(x, 0.93, 0.004), 0.074 * w, 0.090 * w, up, F.HIP, 0.6], [Vector3(x, 0.84, 0.004), 0.082 * w, 0.092 * w, up, F.HIP, 0.15], [Vector3(x, 0.68, 0), 0.071 * w, 0.078 * w, up, up, 0.0],
		[Vector3(x, 0.54, 0), 0.058, 0.063, up, lo, 0.2], [Vector3(x, 0.49, -0.002), 0.056, 0.060, up, lo, 0.5], [Vector3(x, 0.44, 0.002), 0.054, 0.058, lo, up, 0.2],
		[Vector3(x, 0.34, 0.012), 0.052, 0.058, lo, lo, 0.0], [Vector3(x, 0.20, 0.012), 0.044, 0.047, lo, lo, 0.0], [Vector3(x, 0.075, 0.012), 0.044, 0.050, lo, foot, 0.5]]
	if look.bottom == "calca":
		b.tube(rings, B.LEGS, 10)
	else:
		for r: Array in rings.slice(3):
			r[1] *= 0.80
			r[2] *= 0.84
		b.tube(rings.slice(2) if look.bottom == "saia" else rings.slice(3), B.SKIN, 10)
		if look.bottom == "bermuda":
			b.tube([[Vector3(x, 0.93, 0.004), 0.076 * w, 0.090 * w, up, F.HIP, 0.6], [Vector3(x, 0.84, 0.004), 0.086 * w, 0.095 * w, up, F.HIP, 0.15], [Vector3(x, 0.68, 0), 0.080 * w, 0.086 * w, up, up, 0.0], [Vector3(x, 0.53, 0), 0.074 * w, 0.080 * w, up, lo, 0.2]], B.LEGS, 10)
	# Sapato: sola reta, bico arredondado.
	b.tube([[Vector3(x, 0.050, 0.075), 0.026, 0.036, foot, foot, 0.0], [Vector3(x, 0.056, 0.050), 0.038, 0.050, foot, foot, 0.0], [Vector3(x, 0.060, 0.0), 0.040, 0.056, foot, foot, 0.0],
		[Vector3(x + side * 0.004, 0.043, -0.075), 0.045, 0.039, foot, foot, 0.0], [Vector3(x + side * 0.004, 0.034, -0.135), 0.041, 0.030, foot, foot, 0.0], [Vector3(x + side * 0.002, 0.027, -0.172), 0.022, 0.018, foot, foot, 0.0]], B.FEET, 8, Color.WHITE, 1, 0.8)
	if b.fine:
		b.tube([[Vector3(x + side * 0.003, 0.008, 0.078), 0.036, 0.009, foot, foot, 0.0], [Vector3(x + side * 0.004, 0.008, -0.075), 0.047, 0.009, foot, foot, 0.0], [Vector3(x + side * 0.003, 0.009, -0.170), 0.026, 0.009, foot, foot, 0.0]], B.PLAIN, 6, Color("#d8d5cd"), 1, 0.5)


static func _head(b: PersonBuilder, look: Dictionary, fine: bool) -> void:
	var h := F.HEAD
	var rows := []
	for r: Array in [[1.488, 0.022, 0.022, -0.050], [1.500, 0.040, 0.046, -0.036], [1.522, 0.055, 0.068, -0.020], [1.552, 0.065, 0.083, -0.009], [1.590, 0.071, 0.090, -0.003],
			[1.630, 0.075, 0.094, 0.002], [1.672, 0.073, 0.092, 0.005], [1.706, 0.060, 0.077, 0.007], [1.730, 0.036, 0.048, 0.007], [1.739, 0.012, 0.016, 0.007]]:
		rows.append([Vector3(0, r[0], r[3]), r[1], r[2], h, h, 0.0])
	b.tube(rows, B.SKIN, 14)
	if fine:
		b.tube([[Vector3(0, 1.632, -0.090), 0.007, 0.008, h, h, 0.0], [Vector3(0, 1.600, -0.098), 0.011, 0.013, h, h, 0.0], [Vector3(0, 1.583, -0.096), 0.016, 0.015, h, h, 0.0], [Vector3(0, 1.574, -0.088), 0.012, 0.010, h, h, 0.0]], B.SKIN, 6)
		for s: float in [-1.0, 1.0]:
			b.ball(Vector3(0.029 * s, 1.624, -0.079), Vector3(0.0135, 0.0075, 0.010), h, B.PLAIN, Color("#ece8e2"), Vector2(-1.5, 1.5), Vector2(-1.5, 1.5), Vector2i(6, 4))
			b.ball(Vector3(0.028 * s, 1.624, -0.083), Vector3(0.0062, 0.0066, 0.0072), h, B.PLAIN, Color("#2a1a12"), Vector2(-1.5, 1.5), Vector2(-1.5, 1.5), Vector2i(6, 4))
			b.ball(Vector3(0.029 * s, 1.646, -0.082), Vector3(0.017, 0.0036, 0.008), h, B.HAIR, Color.WHITE, Vector2(-1.5, 1.5), Vector2(-1.5, 1.5), Vector2i(6, 3))
			b.ball(Vector3(0.075 * s, 1.612, 0.008), Vector3(0.009, 0.029, 0.017), h, B.SKIN, Color(0.92, 0.9, 0.9), Vector2(-PI, PI), Vector2(-1.5, 1.5), Vector2i(6, 5))
		b.ball(Vector3(0, 1.549, -0.0815), Vector3(0.022, 0.0060, 0.011), h, B.SKIN, Color(0.80, 0.56, 0.54), Vector2(-1.5, 1.5), Vector2(-1.5, 1.5), Vector2i(8, 4))
	if look.beard:
		b.ball(Vector3(0, 1.555, -0.028), Vector3(0.069, 0.076, 0.084), h, B.HAIR, Color.WHITE, Vector2(-1.75, 1.75), Vector2(-1.4, -0.34), Vector2i(12, 4))
	if look.helmet:
		return
	var c := Vector3(0, 1.640, 0.008)
	match look.hair:
		"curto":
			_scalp(b, c, Vector3(0.082, 0.111, 0.101), 0.30)
		"crespo":
			_scalp(b, c + Vector3(0, 0.010, 0.006), Vector3(0.106, 0.135, 0.124), 0.36)
		"longo":
			_scalp(b, c, Vector3(0.086, 0.114, 0.106), 0.30)
			b.tube([[Vector3(0, 1.665, 0.044), 0.086, 0.066, h, h, 0.0], [Vector3(0, 1.56, 0.052), 0.090, 0.054, h, h, 0.0], [Vector3(0, 1.45, 0.070), 0.088, 0.042, h, F.CHEST, 0.45], [Vector3(0, 1.36, 0.098), 0.066, 0.026, F.CHEST, h, 0.2]], B.HAIR, 10)
		"coque":
			_scalp(b, c, Vector3(0.082, 0.111, 0.102), 0.30)
			b.ball(Vector3(0, 1.690, 0.112), Vector3(0.042, 0.040, 0.036), h, B.HAIR)
		"rabo":
			_scalp(b, c, Vector3(0.082, 0.111, 0.102), 0.30)
			b.tube([[Vector3(0, 1.690, 0.095), 0.020, 0.022, h, h, 0.0], [Vector3(0, 1.655, 0.128), 0.030, 0.026, h, h, 0.0], [Vector3(0, 1.55, 0.135), 0.026, 0.020, h, h, 0.0], [Vector3(0, 1.47, 0.122), 0.010, 0.009, h, h, 0.0]], B.HAIR, 7)


## Cabelo: calota em cima e nuca atrás; a testa e o rosto ficam livres.
static func _scalp(b: PersonBuilder, c: Vector3, r: Vector3, brow: float) -> void:
	b.ball(c, r * Vector3(0.985, 0.985, 0.985), F.HEAD, B.HAIR, Color.WHITE, Vector2(-PI, PI), Vector2(brow, PI / 2), Vector2i(14, 5))
	b.ball(c, r, F.HEAD, B.HAIR, Color(0.93, 0.93, 0.93), Vector2(1.25, TAU - 1.25), Vector2(-0.75, brow + 0.25), Vector2i(12, 5))


static func _hat(b: PersonBuilder, kind: String) -> void:
	var tone := Color("#1f3a5f") if kind == "agente" else Color("#7a2a26")
	b.ball(Vector3(0, 1.668, 0.006), Vector3(0.090, 0.098, 0.108), F.HEAD, B.PLAIN, tone, Vector2(-PI, PI), Vector2(-0.05, PI / 2), Vector2i(14, 5))
	b.tube([[Vector3(0, 1.672, -0.070), 0.080, 0.006, F.HEAD, F.HEAD, 0.0], [Vector3(0, 1.664, -0.130), 0.074, 0.005, F.HEAD, F.HEAD, 0.0], [Vector3(0, 1.655, -0.168), 0.044, 0.004, F.HEAD, F.HEAD, 0.0]], B.PLAIN, 10, tone.darkened(0.25), 1)


## Capacete integral próprio: casco, queixeira e viseira fumê.
static func _helmet(b: PersonBuilder) -> void:
	var h := F.HEAD
	var c := Vector3(0, 1.622, 0.004)
	var r := Vector3(0.122, 0.142, 0.150)
	b.ball(c, r, h, B.TOP, Color.WHITE, Vector2(-PI, PI), Vector2(0.38, PI / 2), Vector2i(18, 6))
	b.ball(c, r, h, B.TOP, Color.WHITE, Vector2(1.15, TAU - 1.15), Vector2(-0.95, 0.39), Vector2i(14, 6))
	b.ball(c + Vector3(0, -0.012, -0.010), r * Vector3(1.0, 0.92, 1.03), h, B.TOP, Color(0.85, 0.85, 0.85), Vector2(-1.2, 1.2), Vector2(-0.95, -0.22), Vector2i(12, 4))
	b.ball(c, r * Vector3(0.975, 0.985, 0.975), h, B.PLAIN, Color("#0e1115"), Vector2(-1.25, 1.25), Vector2(-0.32, 0.45), Vector2i(12, 4))
	b.tube([[Vector3(0, 1.500, 0.012), 0.088, 0.108, h, h, 0.0], [Vector3(0, 1.512, 0.012), 0.094, 0.114, h, h, 0.0]], B.PLAIN, 14, Color("#15161a"))
