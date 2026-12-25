class_name LevelRewards
extends RefCounted
## Contas de recompensa de uma fase. Sem estado e sem nós: a fase, os testes e
## a simulação de economia usam exatamente a mesma conta.

## Fração de `reward` paga na primeira vez de cada estrela.
const STAR_SHARE := [1.0, 0.5, 0.75]
## Vencer de novo, sem estrela nova.
const REPEAT_SHARE := 0.25
## Desempenho: fração de `reward`, cheia ao chegar na pontuação da 3ª estrela.
## Medida pela régua da própria fase: recalibrar estrelas não mexe na economia.
const SCORE_SHARE := 0.5
## Toda tentativa de verdade paga ao menos isto: ninguém fica travado sem dinheiro.
const MINIMUM := 30
const MEDALS := ["", "bronze", "prata", "ouro"]


static func stars_for(def: Dictionary, won: bool, score: int) -> int:
	if not won:
		return 0
	var limits: Array = def.get("stars", [0, 0, 0])
	var stars := 1
	for i: int in [1, 2]:
		if limits.size() > i and score >= int(limits[i]):
			stars = i + 1
		else:
			break
	return stars


## bronze = venceu; prata = todos os secundários; ouro = secundários e 3 estrelas.
static func medal_for(won: bool, stars: int, optional_total: int, optional_done: int) -> String:
	if not won:
		return ""
	if optional_done < optional_total:
		return MEDALS[1]
	return MEDALS[3] if stars >= 3 else MEDALS[2]


## `record`: o que o perfil guarda da fase. `bonuses`: {id: valor} dos
## secundários e secretos cumpridos agora.
## Devolve {money, lines: [{label, amount}], paid: [ids pagos agora]}.
static func compute(def: Dictionary, record: Dictionary, won: bool, stars: int, score: int, bonuses: Dictionary) -> Dictionary:
	var reward := float(def.get("reward", 0))
	var lines: Array[Dictionary] = []
	var paid: Array[String] = []
	var old_stars := int(record.get("stars", 0))
	for i in range(old_stars, stars):
		_line(lines, "%dª estrela" % (i + 1), reward * float(STAR_SHARE[i]))
	if won and stars <= old_stars:
		_line(lines, "Repetição", reward * REPEAT_SHARE)
	_line(lines, "Desempenho", reward * SCORE_SHARE * score_ratio(def, score))
	var already: Array = record.get("bonus", [])
	for id: String in bonuses:
		if not already.has(id):
			paid.append(id)
			_line(lines, "Objetivo extra", float(bonuses[id]))
	var money := 0
	for line: Dictionary in lines:
		money += int(line.amount)
	if money < MINIMUM and score > 0:
		_line(lines, "Ajuda de custo", MINIMUM - money)
		money = MINIMUM
	return {"money": money, "lines": lines, "paid": paid}


## 0..1 da pontuação que vale 3 estrelas.
static func score_ratio(def: Dictionary, score: int) -> float:
	var top := float((def.get("stars", []) as Array).back() if def.get("stars") else 0)
	return clampf(score / top, 0.0, 1.0) if top > 0.0 else 0.0


static func _line(lines: Array[Dictionary], label: String, amount: float) -> void:
	if roundi(amount) > 0:
		lines.append({"label": label, "amount": roundi(amount)})
