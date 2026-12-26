class_name LevelRunner
extends Node
## Uma tentativa de fase: objetivos, tempo e fim automático. O CareerMode monta
## a cena, o LevelResult acerta estrelas e dinheiro.

signal finished(result: Dictionary)

const REST_TIME := 2.5
## Principais por cumprir: dá tempo de levantar e voltar ao carro.
const REST_TIME_PENDING := 6.0
const GOAL_DELAY := 1.2         ## respiro depois de cumprir tudo
const DEFAULT_TIME := 180.0
const LIST_EVERY := 0.2

var game: Gameplay
var score: ScoreSystem
var level_id := ""
var def: Dictionary = {}
var objectives: Array[Objective] = []
var running := false
var time := 0.0
var time_limit := DEFAULT_TIME
## Instante em que os principais ativos foram cumpridos (-1 = ainda não).
var goal_time := -1.0

var _rest := RestDetector.new()
var _list_left := 0.0
var _last_list: Array = []


func start(id: String) -> void:
	begin(id, Catalog.get_def("levels", id))


func begin(id: String, level: Dictionary) -> void:
	_release()
	level_id = id
	def = level
	time = 0.0
	goal_time = -1.0
	time_limit = float(def.get("time", DEFAULT_TIME))
	_rest.reset()
	for data: Dictionary in def.get("objectives", []):
		var o := Objective.create(data, self)
		if o:
			objectives.append(o)
			o.start()
	running = true
	_emit_list(true)


func time_left() -> float:
	return maxf(time_limit - time, 0.0)


## O jogador pode encerrar antes (botão "Encerrar" do HUD).
func finish_now() -> void:
	if running:
		_finish()


func _exit_tree() -> void:
	_release()


func _physics_process(delta: float) -> void:
	if not running:
		return
	time += delta
	_rest.step(delta, game, score.score)
	for o: Objective in objectives:
		if not o.done and not o.failed:
			o.step(delta)
	if goal_time < 0.0 and goals_done():
		goal_time = time
	_list_left -= delta
	if _list_left <= 0.0:
		_emit_list(false)
	if _should_end():
		_finish()


## Principais que se cumprem durante a tentativa (os passivos se decidem no fim).
func goals_done() -> bool:
	var any := false
	for o: Objective in objectives:
		if o.is_main() and not o.passive:
			any = true
			if not o.done:
				return false
	return any


## end: "goal" = fase de habilidade, acaba ao cumprir; "rest" = fase de
## estrago, acaba quando tudo para (dá para seguir somando até lá).
func _should_end() -> bool:
	if time >= time_limit:
		return true
	for o: Objective in objectives:
		if o.failed and o.is_main():
			return true
	if String(def.get("end", "rest")) == "goal":
		return goal_time >= 0.0 and time - goal_time >= GOAL_DELAY
	if score.blast_pending():
		return false
	return _rest.had_action and _rest.quiet_time >= (REST_TIME if goal_time >= 0.0 else REST_TIME_PENDING)


func _finish() -> void:
	running = false
	var reached := goals_done()
	for o: Objective in objectives:
		if not o.done and not o.failed:
			o.at_end(reached)
	# Fase de habilidade: quem passa sem se quebrar quase não pontua, então o
	# tempo que sobra vira ponto ("time_points" por segundo).
	if reached:
		score.multiplier = 1.0
		score.award("tempo", "Tempo de sobra", (time_limit - goal_time) * float(def.get("time_points", 0.0)), false)
	score.bank()
	score.active = false
	_emit_list(true)
	var result := LevelResult.settle(self)
	_release()
	finished.emit(result)
	Events.level_finished.emit(result)


func _emit_list(force: bool) -> void:
	_list_left = LIST_EVERY
	var list: Array = []
	for o: Objective in objectives:
		list.append({
			"label": o.text(), "progress": snappedf(o.progress, 0.02), "done": o.done,
			"optional": o.optional or o.secret, "failed": o.failed, "secret": o.secret,
		})
	if force or list != _last_list:
		_last_list = list
		Events.objectives_changed.emit(list)


func _release() -> void:
	running = false
	for o: Objective in objectives:
		o.stop()
	objectives.clear()
