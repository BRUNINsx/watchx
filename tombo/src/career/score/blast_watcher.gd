class_name BlastWatcher
extends RefCounted
## Explosões: quantas em cadeia e a que distância cada carro foi parar.

const CHAIN_GAP := 3.5
const THROW_RADIUS := 16.0
const MIN_FLIGHT := 8.0
const MAX_TIME := 7.0

class Flight:
	var car: Vehicle
	var from: Vector3
	var time := 0.0
	var left_ground := false

var score: ScoreSystem
var _chain := 0
var _chain_left := 0.0
var _flights: Array[Flight] = []
var _probe := GroundProbe.new(Layers.WORLD | Layers.PROPS)


func _init(owner: ScoreSystem) -> void:
	score = owner


func reset() -> void:
	_chain = 0
	_chain_left = 0.0
	_flights.clear()


## Enquanto um carro voa, a tentativa não acabou.
func busy() -> bool:
	return not _flights.is_empty()


func on_blast(info: Impact) -> void:
	_chain = _chain + 1 if _chain_left > 0.0 else 1
	_chain_left = CHAIN_GAP
	score.metric_add(&"explosions", 1.0)
	score.metric_max(&"explosion_chain", _chain)
	if is_instance_valid(info.source) and info.source is Vehicle:
		score.metric_add(&"cars_exploded", 1.0)
	if _chain > 1:
		score.award("blastchain%d" % _chain, "Reação em cadeia x%d" % _chain, 130.0 * minf(_chain, 12.0))
	for n: Node in score.get_tree().get_nodes_in_group(&"vehicles"):
		var car := n as Vehicle
		# O salto do carro do jogador é do VehicleTracker.
		if car == null or car == score.game.vehicle or car.global_position.distance_to(info.position) > THROW_RADIUS:
			continue
		if _flights.any(func(f: Flight) -> bool: return f.car == car):
			continue
		var f := Flight.new()
		f.car = car
		f.from = car.global_position
		_flights.append(f)


func step(delta: float) -> void:
	_chain_left -= delta
	for i in range(_flights.size() - 1, -1, -1):
		var f := _flights[i]
		if not is_instance_valid(f.car):
			_flights.remove_at(i)
			continue
		f.time += delta
		var pos := f.car.global_position
		var up := _probe.height(f.car, pos + Vector3.UP * 0.5, 4.0, [f.car.get_rid()])
		if up > 2.2:
			f.left_ground = true
		var landed := f.left_ground and up < 1.9 and f.time > 0.3
		if not landed and f.time < MAX_TIME and (f.left_ground or f.time < 0.8):
			continue
		_flights.remove_at(i)
		var dist := Vector2(pos.x - f.from.x, pos.z - f.from.z).length()
		if landed and dist >= MIN_FLIGHT:
			score.metric_max(&"car_flight", dist)
			score.award("flight:%d" % f.car.get_instance_id(), "Carro voador %d m" % roundi(dist), 40.0 * dist)
