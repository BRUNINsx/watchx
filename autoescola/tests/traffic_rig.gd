class_name TrafficRig
extends RefCounted
## Sessão mínima para o trânsito: malha, registro e um observador parado fora da
## rua. Confere a cada décimo de segundo quem bateu e quem desobedeceu.

var tree: SceneTree
var session: Session
var traffic: TrafficSystem
var people: Node
var me := RoadUser.new()
var hits: Array[String] = []
var red: Array[String] = []
var ran_stop: Array[String] = []
var ran_agent: Array[String] = []   ## Passou com o agente mandando parar há mais de 3 s.
var hard := 0                       ## Amostras de freada acima de 3,2 m/s².
var run_over: Array[String] = []
var longest := 0.0                  ## Maior tempo parado sem motivo de regra.
var stuck := ""
var travelled := 0.0
var _last := {}                     ## carro -> [faixa, s, menor velocidade perto da linha]
var _touching := {}


func open(t: SceneTree, map: String, at: Vector3, traffic_level: float, peds := -1.0, sd := 7) -> void:
	tree = t
	session = Session.new()
	session.config = {"map": map, "traffic": traffic_level, "peds": peds, "seed": sd, "kind": "livre"}
	session.net = RoadNet.load_map(map)
	t.root.add_child(session)
	me.is_player = true
	me.parked = true
	me.pos = at
	me.forward = -(session.net.spots.exame_1 as Transform3D).basis.z if session.net.spots.has("exame_1") else Vector3.FORWARD
	session.users.add(me)
	traffic = TrafficSystem.new()
	session.add_child(traffic)
	session.traffic = traffic
	traffic.setup(session)
	if peds >= 0.0:
		people = load("res://src/people/people_system.gd").new()
		session.add_child(people)
		session.people = people
		people.setup(session)


func close() -> void:
	session.queue_free()
	await tree.process_frame


func run(seconds: float, each := Callable()) -> void:
	for i in int(seconds * 60.0):
		await tree.physics_frame
		if each.is_valid():
			each.call(1.0 / 60.0)
		if i % 6 == 0:
			watch()


func watch() -> void:
	var cars := traffic.cars
	for i in cars.size():
		var c := cars[i]
		travelled += c.v * 0.1
		if c.a < -3.2 and c.v > 1.0:
			hard += 1
		if c.stall > longest:
			longest = c.stall
			stuck = describe(c)
		_rules(c)
		for j in range(i + 1, cars.size()):
			var o := cars[j]
			if c.user.pos.distance_squared_to(o.user.pos) < pow(c.length + o.length, 2.0) and TrafficImpacts.boxes_touch(c.user, o.user, -0.05):
				_hit(c.id * 10000 + o.id, "%s x %s" % [describe(c), describe(o)])
	for u in session.users.list:
		if u.kind == &"ped" and u.crossing:
			for c in cars:
				if c.v > 0.3 and TrafficImpacts.boxes_touch(c.user, u, 0.0):
					run_over.append("%s t=%.0f" % [describe(c), traffic.clock])


func _hit(key: int, text: String) -> void:
	if not _touching.has(key):
		_touching[key] = true
		hits.append("t=%.0f %s" % [traffic.clock, text])


func _rules(c: TrafficCar) -> void:
	var was: Array = _last.get(c, [-1, 0.0, 99.0])
	var slow: float = was[2] if was[0] == c.lane_id else 99.0
	for st: Dictionary in session.net.stops_of(c.lane_id):
		if st.s - c.lane_s < 3.0 and st.s - c.lane_s > -0.1:
			slow = minf(slow, c.v)
	if was[0] >= 0 and not c.emergency:
		for st: Dictionary in session.net.stops_of(was[0]):
			var over: bool = was[1] < st.s and (c.lane_id != was[0] and session.net.lanes[c.lane_id].junction >= 0 or c.lane_id == was[0] and c.lane_s >= st.s)
			if over and st.control == &"light" and session.net.light(st.group) == &"red":
				red.append("t=%.0f %s" % [traffic.clock, describe(c)])
			if over and traffic.agent_held(was[0]) > 3.0:
				ran_agent.append("t=%.0f %s" % [traffic.clock, describe(c)])
			if over and st.control == &"stop" and minf(slow, was[2]) > 0.1:
				ran_stop.append("t=%.0f %s" % [traffic.clock, describe(c)])
	_last[c] = [c.lane_id, c.lane_s, slow]


func describe(c: TrafficCar) -> String:
	var k := c.cross
	return "#%d %s faixa %d s=%.0f v=%.1f d=%.1f modo %d %s pos %s cruz %s vez %s" % [c.id, c.vehicle_id, c.lane_id, c.lane_s, c.v, c.d, c.mode, c.stop_reason, c.user.pos.round(), str(k.junction) if k else "-", str(k.granted) if k else "-"]
