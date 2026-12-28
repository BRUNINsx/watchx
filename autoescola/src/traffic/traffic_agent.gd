class_name TrafficAgent
extends Node3D
## Agente de trânsito comandando um cruzamento com o semáforo em amarelo
## piscante. Usa três gestos do Anexo II do CTB: braço erguido (todos param),
## braço(s) na horizontal (para quem vem cortando a direção deles) e antebraço
## agitado (seguir). A ordem dele vale mais que semáforo e placa (art. 89, I).

const HOLD := 4.5                   ## Todos parados, o cruzamento esvazia (s).
const GO := 17.0
const CALL := 5.0                   ## Começo do GO: chama os motoristas com o braço (s).
const CLEAR := 2.2                  ## Folga mínima até o eixo de qualquer trajeto (m).
const REACH := 5.0                  ## No máximo a esta distância do centro.

var junction := -1
var axis := 0                       ## Quem anda: 0 = primeiro eixo, 1 = o que o corta.
var holding := true                 ## Braço erguido.
var walker: Walker
var human: Human
var _net: RoadNet
var _main := Vector3.FORWARD
var _spot := Vector3.ZERO
var _t := 0.0
var _held := PackedFloat32Array([0.0, 0.0])


## Lugar seguro para ficar em pé no meio do cruzamento; INF se não houver.
static func place_in(net: RoadNet, j: int) -> Vector3:
	var center: Vector3 = net.junctions[j].center
	var best := Vector3.INF
	var score := INF
	for ix in range(-10, 11):
		for iz in range(-10, 11):
			var p := center + Vector3(ix, 0, iz) * 0.5
			var far := p.distance_to(center)
			if far > REACH or far >= score:
				continue
			var free := true
			for l in net.lanes:
				if l.junction == j and l.project(p).z < CLEAR * CLEAR:
					free = false
					break
			for c in net.crosswalks:
				if free and Geometry3D.get_closest_point_to_segment(p, c.a, c.b).distance_to(p) < float(c.width) * 0.5 + 0.4:
					free = false
			if free:
				best = p
				score = far
	return best


func setup(net: RoadNet, j: int, at: Vector3) -> void:
	_net = net
	junction = j
	_spot = at
	for st in net.stops:
		if st.junction == j:
			var l := net.lanes[st.lane]
			_main = _flat(l.dir(l.length))
			break


## O boneco entra depois, quando os pedestres da sessão já existem.
func appear(people: PeopleSystem) -> void:
	if people:
		walker = people.post(_spot, _facing(), PersonLook.agent())
		human = walker.human
	else:
		human = Human.create(PersonLook.agent())
		add_child(human)
		human.global_transform = Transform3D(Basis.looking_at(_facing(), Vector3.UP), _spot)


## Foi derrubado ou tirado de cena: o semáforo volta ao normal.
func gone() -> bool:
	return walker != null and (walker.human == null or not walker.on_feet())


func step(dt: float) -> void:
	_t += dt
	if _t > (HOLD if holding else GO):
		_t = 0.0
		if holding:
			holding = false
		else:
			holding = true
			axis = 1 - axis
	for i in 2:
		_held[i] = _held[i] + dt if holding or i != axis else 0.0
	if human == null or gone():
		return
	var turn := _facing()
	if walker:
		walker.facing = _swing(walker.facing, turn, dt)
	else:
		human.global_basis = Basis.looking_at(_swing(-human.global_basis.z, turn, dt), Vector3.UP)
	if holding:
		human.play(&"arm_up")
		human.gaze = 0.0
	else:
		human.play(&"arm_call" if _t < CALL else &"arms_wide")
		human.gaze = -1.1 if fmod(_t, 5.0) < 2.5 else 1.1


static func _swing(from: Vector3, to: Vector3, dt: float) -> Vector3:
	var a := from.signed_angle_to(to, Vector3.UP)
	return from.rotated(Vector3.UP, clampf(a, -2.6 * dt, 2.6 * dt)).normalized()


## De lado para quem anda: assim os braços apontam na direção do fluxo.
func _facing() -> Vector3:
	return _main.cross(Vector3.UP) if axis == 0 else _main


func axis_of(dir: Vector3) -> int:
	return 0 if absf(_flat(dir).dot(_main)) > 0.7 else 1


## Ordem para quem chega andando na direção `dir`: &"stop" ou &"go".
func order(dir: Vector3) -> StringName:
	return &"stop" if holds(dir) else &"go"


func holds(dir: Vector3) -> bool:
	return holding or axis_of(dir) != axis


## Há quantos segundos a ordem de parar vale para essa direção (0 = pode seguir).
func held_for(dir: Vector3) -> float:
	return _held[axis_of(dir)]


## Segundos que o pedestre tem para atravessar na direção `dir` (0 = espere).
func walk_left(dir: Vector3) -> float:
	return 0.0 if holds(dir) else GO - _t + HOLD - 0.5


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z).normalized()
