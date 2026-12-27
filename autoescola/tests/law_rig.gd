class_name LawRig
extends RefCounted
## Sessão mínima para testar a fiscalização: malha em cruz e um veículo levado por
## roteiro (posição e velocidade diretas), sem física.

var tree: SceneTree
var session: Session
var v: SimVehicle
var law: LawMonitor


## Cruz: faixa 0 vem do sul (z=60 → 8), 1 sobe ao norte, 2 vira à direita (leste),
## 3 segue ao leste, 4 vira à esquerda, 5 segue a oeste, 6 é a mão contrária da 0.
static func cross(control := "stop", limit := 40.0) -> RoadNet:
	var x := 1.65
	return RoadNet.new().from_dict({
		"lanes": [
			{"id": 0, "road": "A", "pts": [[x, 0, 100], [x, 0, 8]], "limit": limit, "opposite": 6, "next": [7, 2, 4]},
			{"id": 1, "road": "A", "pts": [[x, 0, -8], [x, 0, -100]], "limit": limit, "next": []},
			{"id": 2, "pts": [[x, 0, 8], [2.4, 0, 4.4], [4.4, 0, 2.4], [8, 0, x]], "junction": 0, "turn": "right", "next": [3], "limit": limit},
			{"id": 3, "road": "B", "pts": [[8, 0, x], [100, 0, x]], "limit": limit},
			{"id": 4, "pts": [[x, 0, 8], [0.8, 0, 2.0], [-2.5, 0, -1.0], [-8, 0, -x]], "junction": 0, "turn": "left", "next": [5], "limit": limit},
			{"id": 5, "road": "B", "pts": [[-8, 0, -x], [-100, 0, -x]], "limit": limit},
			{"id": 6, "road": "A", "pts": [[-x, 0, 8], [-x, 0, 100]], "limit": limit, "opposite": 0},
			{"id": 7, "pts": [[x, 0, 8], [x, 0, -8]], "junction": 0, "next": [1], "limit": limit},
		],
		"stops": [{"lane": 0, "s": 88.0, "control": control, "group": "G", "junction": 0}],
		"junctions": [{"id": 0, "center": [0, 0, 0], "radius": 9, "control": control}],
		"lights": [{"junction": 0, "phases": [{"groups": ["G"], "green": 10, "yellow": 3, "all_red": 2}]}] if control == "light" else [],
		"crosswalks": [{"a": [-5, 0, -30], "b": [5, 0, -30], "width": 4, "lanes": [[1, 22.0]]}],
	})


func _init(t: SceneTree, net: RoadNet, moto := false) -> void:
	tree = t
	session = Session.new()
	session.config = {"kind": "simulado", "cat": "B", "map": "cidade", "vehicle": "hatch_manual"}
	session.net = net
	t.root.add_child(session)
	session.set_physics_process(false)
	v = SimVehicle.new()
	v.spec = {"size": [1.72, 1.49, 3.95], "physics": {"idle_rpm": 850, "redline": 6500, "gears": [1, 1, 1]}}
	v.kind = &"moto" if moto else &"car"
	v.freeze = true
	v.engine_on = true
	v.gear = 2
	v.rpm = 2000
	v.wheels_on_ground = 4
	v.handbrake = 0.0
	session.vehicle = v
	session.add_child(v)
	session.driver = PlayerDriver.new()
	session.add_child(session.driver)
	session.driver.setup(session, v)
	session.driver.set_physics_process(false)
	session.driver.set_physics_process(false)
	session.cabin = Cabin.new()
	session.cabin.setup(session)
	session.driver.prepare_all()
	v.headlight = 1
	law = LawMonitor.new()
	session.law = law
	session.add_child(law)
	put(Vector3(1.65, 0, 90), 0.0)
	law.setup(session)
	law.set_physics_process(false)
	session.running = true
	# Já saiu da vaga corretamente: os testes tratam do que vem depois.
	law._detectors[4]._parked = false


func put(p: Vector3, yaw: float) -> void:
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)


## Anda pelos pontos a `kmh`; `act` recebe a distância percorrida a cada passo.
func run(points: Array, kmh: float, act := Callable()) -> void:
	var step := LawMonitor.STEP
	var gone := 0.0
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d := (b - a).normalized()
		var n := maxi(int(a.distance_to(b) / (kmh / 3.6 * step)), 1)
		for k in n:
			put(a.lerp(b, float(k) / n), atan2(-d.x, -d.z))
			gone += a.distance_to(b) / n
			tick(kmh)
			if act.is_valid():
				act.call(gone)


func tick(kmh: float) -> void:
	v.speed_kmh = kmh
	v.forward_speed = kmh / 3.6
	v.linear_velocity = -v.global_basis.z * kmh / 3.6
	session.elapsed += LawMonitor.STEP
	session.driver._clock += LawMonitor.STEP
	session.driver._update_user()
	law._read(LawMonitor.STEP)
	for d in law._detectors:
		d.tick(law, LawMonitor.STEP)


func wait(seconds: float) -> void:
	for i in int(seconds / LawMonitor.STEP):
		tick(0.0)


func ids() -> Array:
	return law.records.map(func(r: Dictionary) -> String: return r.id)


func free_all() -> void:
	session.free()
