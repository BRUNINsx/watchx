class_name TrafficImpacts
extends RefCounted
## Batida do jogador num NPC: um instante antes do toque o corpo vira rígido e
## solto, para o impacto ser físico dos dois lados. Batida leve, o motorista
## espera e segue; forte, fica parado com o pisca-alerta.

const RESUME_AFTER := 7.0

var sys: TrafficSystem
var _hurt := {}                     ## TrafficCar -> [tempo parado, foi leve]


func setup(s: TrafficSystem) -> void:
	sys = s


func step(dt: float) -> void:
	var p := sys.player.user
	if p:
		_near(p, dt)
		for t in sys.player.tail.parts:
			_near(t, dt)
	for c: TrafficCar in _hurt.keys():
		if c.body == null:
			_hurt.erase(c)
			continue
		_follow_body(c, dt)


func _near(p: RoadUser, dt: float) -> void:
	for c in sys.cars:
		_check(c, p, dt)
	for c: TrafficCar in sys.parked.all():
		_check(c, p, dt)


func _check(c: TrafficCar, p: RoadUser, dt: float) -> void:
	if c.body == null or c.body.knocked or c.user.pos.distance_squared_to(p.pos) > (p.half_len + c.length + 1.0) * (p.half_len + c.length + 1.0):
		return
	var rel := p.vel - c.user.vel
	var speed := rel.length()
	if speed < 0.5 or not boxes_touch(p, c.user, speed * dt * 1.6 + 0.03):
		return
	c.body.knock()
	sys.mind.rules.drop(c)
	sys.parking.forget(c)
	c.rest_at(c.user.node.global_transform, TrafficCar.Mode.KNOCKED)
	c.user.parked = false
	_hurt[c] = [0.0, speed < 4.0 and c.path != null]


## Retângulos no chão se tocam? (eixos separadores)
static func boxes_touch(a: RoadUser, b: RoadUser, grow: float) -> bool:
	if absf(a.pos.y - b.pos.y) > 2.5:
		return false
	var d := b.pos - a.pos
	var ar := a.forward.cross(Vector3.UP)
	var br := b.forward.cross(Vector3.UP)
	for axis: Vector3 in [a.forward, ar, b.forward, br]:
		var reach := absf(a.forward.dot(axis)) * a.half_len + absf(ar.dot(axis)) * a.half_width \
			+ absf(b.forward.dot(axis)) * b.half_len + absf(br.dot(axis)) * b.half_width
		if absf(d.dot(axis)) > reach + grow:
			return false
	return true


func _follow_body(c: TrafficCar, dt: float) -> void:
	var b := c.body
	var xf := b.global_transform
	c.fixed = xf
	c.user.pos = xf.origin
	var f := -xf.basis.z
	c.user.forward = Vector3(f.x, 0, f.z).normalized() if absf(f.y) < 0.9 else c.user.forward
	c.user.vel = b.linear_velocity
	c.v = b.linear_velocity.length()
	c.a = 0.0
	var state: Array = _hurt[c]
	state[0] = state[0] + dt if b.at_rest() else 0.0
	if state[1] and state[0] > RESUME_AFTER and xf.basis.y.y > 0.98:
		_resume(c, state)


## Volta a dirigir de onde ficou, se ainda está sobre a rota e virado para ela.
func _resume(c: TrafficCar, state: Array) -> void:
	var front := c.user.pos + c.user.forward * c.wheelbase * 0.5
	var rear := c.user.pos - c.user.forward * c.wheelbase * 0.5
	var pf := c.path.project(front, c.x - 25.0, c.x + 25.0)
	var pr := c.path.project(rear, c.x - 25.0, c.x + 25.0)
	if pf.z > 9.0 or pf.x - pr.x < c.wheelbase * 0.8 or c.path.dir(pf.x).dot(c.user.forward) < 0.85:
		state[1] = false
		return
	c.x = pf.x + c.overhang
	c.d = pf.y
	c.dr = pr.y
	c.mode = TrafficCar.Mode.DRIVE
	c.v = 0.0
	c.body.knocked = false
	c.body.freeze = true
	c.stall = 0.0
	_hurt.erase(c)
	c.place()
