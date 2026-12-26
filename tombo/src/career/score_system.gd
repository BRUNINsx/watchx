class_name ScoreSystem
extends Node
## Pontuação da tentativa atual, em qualquer modo. Escuta `Events.impact` e os
## observadores do corpo e do veículo, aplica combo e retorno decrescente e
## emite `score_changed` / `score_event`.
## Ligar numa partida: `ScoreSystem.attach(gameplay)`.

const COMBO_WINDOW := 3.0
const COMBO_STEP := 0.25
const COMBO_MAX := 5.0
## Evento menor que isto soma pontos, mas não sustenta combo.
const COMBO_MIN_POINTS := 45.0
## A mesma fonte vale metade a cada repetição, até não valer nada. Só volta a
## valer depois de um tempo inteiro sem ser usada: ficar parado farmando zera.
const REPEAT_FACTOR := 0.5
const REPEAT_MIN := 0.12
const REPEAT_RECOVERY := 60.0
## Junta eventos iguais do mesmo instante numa linha só do HUD.
const FLUSH_TIME := 0.18
const HEAR_RADIUS := 90.0
const SETTLE_TIME := 1.5
## Passeio livre: dinheiro por ponto, só ao encerrar a tentativa.
const FREE_RATE := 0.02

var game: Gameplay
## Desligado, ignora tudo (tela de resultado).
var active := false
var score := 0
var multiplier := 1.0
## Números da tentativa para objetivos e estatísticas (throw, speed, fractures...).
var metrics := {}
var body: BodyTracker
var car: VehicleTracker

var _combo := 0
var _combo_left := 0.0
var _repeats := {}     # fonte -> [vezes, instante da última]
var _once := {}
var _pending := {}     # rótulo -> [pontos, vezes]
var _flush_left := 0.0
var _clock := 0.0
var _banked := 0
var _chains: ChainWatcher
var _blasts: BlastWatcher
var _stunts: StuntScorer
var _stats := ScoreStats.new()


## Uma por partida. Chamar de novo devolve a mesma.
static func attach(gameplay: Gameplay) -> ScoreSystem:
	for child: Node in gameplay.get_children():
		if child is ScoreSystem:
			return child
	var s := ScoreSystem.new()
	s.name = "ScoreSystem"
	s.game = gameplay
	gameplay.add_child(s)
	return s


func _init() -> void:
	body = BodyTracker.new(self)
	car = VehicleTracker.new(self)
	_chains = ChainWatcher.new(self)
	_blasts = BlastWatcher.new(self)
	_stunts = StuntScorer.new(self)


func _ready() -> void:
	Events.impact.connect(_on_impact)
	Events.stunt.connect(func(actor: Node3D, id: StringName, value: float) -> void:
		if active and actor != null and actor == game.player:
			_stunts.on_stunt(actor, id, value))
	Events.body_damaged.connect(func(region: StringName, amount: float, fractured: bool) -> void:
		if active:
			body.on_damaged(region, amount, fractured))
	Events.vehicle_damaged.connect(func(vehicle: Node3D, health: float) -> void:
		if active:
			car.on_damaged(vehicle, health))
	game.restarted.connect(begin)
	Game.pause_changed.connect(func(paused: bool) -> void:
		if paused:
			bank())
	begin()


func _exit_tree() -> void:
	bank()


## Nova tentativa. Encerra e paga a anterior.
func begin() -> void:
	bank()
	score = 0
	metrics.clear()
	_banked = 0
	_combo = 0
	_combo_left = 0.0
	multiplier = 1.0
	_clock = 0.0
	for d: Dictionary in [_repeats, _once, _pending]:
		d.clear()
	_stats.reset()
	_chains.reset()
	_blasts.reset()
	_stunts.reset()
	body.reset()
	car.reset()
	active = true
	Events.score_changed.emit(0, 1.0)


## Fecha as contas até aqui: estatísticas e, no passeio livre, dinheiro.
## Pode ser chamada quantas vezes quiser; só paga a diferença.
func bank() -> int:
	_flush()
	if _clock > 0.0:
		_stats.save(metrics, score, Game.mode != Game.Mode.SANDBOX)
	if Game.mode != Game.Mode.FREE:
		return 0
	var due := int(score * FREE_RATE) - _banked
	if due <= 0:
		return 0
	_banked += due
	Profile.add_money(due)
	return due


func combo_count() -> int:
	return _combo


## Carro alheio ainda no ar por causa de uma explosão.
func blast_pending() -> bool:
	return _blasts.busy()


## 0..1 do tempo que falta para o combo cair (barra do HUD).
func combo_ratio() -> float:
	return clampf(_combo_left / COMBO_WINDOW, 0.0, 1.0)


func metric(key: StringName) -> float:
	return float(metrics.get(key, 0.0))


func metric_max(key: StringName, value: float) -> void:
	if active and value > metric(key):
		metrics[key] = value


func metric_add(key: StringName, amount: float) -> void:
	if active:
		metrics[key] = metric(key) + amount


## Soma pontos. `key` identifica a fonte para o retorno decrescente; com
## `repeats` desligado o valor já é limitado por quem chama (dano, por exemplo).
func award(key: String, label: String, points: float, repeats := true) -> bool:
	if not active or points <= 0.0:
		return false
	var factor := 1.0
	if repeats:
		factor = _repeat_factor(key)
		if factor <= 0.0:
			return false
	if points * factor >= COMBO_MIN_POINTS and repeats:
		_raise_combo()
	var total := points * factor * multiplier
	var row: Array = _pending.get_or_add(label, [0.0, 0])
	row[0] += total
	row[1] += 1
	return true


func award_once(key: String, label: String, points: float) -> bool:
	if not active or _once.has(key):
		return false
	_once[key] = true
	return award("once:" + key, label, points)


func _physics_process(delta: float) -> void:
	if not active or not game.is_ready:
		return
	_clock += delta
	metric_add(&"playtime", delta)
	var player := game.player if is_instance_valid(game.player) else null
	var vehicle := game.vehicle if is_instance_valid(game.vehicle) else null
	body.step(delta, player)
	car.step(delta, vehicle)
	_chains.step(delta)
	_blasts.step(delta)
	_stunts.step(delta, player)
	# No ar o combo espera: um voo longo não pode matar a sequência que o criou.
	if _combo > 0 and not body.airborne() and not car.airborne() and not _blasts.busy():
		_combo_left -= delta
		if _combo_left <= 0.0:
			_combo = 0
			multiplier = 1.0
			Events.score_changed.emit(score, multiplier)
	_flush_left -= delta
	if _flush_left <= 0.0:
		_flush()


func _on_impact(info: Impact) -> void:
	if not active or not game.is_ready:
		return
	if is_instance_valid(game.control_target) and game.control_target.global_position.distance_to(info.position) > HEAR_RADIUS:
		return
	# O mapa se acomoda no começo: pilha que assenta não é acidente de ninguém.
	if _clock < SETTLE_TIME and info.kind in [Impact.Kind.PROP, Impact.Kind.PROP_BREAK] \
			and not _is_mine(info.source) and not _is_mine(info.other):
		return
	metric_max(&"hardest_hit", info.speed)
	if info.other == game.vehicle and info.other or info.source == game.vehicle and info.source:
		metric_max(&"car_hit", info.speed)
	if info.tag == &"explosao":
		_blasts.on_blast(info)
	else:
		_chains.on_impact(info)
	var hit := ScoreRules.from_impact(info)
	if not hit.is_empty():
		award(hit.key, hit.label, hit.points)


func _is_mine(n: Variant) -> bool:
	return is_instance_valid(n) and (n == game.player or n == game.vehicle)


func _repeat_factor(key: String) -> float:
	var row: Array = _repeats.get_or_add(key, [0, _clock])
	if _clock - float(row[1]) > REPEAT_RECOVERY:
		row[0] = 0
	row[1] = _clock
	var factor := pow(REPEAT_FACTOR, row[0])
	row[0] += 1
	return factor if factor >= REPEAT_MIN else 0.0


func _raise_combo() -> void:
	_combo += 1
	_combo_left = COMBO_WINDOW
	multiplier = minf(1.0 + COMBO_STEP * (_combo - 1), COMBO_MAX)
	metric_max(&"combo", multiplier)


func _flush() -> void:
	_flush_left = FLUSH_TIME
	if _pending.is_empty():
		return
	var rows := _pending.duplicate()
	_pending.clear()
	for label: String in rows:
		var points := roundi(float(rows[label][0]))
		if points <= 0:
			continue
		score += points
		var times: int = rows[label][1]
		Events.score_event.emit("%s x%d" % [label, times] if times > 1 else label, points)
	Events.score_changed.emit(score, multiplier)
