class_name QuizPaper
extends RefCounted
## Uma prova teórica: sorteio por tema, alternativas embaralhadas, respostas e
## correção. Sem interface, para o teste poder fazer a prova inteira.

var items: Array[Dictionary] = []
var answers := PackedInt32Array()
var time_left := 0.0
var official := false


## `pool`: questões de data/questions.json. O total é dividido pelos temas na
## proporção do banco, e nenhum tema com questão fica de fora se couber.
static func make(pool: Array, count: int, minutes: float, rng: RandomNumberGenerator) -> QuizPaper:
	var p := QuizPaper.new()
	p.time_left = minutes * 60.0
	var by := {}
	for q: Dictionary in pool:
		by.get_or_add(q.topic, []).append(q)
	var want := share(by, mini(count, pool.size()))
	for topic: String in by:
		var list: Array = (by[topic] as Array).duplicate()
		_shuffle(list, rng)
		for q: Dictionary in list.slice(0, want[topic]):
			p.items.append(_mix(q, rng))
	_shuffle(p.items, rng)
	p.answers.resize(p.items.size())
	p.answers.fill(-1)
	return p


## Divide `count` entre os temas pelo maior resto.
static func share(by: Dictionary, count: int) -> Dictionary:
	var total := 0
	for t: String in by:
		total += by[t].size()
	var out := {}
	var left := count
	var rest := []
	for t: String in by:
		var exact: float = float(count) * by[t].size() / maxf(total, 1.0)
		out[t] = mini(maxi(int(exact), 1), by[t].size()) if count >= by.size() else int(exact)
		left -= out[t]
		rest.append([exact - floorf(exact), t])
	rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var i := 0
	while left != 0 and i < 1000:
		var t: String = rest[i % rest.size()][1]
		var by_one := signi(left)
		if (by_one > 0 and out[t] < by[t].size()) or (by_one < 0 and out[t] > 1):
			out[t] += by_one
			left -= by_one
		i += 1
	return out


static func _mix(q: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var order := range(q.options.size())
	_shuffle(order, rng)
	var e := q.duplicate()
	e.options = order.map(func(i: int) -> String: return q.options[i])
	e.answer = order.find(int(q.answer))
	return e


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = list[i]
		list[i] = list[j]
		list[j] = t


func answered() -> int:
	return items.size() - answers.count(-1)


func is_right(i: int) -> bool:
	return answers[i] == int(items[i].answer)


func right() -> int:
	var n := 0
	for i in items.size():
		n += int(is_right(i))
	return n


func wrong_ids() -> Array:
	var out := []
	for i in items.size():
		if not is_right(i):
			out.append(items[i].id)
	return out
