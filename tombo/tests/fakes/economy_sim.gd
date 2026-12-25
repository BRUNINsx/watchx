extends RefCounted
## Joga a progressão com um jogador mediano, usando a conta real de recompensa
## (LevelRewards) e os preços reais do catálogo. Modelo, não medição: acerto,
## pontos e duração são suposições declaradas abaixo.

const VEHICLES := [["compacto", 0], ["picape", 6000], ["esportivo", 15000], ["caminhao", 28000]]
const OVERHEAD := 20.0          ## resultado, reinício, carregamento
const MENU_TIME := 40.0         ## uma visita à loja
## Um jogador compra a melhoria do próprio nível de garagem, não todas em todos.
const REWARDS := "res://src/career/level_rewards.gd"

var levels: Array
var upgrades: Array
var prices := {}
var rng := RandomNumberGenerator.new()
## Habilidade mediana = 1.0.
var talent := 1.0

var minutes := 0.0
var money := 500
var owned_levels := {"primeiro_tombo": true}
var owned_vehicles: Array[String] = ["compacto"]
var tiers := {}                 # veículo -> {slot: nível}
var records := {}
var log_lines: Array[String] = []
var bought_at := {}
var attempts := 0
var _rewards: GDScript


func setup(catalog: Node, seed_value: int) -> void:
	_rewards = load(REWARDS)
	rng.seed = seed_value
	levels = catalog.call("all", "levels")
	upgrades = catalog.call("all", "upgrades")
	for row: Array in VEHICLES:
		var def: Dictionary = catalog.call("get_def", "vehicles", row[0])
		prices[row[0]] = int(def.get("price", row[1]))


## Avança até comprar tudo ou estourar `limit` minutos.
func run(limit: float) -> void:
	while minutes < limit and not complete():
		play(_choose_level())
		_shop()


func complete() -> bool:
	return owned_levels.size() == levels.size() and owned_vehicles.size() == VEHICLES.size() and _next_upgrade().is_empty()


func play(def: Dictionary) -> int:
	attempts += 1
	var record: Dictionary = records.get_or_add(def.id, {"stars": 0, "plays": 0, "bonus": []})
	var skill := talent * (1.0 - 0.6 * exp(-record.plays / 4.0))
	var won := rng.randf() < clampf(1.0 - 0.08 * int(def.difficulty), 0.3, 0.9) * minf(skill + 0.15, 1.0)
	var score := int(float(def.stars[1]) * (0.35 + 0.8 * skill) * (0.85 + 0.45 * garage_power()) * exp(rng.randfn(0.0, 0.35)))
	if not won:
		score = int(score * 0.45)
	var stars: int = _rewards.call("stars_for", def, won, score)
	var bonuses := {}
	for o: Dictionary in def.objectives:
		var chance := 0.07 if o.get("secret", false) else 0.25
		if (o.get("optional", false) and won or o.get("secret", false)) and rng.randf() < chance * skill:
			bonuses[o.get("id", o.type)] = int(o.bonus)
	var pay: Dictionary = _rewards.call("compute", def, record, won, stars, score, bonuses)
	record.stars = maxi(record.stars, stars)
	record.plays += 1
	record.bonus = record.bonus + pay.paid
	money += int(pay.money)
	minutes += (minf(float(def.time) * 0.45, 45.0) + OVERHEAD) / 60.0
	return pay.money


## 0..1: melhor carro e quanto dele já foi melhorado.
func garage_power() -> float:
	var best := owned_vehicles.back() as String
	var sum := 0
	for slot: String in tiers.get(best, {}):
		sum += int(tiers[best][slot])
	return 0.2 * (owned_vehicles.size() - 1) + 0.4 * sum / 27.0


## Estrela que falta primeiro; senão a fase que mais paga. Ninguém insiste
## para sempre na mesma: depois de 8 tentativas seguidas varia.
func _choose_level() -> Dictionary:
	var best: Dictionary = levels[0]
	var best_value := -1.0
	for def: Dictionary in levels:
		if not owned_levels.has(def.id):
			continue
		var record: Dictionary = records.get(def.id, {"stars": 0, "plays": 0})
		var value := float(def.reward) * (0.4 + 0.5 * (3 - int(record.stars))) / (1.0 + 0.06 * int(record.plays))
		if value > best_value:
			best_value = value
			best = def
	return best


## Compra o próximo objetivo da lista assim que dá; no caminho, gasta até um
## quarto do que tem em melhoria.
func _shop() -> void:
	var visited := false
	while true:
		var goal := _next_goal()
		if goal.is_empty():
			if not _buy_upgrade(1.0):
				break
		elif money >= int(goal.price):
			_pay("%s %s" % [goal.kind, goal.id], int(goal.price))
			if goal.kind == "fase":
				owned_levels[goal.id] = true
			else:
				owned_vehicles.append(goal.id)
		elif owned_vehicles.size() < 2 or not _buy_upgrade(0.25):
			break
		visited = true
	if visited:
		minutes += MENU_TIME / 60.0


## Duas fases novas, depois a picape, e daí por diante o que for mais barato.
func _next_goal() -> Dictionary:
	var level := _next_level()
	var car := {}
	for row: Array in VEHICLES:
		if not owned_vehicles.has(row[0]):
			car = {"kind": "veículo", "id": row[0], "price": prices[row[0]]}
			break
	if level.is_empty():
		return car
	var fase := {"kind": "fase", "id": level.id, "price": int(level.price)}
	if car.is_empty() or (owned_vehicles.size() == 1 and owned_levels.size() < 3):
		return fase
	if owned_vehicles.size() == 1:
		return car
	return fase if int(level.price) <= int(car.price) else car


func _next_level() -> Dictionary:
	for def: Dictionary in levels:
		if not owned_levels.has(def.id):
			return def
	return {}


func _buy_upgrade(share: float) -> bool:
	var next := _next_upgrade()
	if next.is_empty() or money * share < int(next.price):
		return false
	_pay("%s %s %d" % [next.vehicle, next.slot, next.tier], int(next.price))
	(tiers.get_or_add(next.vehicle, {}) as Dictionary)[next.slot] = next.tier
	return true


## Melhoria mais barata que falta, em qualquer veículo próprio.
func _next_upgrade() -> Dictionary:
	var best := {}
	for v: String in owned_vehicles:
		for up: Dictionary in upgrades:
			var tier := int((tiers.get(v, {}) as Dictionary).get(up.slot, 0))
			if tier < (up.tiers as Array).size():
				var price := int(up.tiers[tier].price)
				if best.is_empty() or price < int(best.price):
					best = {"vehicle": v, "slot": up.slot, "tier": tier + 1, "price": price}
	return best


func _pay(what: String, price: int) -> void:
	money -= price
	bought_at[what] = minutes
	log_lines.append("%5.1f min  %-28s T$ %d (sobra %d, tentativa %d)" % [minutes, what, price, money, attempts])
