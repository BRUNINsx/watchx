class_name CabinKeys
extends RefCounted
## A cabine sem tela de toque: cada peça vira uma lista curta de botões, e cada
## botão repete o gesto do dedo (`drag`, em px por segundo enquanto apertado, ou
## `tap`). O caminho é o mesmo de Cabin, então o cinto ainda precisa chegar ao
## fecho e a partida ainda pede embreagem ou freio.

const HOW := {"porta": "Segure até fechar.", "cinto": "Segure até o clique do fecho.", "chave": "Segure: um clique liga o painel, mais um dá a partida.",
	"partida": "Pé no freio ou embreagem no fundo.", "freio_mao": "Segure para puxar ou soltar.", "setas": "Seta e farol na mesma alavanca.",
	"limpador": "Cada toque muda a velocidade.", "alerta": "Só com o veículo parado em emergência.", "buzina": "Toque breve.",
	"vidro": "Segure para mover.", "quebra_sol": "Segure para mover.", "capacete": "Segure até a cabeça.", "viseira": "Só com o capacete na cabeça.",
	"cavalete": "Recolha antes de sair."}
const MANY_GEARS := 7              ## Acima disto, uma marcha por vez em vez de uma tecla por marcha.


## Peças na ordem de uso: primeiro o que falta para sair, depois os comandos.
static func order(cab: Cabin) -> Array:
	var out: Array = cab.items().map(func(i: Dictionary) -> String: return i.id)
	for id: String in cab.ids():
		if id not in out and (id != "cambio" or cab.v.has_selector() or cab.v.shifts_by_hand()):
			out.append(id)
	return out


## Primeira peça por fazer; com tudo pronto, a chave ou o botão de partida.
static func first(cab: Cabin) -> String:
	for i in cab.items():
		if not i.done:
			return i.id
	return "chave" if "chave" in cab.ids() else "partida"


## A peça ao lado de `id`, dando a volta.
static func next(cab: Cabin, id: String, by: int) -> String:
	var all := order(cab)
	return all[posmod(all.find(id) + by, all.size())]


## [{id, label, hold?, drag?, tap?, gear?, selector?, doors?}] da peça em foco.
static func actions(cab: Cabin) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_list(cab))
	return out


static func _list(cab: Cabin) -> Array:
	var v := cab.v
	match cab.focused:
		"porta":
			if v.kind == &"bus":
				return [{"id": "portas", "label": "Fechar as portas" if v.door_open else "Abrir as portas", "doors": true}]
			return [_pull("Puxar a porta", Vector2(200, 0))] if v.door_open else [_tap("Abrir a porta")]
		"cinto":
			return [_tap("Soltar o cinto")] if v.belt else [_pull("Puxar até o fecho", Vector2(240, 320))]
		"chave":
			return [_pull("Girar a chave", Vector2(110, 0)), _pull("Voltar a chave", Vector2(-110, 0))]
		"partida":
			return [_tap("Desligar o motor" if v.engine_on else "Apertar a partida")]
		"freio_mao":
			return [_pull("Puxar", Vector2(0, -200)), _pull("Soltar", Vector2(0, 200))]
		"cambio":
			return _gears(v)
		"setas":
			return [_flick("Seta à esquerda", Vector2(0, 50)), _flick("Seta à direita", Vector2(0, -50)),
				_tap("Farol: " + ["apagado", "baixo", "alto"][v.headlight])]
		"limpador":
			return [_tap("Limpador: " + ["parado", "lento", "rápido"][v.wiper])]
		"alerta":
			return [_tap("Desligar" if v.hazard else "Ligar")]
		"buzina":
			return [_pull("Buzinar", Vector2.ZERO)]
		"vidro":
			return [_pull("Abrir", Vector2(0, 160)), _pull("Fechar", Vector2(0, -160))]
		"quebra_sol":
			return [_pull("Baixar", Vector2(0, 120)), _pull("Levantar", Vector2(0, -120))]
		"capacete":
			return [_tap("Tirar o capacete")] if v.helmet else [_pull("Levar até a cabeça", Vector2(0, -260))]
		"viseira":
			return [_pull("Baixar", Vector2(0, 220)), _pull("Levantar", Vector2(0, -220))]
		"cavalete":
			return [_tap("Recolher" if v.stand_down else "Abrir")]
	return cab.actions()


static func _pull(label: String, speed: Vector2) -> Dictionary:
	return {"id": label, "label": label, "hold": true, "drag": speed}


static func _tap(label: String) -> Dictionary:
	return {"id": label, "label": label, "tap": true}


static func _flick(label: String, by: Vector2) -> Dictionary:
	return {"id": label, "label": label, "flick": by}


static func _gears(v: SimVehicle) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if v.has_selector():
		for s: StringName in [&"P", &"R", &"N", &"D"]:
			out.append({"id": String(s), "label": String(s), "selector": s, "on": v.selector == s})
		return out
	var list: Array = [-1, 0]
	if v.gear_count() <= MANY_GEARS:
		list.append_array(range(1, v.gear_count() + 1))
	else:
		out.append({"id": "menos", "label": "Marcha abaixo", "gear_by": -1})
		out.append({"id": "mais", "label": "Marcha acima", "gear_by": 1})
	for g: int in list:
		out.append({"id": "g%d" % g, "label": "Ré" if g < 0 else "Neutro" if g == 0 else "%dª" % g, "gear": g, "on": v.gear == g})
	return out


## O que fazer com esta peça pelos botões. Banco e espelhos mostram o próprio diagnóstico.
static func hint(cab: Cabin) -> String:
	var id := cab.focused
	if id == "banco" or id.begins_with("espelho_"):
		return cab.hint()
	var text: String = HOW.get(id, "")
	if id == "chave":
		text += " Embreagem no fundo ou neutro." if cab.v.has_clutch() else " Pé no freio."
	elif id == "cambio":
		text = "Pise no freio e escolha a posição." if cab.v.has_selector() else "Pise na embreagem e escolha a marcha."
	return "%s. %s" % [Cabin.LABEL[id], text]


# --- Executar -----------------------------------------------------------------------

## Botão apertado (os de segurar continuam em `keep` até `drop`).
static func press(cab: Cabin, a: Dictionary) -> void:
	var v := cab.v
	if a.has("tap"):
		cab.key_tap(cab.focused)
	elif a.has("flick"):
		cab.key_grab(cab.focused)
		cab.key_drag(a.flick)
		cab.key_drop()
	elif a.has("doors"):
		cab.session.driver.do_prep(&"portas")
	elif a.has("gear"):
		cab.session.driver.ask_gear(a.gear)
	elif a.has("gear_by"):
		cab.session.driver.do_action(&"gear_up" if a.gear_by > 0 else &"gear_down")
	elif a.has("selector"):
		if not v.set_selector(a.selector):
			Events.toast.emit("Pise no freio para mover a alavanca.")
	elif a.has("drag"):
		cab.key_grab(cab.focused)


static func keep(cab: Cabin, a: Dictionary, delta: float) -> void:
	if a.has("drag"):
		cab.key_drag(a.drag * delta)
	elif a.get("hold", false):
		cab.act(a.id, delta)


static func drop(cab: Cabin, a: Dictionary) -> void:
	if a.has("drag"):
		cab.key_drop()
