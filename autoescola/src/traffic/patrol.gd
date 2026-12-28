class_name Patrol
extends RefCounted
## Viatura fictícia da fiscalização: às vezes circula no trânsito, às vezes fica
## numa vaga à vista com as luzes ligadas. Só uma por vez.

const MODEL := "hatch_manual"
const GONE := 130.0

var sys: TrafficSystem
var car: TrafficCar
var _next := 12.0


func setup(s: TrafficSystem) -> void:
	sys = s


## Chamado junto com a arrumação do trânsito (2 a 3 vezes por segundo).
func step(dt: float) -> void:
	if car:
		if car.body == null:          # saiu com o trânsito
			_forget()
		elif car.user.parked and car.user.pos.distance_to(sys.focus) > GONE and not sys.pool.seen(car.user.pos):
			sys.parked.remove_guest(car)
			_forget()
		return
	_next -= dt
	if _next <= 0.0:
		_next = 6.0                   # sem lugar agora: tenta de novo logo
		if sys.rng.randf() < 0.5:
			cruise()
		else:
			stand()


func _forget() -> void:
	car = null
	_next = sys.rng.randf_range(35.0, 100.0)


## Entra no trânsito, fora da vista. Sem emergência, anda como todo mundo.
func cruise() -> bool:
	var c := sys.pool.make(MODEL, &"car")
	c.set_profile(&"cauteloso", sys.rng)
	if not sys.pool.spawn(false, c):
		return false
	_dress(c, false)
	return true


## Para numa vaga livre ao lado da via, à frente do jogador.
func stand() -> bool:
	var best: Dictionary = {}
	var gap := INF
	var room := TrafficPool.size_of(MODEL).z + 0.6
	for p in sys.net.parking:
		if not p.get("free", true) or p.get("kind", "") != "parallel" or p.get("reserved", "") != "" or float(p.len) < room or sys.parking.is_goal(String(p.id)):
			continue
		var to := (p.pos as Vector3) - sys.focus
		var far := to.length()
		if far < 35.0 or far > 110.0 or to.dot(sys.focus_dir) < 0.0 or far > gap or sys.pool.seen(p.pos) or not _empty(p.pos):
			continue
		gap = far
		best = p
	if best.is_empty():
		return false
	var c := sys.pool.make(MODEL, &"car")
	c.rest_at(Transform3D(Basis(Vector3.UP, float(best.yaw)), best.pos), TrafficCar.Mode.PARKED)
	c.user.parked = true
	sys.parked.add_guest(c)
	_dress(c, true)
	return true


func _empty(pos: Vector3) -> bool:
	for u in sys.road:
		if u.pos.distance_squared_to(pos) < 25.0:
			return false
	return true


func _dress(c: TrafficCar, working: bool) -> void:
	car = c
	ServiceKit.dress(c.body, &"viatura", working)
	if c.body.rider:
		var look := PersonLook.agent()
		look.hat = ""
		c.body.rider.set_look(look)
