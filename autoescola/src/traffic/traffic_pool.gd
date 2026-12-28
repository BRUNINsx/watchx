class_name TrafficPool
extends RefCounted
## Quais veículos aparecem, onde nascem e quando somem. Reaproveita os corpos.

## id do catálogo, classe, peso no sorteio.
const FLEET := [
	["hatch_manual", &"car", 16.0], ["compacto", &"car", 14.0], ["sedan_auto", &"car", 13.0], ["suv_hibrido", &"car", 10.0],
	["picape_diesel", &"car", 7.0], ["perua", &"car", 6.0], ["furgao", &"car", 5.0], ["eletrico", &"car", 4.0], ["esportivo", &"car", 1.5],
	["moto_street", &"moto", 7.0], ["scooter", &"moto", 4.0], ["motoneta", &"moto", 3.0], ["bicicleta", &"bike", 5.0],
	["onibus_urbano", &"bus", 3.0], ["micro_onibus", &"bus", 1.5], ["caminhao_leve", &"truck", 3.0], ["caminhao_toco", &"truck", 1.5],
]
const BIKE_SIZE := Vector3(0.6, 1.7, 1.75)
const NEAR := 45.0                  ## Colisão e modelo bom até aqui.
const GONE := 190.0                 ## Além disto some.

var sys: TrafficSystem
var _free := {}                     ## id -> Array[TrafficBody]
var _next_id := 1
var _lanes := PackedInt32Array()    ## Faixas onde pode nascer alguém.
var _close := PackedInt32Array()    ## As que passam perto do jogador.
var _close_at := Vector3.INF
var _ray := PhysicsRayQueryParameters3D.new()


func setup(s: TrafficSystem) -> void:
	sys = s
	for l in s.net.lanes:
		if l.junction < 0 and l.length > 18.0 and l.kind != &"bus" and not s.graph.dead[l.id]:
			_lanes.append(l.id)
	_ray.collision_mask = Layers.WORLD


static func size_of(id: String) -> Vector3:
	if id == "bicicleta":
		return BIKE_SIZE
	var s: Array = Catalog.get_def("vehicles", id).get("size", [1.7, 1.5, 4.0])
	return Vector3(s[0], s[1], s[2])


func body_for(c: TrafficCar) -> void:
	var list: Array = _free.get_or_add(c.vehicle_id, [])
	var b: TrafficBody
	if list.is_empty():
		b = TrafficBody.new()
		b.setup(c.vehicle_id, c.kind, size_of(c.vehicle_id))
		sys.add_child(b)
	else:
		b = list.pop_back()
	b.attach(c, sys.rng)


func recycle(b: TrafficBody) -> void:
	b.detach()
	(_free.get_or_add(b.vehicle_id, []) as Array).append(b)


## Cria o carro (sem corpo) já com perfil e medidas.
func make(id: String, kind: StringName) -> TrafficCar:
	var c := TrafficCar.new()
	c.id = _next_id
	_next_id += 1
	c.vehicle_id = id
	c.kind = kind
	c.user.kind = kind
	c.set_size(size_of(id))
	c.set_profile(DriverProfile.pick(sys.rng), sys.rng)
	return c


func remove(c: TrafficCar) -> void:
	sys.mind.rules.drop(c)
	if c.body:
		recycle(c.body)
	sys.session.users.remove(c.user)
	sys.cars.erase(c)
	if sys.emergency_car == c:
		sys.emergency_car = null


## Alguém na tela veria este ponto? Névoa, distância e prédios escondem.
func seen(pos: Vector3) -> bool:
	var eye := sys.focus
	var dist := eye.distance_to(pos)
	if dist > minf(Climate.visibility() * 1.1, 175.0):
		return false
	var cam := sys.get_viewport().get_camera_3d()
	if cam == null:
		return dist < 35.0 or (pos - eye).dot(sys.focus_dir) > 0.4 * dist and dist < 110.0
	if dist < 22.0:
		return true
	if not cam.is_position_in_frustum(pos + Vector3.UP):
		return false
	_ray.from = cam.global_position
	_ray.to = pos + Vector3.UP * 1.4
	return sys.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## Tenta pôr mais um na rua. `first`: povoando antes de a tela clarear.
## `given`: veículo já pronto, em vez de sortear.
func spawn(first: bool, given: TrafficCar = null) -> bool:
	if _close_at.distance_squared_to(sys.focus) > 900.0:
		_close_at = sys.focus
		_close.clear()
		for id in _lanes:
			var l := sys.net.lanes[id]
			if l.point(l.length * 0.5).distance_to(sys.focus) < 140.0 + l.length * 0.5:
				_close.append(id)
	if _close.is_empty():
		return false
	for i in 14:
		var l := sys.net.lanes[_close[sys.rng.randi() % _close.size()]]
		var s := sys.rng.randf_range(6.0, l.length - 4.0)
		var p := l.point(s)
		var dist := p.distance_to(sys.focus)
		if dist > GONE - 30.0 or dist < (28.0 if first else 45.0) or not first and seen(p):
			continue
		if not _room(p, 17.0):
			continue
		if given:
			if l.kind == &"bike":
				continue
			return place(given, l.id, s, first)
		var pick := _pick_vehicle(l)
		if pick.is_empty():
			continue
		return place(make(pick[0], pick[1]), l.id, s, first)
	return false


## Põe o carro na faixa, já andando no embalo da via.
func place(c: TrafficCar, lane_id: int, s: float, moving := true) -> bool:
	var l := sys.net.lanes[lane_id]
	c.path = CarPath.new()
	c.path.begin(sys.net, lane_id)
	while c.path.starts[0] > s - c.length - 2.0:
		var before := sys.net.lanes[c.path.ids[0]].prev
		if before.is_empty():
			break
		c.path.prepend(before[sys.rng.randi() % before.size()])
	c.x = s
	c.mode = TrafficCar.Mode.DRIVE
	sys.mind.extend(c)
	sys.mind.rules.track(c)
	var line := c.cross.line_x - c.x if c.cross else 99.0
	c.v = minf(l.limit / 3.6 * c.desire * 0.7, sqrt(maxf(line - 6.0, 0.0) * 2.4)) if moving else 4.0
	if c.kind == &"bike":
		c.v = minf(c.v, 4.0)
		c.d = maxf(l.width * 0.5 - 0.7, 0.0) if l.kind != &"bike" else 0.0
		c.dr = c.d
	c.d_goal = c.d
	c.think_t = sys.rng.randf() * 0.1
	c.place()
	sys.session.users.add(c.user)
	sys.cars.append(c)
	body_for(c)
	c.body.set_near(c.user.pos.distance_squared_to(sys.focus) < NEAR * NEAR)
	return true


func _room(p: Vector3, radius: float) -> bool:
	for u in sys.road:
		if u.kind != &"ped" and not u.parked and u.pos.distance_squared_to(p) < radius * radius:
			return false
	return true


func _pick_vehicle(l: RoadLane) -> Array:
	if l.kind == &"bike":
		return FLEET[12]
	var big := l.width >= 3.2 and l.limit >= 40.0
	var total := 0.0
	for f: Array in FLEET:
		total += f[2]
	for i in 6:
		var r := sys.rng.randf() * total
		for f: Array in FLEET:
			r -= f[2]
			if r <= 0.0:
				if f[1] in [&"bus", &"truck"] and (not big or _count_big() >= 3):
					break
				if f[1] == &"bike" and l.limit > 50.0:
					break
				return f
	return []


func _count_big() -> int:
	var n := 0
	for c in sys.cars:
		if c.length > 6.0:
			n += 1
	return n


## Liga e desliga colisão com a distância e tira de cena quem ficou para trás.
func tidy() -> void:
	for i in range(sys.cars.size() - 1, -1, -1):
		var c := sys.cars[i]
		var d := c.user.pos.distance_to(sys.focus)
		if c.body:
			c.body.show_people(d)
			if d < NEAR and not c.body.is_near():
				c.body.set_near(true)
			elif d > NEAR + 10.0 and c.body.is_near() and not c.body.knocked:
				c.body.set_near(false)
		var stuck := c.stall > 120.0 or c.mode == TrafficCar.Mode.KNOCKED
		if d > GONE or d > (40.0 if stuck else 140.0) and not seen(c.user.pos):
			remove(c)
