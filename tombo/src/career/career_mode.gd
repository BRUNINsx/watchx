class_name CareerMode
extends GameMode
## Modo Carreira: monta a fase descrita em data/levels.json (jogador, veículo,
## trânsito, dicas) e entrega a tentativa ao LevelRunner.

const TRAFFIC_COLORS := ["#e0493a", "#3d7fd9", "#e8e4d8", "#4b5262", "#5aa469", "#e2b23c"]

var runner: LevelRunner
var score: ScoreSystem

var _traffic: Array[Vehicle] = []
var _hints: LevelHints


func begin() -> void:
	if runner == null:
		score = ScoreSystem.attach(game)
		runner = LevelRunner.new()
		runner.name = "LevelRunner"
		runner.game = game
		runner.score = score
		add_child(runner)
		_hints = LevelHints.new()
		_hints.name = "Hints"
		_hints.runner = runner
		add_child(_hints)
	var id := String(Game.session.level)
	var def := Catalog.get_def("levels", id)
	_clear_traffic()
	_place(def)
	_place_traffic(def)
	score.begin()
	runner.start(id)
	_hints.start(def, int((Profile.data.levels.get(id, {}) as Dictionary).get("plays", 0)))


func time_left() -> float:
	return runner.time_left() if runner else 0.0


## Quem começa onde. start: "beside" (a pé, ao lado do carro), "seated"
## (já dirigindo) ou "foot" (sem veículo).
func _place(def: Dictionary) -> void:
	var start := String(def.get("start", "beside"))
	var spawn := StringName(def.get("spawn", "player"))
	var spot := game.map.get_spawn(spawn)
	game.map.home_player = spawn
	game.map.home_vehicle = spawn
	if start == "foot":
		if is_instance_valid(game.vehicle):
			game.vehicle.queue_free()
		game.vehicle = null
		game.spawn_player(spot)
		return
	var vehicle := game.spawn_player_vehicle(String(Game.session.vehicle), spot)
	var player := game.spawn_player(vehicle.exit_transform())
	if start == "seated":
		player.enter_vehicle(vehicle)


func _place_traffic(def: Dictionary) -> void:
	var ids: Array = def.get("traffic", [])
	if ids.is_empty():
		return
	var spots := game.map.get_markers(&"spawn_transito")
	for i in spots.size():
		var id := String(ids[i % ids.size()])
		if not Catalog.has("vehicles", id):
			continue
		var paint := {"body": TRAFFIC_COLORS[i % TRAFFIC_COLORS.size()]}
		var v := game.spawn_vehicle(id, spots[i].global_transform, {"upgrades": {}, "paint": paint})
		v.handbrake = 1.0
		_traffic.append(v)


func _clear_traffic() -> void:
	for v: Vehicle in _traffic:
		if is_instance_valid(v):
			v.queue_free()
	_traffic.clear()
