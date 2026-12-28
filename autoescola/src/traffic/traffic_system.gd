class_name TrafficSystem
extends Node3D
## Trânsito da sessão: motoristas por IA em volta do jogador, carros
## estacionados, semáforos, radares e ambulância. `config.traffic` (0..1) é a
## densidade; em 0 só os semáforos e os estacionados funcionam.

var session: Session
var net: RoadNet
var graph := LaneGraph.new()
var lights := TrafficLights.new()
var junctions := JunctionControl.new()
var mind := CarMind.new()
var pool := TrafficPool.new()
var parked := ParkedCars.new()
var parking := CarParking.new()
var impacts := TrafficImpacts.new()
var cameras := SpeedCameras.new()
var patrol := Patrol.new()
var player := PlayerWatch.new()
var road: Array[RoadUser] = []      ## Todos na via, mais os blocos do reboque do jogador.
var horn := StreetHorn.new()
var rng := RandomNumberGenerator.new()

var cars: Array[TrafficCar] = []
var emergency_car: TrafficCar
var people_on: Array[Array] = []    ## Faixa de pedestre -> quem espera ou atravessa.
var loose_people: Array[RoadUser] = []   ## Na pista, fora da faixa.
var clock := 0.0
var last_honk := -INF
var focus := Vector3.ZERO           ## Em volta de onde o trânsito existe.
var focus_dir := Vector3.FORWARD
var density := 0.0
var _slow := 0.0
var _look := 0.0
var _surprise := 40.0


func setup(s: Session) -> void:
	session = s
	net = s.net
	process_physics_priority = 5          # depois do jogador, antes do que lê os registros
	rng.seed = int(s.config.get("seed", randi())) + 77
	density = clampf(float(s.config.get("traffic", 0.0)), 0.0, 1.0)
	graph.setup(net)
	lights.setup(net)
	people_on.resize(net.crosswalks.size())
	for i in people_on.size():
		people_on[i] = []
	junctions.net = net
	junctions.graph = graph
	junctions.lights = lights
	junctions.cars = cars
	junctions.player = player
	junctions.people = people_on
	mind.setup(self)
	pool.setup(self)
	parked.setup(self)
	parking.setup(self)
	impacts.setup(self)
	cameras.setup(self)
	patrol.setup(self)
	add_child(horn)
	_watch(0.1)
	# O robô das aulas e do exame ainda não lê gestos: lá, só se a sessão pedir.
	if s.config.get("agents", s.config.get("kind", "") == "livre" and density > 0.0):
		_post_agents(2)
	parked.refresh()
	for i in target() * 3:
		if cars.size() < target():
			pool.spawn(true)


## Quantos veículos devem estar andando agora.
func target() -> int:
	return int(round(Quality.car_limit() * density))


## Veículos do trânsito em movimento (os estacionados não contam).
func count() -> int:
	return cars.size()


func _physics_process(dt: float) -> void:
	clock += dt
	lights.step(dt)
	_look += dt
	if _look >= 0.05:
		_watch(_look)
		_look = 0.0
	_direct(dt)
	for c in cars:
		_drive(c, dt)
	impacts.step(dt)
	cameras.step(dt)
	if density > 0.0:
		parking.step(dt)
		_surprises(dt)
	_slow += dt
	if _slow > 0.4:
		_slow = 0.0
		pool.tidy()
		parked.refresh()
		if density > 0.0:
			patrol.step(0.4)
		if cars.size() < target():
			pool.spawn(false)


func _drive(c: TrafficCar, dt: float) -> void:
	if c.mode == TrafficCar.Mode.KNOCKED:
		return
	c.think_t -= dt
	if c.think_t <= 0.0:
		var d := c.user.pos.distance_squared_to(focus)
		var every := 0.05 if d < 1600.0 else (0.1 if d < 10000.0 else 0.18)
		var push := parking.drive(c, every)
		if c.mode == TrafficCar.Mode.DRIVE:
			mind.think(c, every)
			c.a = minf(c.a, push)
		c.think_t += every
	match c.mode:
		TrafficCar.Mode.DRIVE:
			c.move(dt)
		TrafficCar.Mode.PARKING:
			parking.reverse(c, dt)
		TrafficCar.Mode.PARKED:
			c.user.signal_side = c.sig if c.park_t < 0.0 else 0
	if c.body:
		c.body.sync(dt)


## Lê o jogador e as pessoas uma vez para todos os motoristas.
func _watch(dt: float) -> void:
	player.update(net, session.users.player, dt)
	road = session.users.list
	if not player.tail.parts.is_empty():
		road = road.duplicate()
		road.append_array(player.tail.parts)
	if session.users.player:
		focus = session.users.player.pos
		focus_dir = session.users.player.forward
	for list in people_on:
		list.clear()
	loose_people.clear()
	for u in session.users.list:
		if u.kind != &"ped":
			continue
		if u.crosswalk >= 0 and u.crosswalk < people_on.size() and (u.crossing or u.waiting):
			people_on[u.crosswalk].append(u)
		elif u.crossing:
			loose_people.append(u)


## Freada por imprevisto de quem vai à frente: rara, e só se o jogador guarda
## distância para reagir. É o que ensina a não andar colado.
func _surprises(dt: float) -> void:
	_surprise -= dt
	if _surprise > 0.0:
		return
	_surprise = rng.randf_range(45.0, 110.0)
	for c in cars:
		if c.v > 6.0 and c.cross == null or c.cross and c.cross.line_x - c.x > 30.0 and c.v > 6.0:
			var gap := c.rear_x() - c.path.project(focus, c.x - 60.0, c.x).x if c.user.pos.distance_squared_to(focus) < 3600.0 else 99.0
			if player.user == null or gap > player.user.half_len + maxf(player.speed, 0.0) * 1.5 + 4.0 or gap < 0.0:
				c.surprise = rng.randf_range(0.7, 1.4)
				return


# --- Agentes de trânsito -------------------------------------------------------------

func _post_agents(many: int) -> void:
	var order: Array = net.lights.map(func(l: Dictionary) -> int: return int(l.junction))
	for i in range(order.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var keep: int = order[i]
		order[i] = order[k]
		order[k] = keep
	for j: int in order:
		if junctions.agents.size() < many:
			post_agent(j)


func _direct(dt: float) -> void:
	for j: int in junctions.agents.keys():
		var a: TrafficAgent = junctions.agents[j]
		if a.human == null:
			a.appear(session.people as PeopleSystem)
		a.step(dt)
		if a.gone():
			junctions.agents.erase(j)
			lights.flashing.erase(j)
			a.queue_free()


# --- API ---------------------------------------------------------------------------

## Ambulância com sirene vindo por trás do jogador. false se não houver por onde.
func spawn_emergency() -> bool:
	if emergency_car or player.lane < 0:
		return false
	var back := PackedInt32Array([player.lane])
	var dist := player.s
	while dist < 75.0:
		var before := net.lanes[back[0]].prev
		if before.is_empty():
			return false
		var pick := before[rng.randi() % before.size()]
		back.insert(0, pick)
		dist += net.lanes[pick].length
	var c := pool.make("furgao", &"car")
	c.emergency = true
	c.user.emergency = true
	c.accel_max = 2.6
	c.patience = 0.5
	c.headway = 1.1
	c.limit = 14.0
	if not pool.place(c, back[0], maxf(dist - 75.0, 1.0) if back.size() > 1 else 1.0):
		return false
	# Segue a mesma rua do jogador até depois dele.
	c.path.begin(net, back[0])
	for i in range(1, back.size()):
		c.path.append(back[i])
	mind.rules.drop(c)
	mind.extend(c)
	mind.rules.track(c)
	c.place()
	c.v = 9.0
	ServiceKit.dress(c.body, &"ambulancia")
	emergency_car = c
	return true


## Tira os NPCs de perto (o jogador vai ser recolocado ali).
func clear_around(pos: Vector3, radius: float) -> void:
	for i in range(cars.size() - 1, -1, -1):
		if cars[i].user.pos.distance_to(pos) < radius + cars[i].length * 0.5:
			parking.forget(cars[i])
			pool.remove(cars[i])
	# Vizinhos de vaga fazem parte do exercício: só sai quem está em cima do lugar.
	parked.clear_around(pos, minf(radius, 2.5))


## Põe um agente no cruzamento e deixa o semáforo em amarelo piscante. null se não
## houver lugar seguro para ele ficar.
func post_agent(junction: int) -> TrafficAgent:
	if junctions.agents.has(junction):
		return junctions.agents[junction]
	var at := TrafficAgent.place_in(net, junction)
	if at == Vector3.INF:
		return null
	var a := TrafficAgent.new()
	add_child(a)
	a.setup(net, junction, at)
	junctions.agents[junction] = a
	lights.flashing[junction] = true
	return a


## Agente comandando o cruzamento, ou null.
func agent_at(junction: int) -> TrafficAgent:
	return junctions.agents.get(junction)


## Ordem do agente para quem chega pela faixa: &"stop", &"go" ou &"" (sem agente).
func agent_order(lane_id: int) -> StringName:
	var a := _agent_ahead(lane_id)
	return a.order(_heading(lane_id)) if a else &""


## Há quantos segundos o agente manda esta faixa parar (0 = não manda).
func agent_held(lane_id: int) -> float:
	var a := _agent_ahead(lane_id)
	return a.held_for(_heading(lane_id)) if a else 0.0


func _agent_ahead(lane_id: int) -> TrafficAgent:
	for st: Dictionary in net.stops_of(lane_id):
		if junctions.agents.has(st.junction):
			return junctions.agents[st.junction]
	return null


func _heading(lane_id: int) -> Vector3:
	return net.lanes[lane_id].dir(net.lanes[lane_id].length)
