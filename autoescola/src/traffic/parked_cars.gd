class_name ParkedCars
extends RefCounted
## Carros já estacionados nas vagas que o mapa marca como ocupadas. Só os mais
## próximos existem; os corpos vêm do mesmo estoque do trânsito.

const RANGE := 85.0
const SMALL := ["hatch_manual", "compacto", "sedan_auto", "suv_hibrido", "perua", "eletrico"]

var sys: TrafficSystem
var _slots: Array[Dictionary] = []
var _cars := {}                     ## índice da vaga -> TrafficCar
var limit := 14
var guests: Array[TrafficCar] = []  ## Parados postos por outro sistema (viatura).


func setup(s: TrafficSystem) -> void:
	sys = s
	for p in s.net.parking:
		if not p.get("free", true):
			_slots.append(p)
	limit = maxi(8, int(Quality.car_limit() * 0.8))


## Mantém ocupadas as vagas mais próximas do jogador.
func refresh() -> void:
	var near: Array = []
	for i in _slots.size():
		var d := (_slots[i].pos as Vector3).distance_squared_to(sys.focus)
		if d < RANGE * RANGE:
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), limit))
	var keep := {}
	for n: Array in near:
		keep[n[1]] = true
	for i: int in _cars.keys():
		if not keep.has(i) and not (_cars[i] as TrafficCar).body.knocked:
			_drop(i)
	for i: int in keep:
		if not _cars.has(i):
			_put(i)


func _put(i: int) -> void:
	var slot := _slots[i]
	var pos: Vector3 = slot.pos
	var u := sys.player.user
	if u and u.pos.distance_squared_to(pos) < 25.0:
		return
	var id := _vehicle_for(slot, i)
	if id.is_empty():
		return
	var c := sys.pool.make(id, &"car")
	c.id = i * 31 + 5               # mesma vaga, mesmo carro
	var xf := Transform3D(Basis(Vector3.UP, float(slot.yaw)), pos)
	c.rest_at(xf, TrafficCar.Mode.PARKED)
	c.user.parked = true
	_cars[i] = c
	sys.session.users.add(c.user)
	sys.pool.body_for(c)


func _vehicle_for(slot: Dictionary, i: int) -> String:
	for k in SMALL.size():
		var id: String = SMALL[(i * 5 + k) % SMALL.size()]
		var size := TrafficPool.size_of(id)
		if size.z < float(slot.get("len", 5.0)) - 0.5 and size.x < float(slot.get("width", 2.2)) + 0.1:
			return id
	return ""


func _drop(i: int) -> void:
	var c: TrafficCar = _cars[i]
	sys.session.users.remove(c.user)
	sys.pool.recycle(c.body)
	_cars.erase(i)


func all() -> Array:
	return _cars.values() + guests


func add_guest(c: TrafficCar) -> void:
	guests.append(c)
	sys.session.users.add(c.user)
	sys.pool.body_for(c)


func remove_guest(c: TrafficCar) -> void:
	guests.erase(c)
	sys.session.users.remove(c.user)
	sys.pool.recycle(c.body)


func clear_around(pos: Vector3, radius: float) -> void:
	for i: int in _cars.keys():
		if (_cars[i] as TrafficCar).user.pos.distance_squared_to(pos) < radius * radius:
			_drop(i)
	for i in range(guests.size() - 1, -1, -1):
		if guests[i].user.pos.distance_squared_to(pos) < radius * radius:
			remove_guest(guests[i])
