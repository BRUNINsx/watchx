class_name VehicleParams
extends RefCounted
## Parâmetros físicos de um corpo (veículo ou reboque), lidos de `physics` em
## data/vehicles.json. As medidas das rodas vêm do modelo 3D quando ele existe.
## Unidades: kg, m, N, N·m; ângulo em graus no JSON e em rad aqui.

const G := 9.8

var mass := 1000.0
var size := Vector3(1.7, 1.5, 4.0)
var body_z := 0.0                 ## Centro da carroceria em relação à origem.
var com := Vector3(0, 0.5, 0)
var inertia := Vector3.ONE
var clearance := 0.2
var wheels: Array[AxleWheel] = []
var wheelbase := 2.5              ## Do eixo dianteiro ao centro dos eixos traseiros.
var rear_z := 1.25                ## Onde fica o "eixo traseiro" que manda no giro.
var front_track := 1.45
var travel := 0.13
var droop := 0.1
var grip := 1.0
var roll := 0.012
var drag := 0.7
var offroad := 0.0
var has_abs := true
var tcs := 1.0
var esc := true
var max_steer := 0.6
var steer_g := 0.7                ## Aceleração lateral que o volante no fim do curso pede em alta.
var steer_time := 0.55            ## s do centro ao fim do curso.
var wheel_turns := 1.5            ## Voltas do volante para cada lado.
var brake_g := 1.0
var handbrake_g := 0.35
var brake_delay := 0.0            ## Freio a ar: demora até a pressão chegar.
var brake_lag := 0.03
var hitch := Vector3.ZERO
var raw: Dictionary = {}


static func vehicle(spec: Dictionary, meta: Dictionary) -> VehicleParams:
	var p := VehicleParams.new()
	var raw_p: Dictionary = spec.get("physics", {})
	var axles := _axles(raw_p)
	var body: Array = raw_p.get("body_size", meta.get("size", spec.get("size", [1.7, 1.5, 4.0])))
	p.hitch = _vec(meta.get("hitch", raw_p.get("hitch", [0, 0, 0])))
	_from_model(axles, meta.get("wheels", []), false, 0.0)
	p._read(raw_p, axles, _vec(body), float(raw_p.get("kingpin_load", 0.0)), p.hitch.z, spec.get("kind", "car") == "moto")
	if meta.has("front") and meta.has("rear"):
		p._set_ends(meta.front, meta.rear)
	return p


## O reboque tem origem no chão, embaixo do pino-rei.
static func trailer(spec: Dictionary, meta: Dictionary) -> VehicleParams:
	var p := VehicleParams.new()
	var raw_p: Dictionary = spec.physics
	var t: Dictionary = raw_p.trailer
	var merged := raw_p.duplicate()
	merged.merge(t, true)
	merged.erase("body_z")
	var axles: Array[Dictionary] = _axles(merged)
	var mt: Dictionary = meta.get("trailer", {})
	var pin := _vec(mt.get("kingpin", [0, 0, 0]))
	_from_model(axles, mt.get("wheels", []), true, pin.z)
	var body := _vec(mt.get("size", t.size))
	merged.body_z = body.z * 0.5 - float(t.get("front", 1.0))
	# O pino apoia parte do peso no cavalo: essa parte não está nos eixos daqui.
	p._read(merged, axles, body, -float(raw_p.get("kingpin_load", 0.0)), 0.0, false)
	if mt.has("front") and mt.has("rear"):
		p._set_ends(float(mt.front) - pin.z, float(mt.rear) - pin.z)
	p.hitch = Vector3(0, _vec(meta.get("hitch", raw_p.hitch)).y, 0)
	return p


static func _vec(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(float(a[0]), float(a[1]), float(a[2]))


func _set_ends(front: float, rear: float) -> void:
	size.z = rear - front
	body_z = (rear + front) * 0.5


## Lista de eixos [{z, load (kg), track, r, steer, drive}]; nos de dois eixos o
## JSON pode dar só entre-eixos, massa e distribuição.
static func _axles(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if p.has("axles"):
		for a: Dictionary in p.axles:
			out.append(a.duplicate())
		return out
	var half := float(p.wheelbase) * 0.5
	var m := float(p.mass)
	var fw := float(p.front_weight)
	var df: float = {"fwd": 1.0, "awd": 0.42}.get(p.get("drive", "rwd"), 0.0)
	var tr := float(p.get("track", 0.0))
	var r := float(p.wheel_radius)
	out.append({"z": -half, "load": m * fw, "track": tr, "r": r, "steer": 1.0, "drive": df})
	out.append({"z": half, "load": m * (1.0 - fw), "track": tr, "r": r, "drive": 1.0 - df})
	return out


## Troca posição, bitola e raio pelos do modelo, se ele tiver o mesmo número de eixos.
static func _from_model(axles: Array[Dictionary], list: Array, of_trailer: bool, z0: float) -> void:
	var groups: Array[Dictionary] = []
	for w: Dictionary in list:
		if bool(w.get("trailer", of_trailer)) != of_trailer:
			continue
		var pos := _vec(w.pos)
		var g: Dictionary = {}
		for e in groups:
			if absf(float(e.z) - pos.z) < 0.35:
				g = e
		if g.is_empty():
			g = {"z": pos.z, "x": 0.0, "n": 0, "r": float(w.radius)}
			groups.append(g)
		g.x += absf(pos.x)
		g.n += 1
	if groups.size() != axles.size():
		if not list.is_empty():
			push_warning("VehicleParams: o modelo tem %d eixos e o JSON %d" % [groups.size(), axles.size()])
		return
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.z < b.z)
	for i in axles.size():
		axles[i].z = float(groups[i].z) - z0
		axles[i].r = groups[i].r
		axles[i].track = 2.0 * float(groups[i].x) / float(groups[i].n)


func _read(p: Dictionary, axles: Array[Dictionary], body: Vector3, extra_load: float, extra_z: float, moto: bool) -> void:
	raw = p
	size = body
	body_z = p.get("body_z", 0.0)
	travel = p.get("travel", 0.13)
	grip = p.get("grip", 1.0)
	roll = p.get("roll", 0.012)
	drag = p.get("drag", 0.7)
	offroad = p.get("offroad", 0.0)
	has_abs = p.get("abs", true)
	tcs = p.get("tcs", 1.0)
	esc = p.get("esc", true)
	max_steer = deg_to_rad(p.get("max_steer", 34.0))
	steer_g = p.get("steer_g", 0.7)
	steer_time = p.get("steer_time", 0.55)
	wheel_turns = p.get("wheel_turns", 1.5)
	brake_g = p.get("brake_g", 1.0)
	handbrake_g = p.get("handbrake_g", 0.35)
	brake_delay = p.get("brake_delay", 0.0)
	brake_lag = p.get("brake_lag", 0.03)
	# Massa e centro de gravidade saem do que cada eixo pesa na balança.
	var moment := -extra_load * extra_z
	mass = -extra_load
	for a in axles:
		mass += float(a.load)
		moment += float(a.load) * float(a.z)
	com = Vector3(0, p.get("cg_h", 0.5), moment / mass)
	clearance = minf(0.22 if size.x < 2.0 else 0.32, com.y * 0.6)
	var sq := size * size / 12.0
	inertia = Vector3(sq.y + sq.z, sq.x + sq.z, sq.x + sq.y) * mass
	if moto:
		inertia = Vector3(0.26, 0.24, 0.075) * mass
	_build_wheels(p, axles, moto)


func _build_wheels(p: Dictionary, axles: Array[Dictionary], moto: bool) -> void:
	var w2 := pow(TAU * float(p.get("freq", 1.6)), 2.0)
	var zeta: float = p.get("damping", 0.42)
	droop = G / w2
	var total := 0.0
	var driven := 0.0
	var rear_sum := 0.0
	var rear_n := 0
	for a in axles:
		total += float(a.load)
		driven += float(a.get("drive", 0.0))
		if float(a.get("steer", 0.0)) == 0.0:
			rear_sum += float(a.z)
			rear_n += 1
	rear_z = rear_sum / maxi(rear_n, 1)
	wheelbase = maxf(rear_z - float(axles[0].z), 0.5)
	front_track = axles[0].get("track", 1.45)
	# Em dois eixos o freio segue a carga já transferida para a frente.
	var shift := com.y * minf(brake_g, grip) * 0.9 / wheelbase if axles.size() == 2 and rear_n == 1 else 0.0
	for i in axles.size():
		var a: Dictionary = axles[i]
		var per := 1 if moto else 2
		var share := float(a.load) / total
		if shift > 0.0:
			share = clampf(share + (shift if i == 0 else -shift), 0.12, 0.88)
		for s in per:
			var w := AxleWheel.new()
			w.axle = i
			w.side = 0.0 if moto else (-1.0 if s == 0 else 1.0)
			w.radius = a.r
			w.anchor = Vector3(w.side * float(a.get("track", 0.0)) * 0.5, w.radius, a.z)
			var m := float(a.load) / per
			w.static_load = m * G
			w.spring = m * w2
			w.damper = 2.0 * zeta * m * sqrt(w2)
			w.antiroll = 0.0 if moto else w.spring * float(p.get("antiroll", 0.3)) * (1.0 if i == 0 else 0.8)
			var heavy := 2.0 if a.get("dual", false) else 1.0
			w.inertia = (9.0 if moto else 14.0 + 0.012 * m) * heavy * w.radius * w.radius * 0.8
			w.steers = a.get("steer", 0.0)
			w.drive = float(a.get("drive", 0.0)) / (per * maxf(driven, 0.001))
			w.brake_max = brake_g * total * G * w.radius * share / per
			if not moto and w.steers == 0.0:
				w.park_max = handbrake_g * total * G * w.radius / (per * maxi(rear_n, 1))
			wheels.append(w)


## Aceleração lateral que o volante no fim do curso pede; em baixa é o batente.
func steer_limit(speed: float) -> float:
	var v2 := maxf(speed * speed, 0.01)
	return minf(atan(wheelbase * G * steer_g * grip / v2) + deg_to_rad(1.2), max_steer)


## Menor raio de giro, na trajetória do pneu dianteiro de fora (m).
func turning_radius() -> float:
	var inner := wheelbase / tan(max_steer) + front_track * 0.5
	return sqrt(inner * inner + wheelbase * wheelbase)
