class_name SandboxWorld
extends Node
## Registro de tudo que existe na cena do Sandbox. Cada coisa tem um número fixo
## (uid): desfazer, salvar e ligar se referem ao número, porque o nó pode ser
## recriado. `capture`/`restore` usam o mesmo formato do arquivo salvo.

signal changed()
## A coisa vai sair da cena (as ligações dela precisam cair antes).
signal removing(uid: int)

const FALL_LIMIT := -60.0

var game: Gameplay

## Fábricas trocáveis (os testes usam corpos simples).
var make_prop := func(id: String) -> Node3D: return PropFactory.create(id)
var make_vehicle := func(id: String, setup: Dictionary) -> Node3D: return Vehicle.create(id, setup)
var make_actor := func() -> Node3D: return Actor.create()

var _items: Dictionary = {}    # uid -> Node3D
var _uids: Dictionary = {}     # id da instância -> uid
var _banished: Dictionary = {} # uid -> {layer, mask}: peça do mapa que o jogador excluiu
var _next := 1
var _check := 0.0


# --- Consulta -----------------------------------------------------------------

func find(uid: int) -> Node3D:
	var e: Variant = _items.get(uid)
	return e if is_instance_valid(e) and not (e as Node).is_queued_for_deletion() else null


## Número da coisa; registra na primeira vez que alguém mexe nela.
func uid_of(e: Node3D) -> int:
	var key := e.get_instance_id()
	if not _uids.has(key):
		_register(e, _next)
	return _uids[key]


func is_registered(e: Node3D) -> bool:
	return _uids.has(e.get_instance_id())


func uids_of(list: Array) -> Array[int]:
	var out: Array[int] = []
	for e: Node3D in list:
		out.append(uid_of(e))
	return out


## Tudo que o jogador criou ou mexeu e continua na cena.
func entities() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for uid: int in _items:
		var e := find(uid)
		if e and not _banished.has(uid):
			out.append(e)
	return out


func is_map_owned(e: Node3D) -> bool:
	return game.map.is_ancestor_of(e)


func body_count() -> int:
	var total := 0
	for e: Node3D in entities():
		if not is_map_owned(e):
			total += int(SandboxItem.BODY_COST[SandboxItem.kind_of(e)])
	return total


func count(kind: String) -> int:
	return entities().filter(func(e: Node3D) -> bool: return SandboxItem.kind_of(e) == kind).size()


## "" se cabe; senão, o motivo em português.
func why_full(cost: int, actors := 0) -> String:
	if body_count() + cost > Quality.body_limit():
		return "Cena cheia: %d de %d corpos. Exclua algo ou suba a qualidade gráfica." % [body_count(), Quality.body_limit()]
	if actors > 0 and count("actor") + actors > Quality.ragdoll_limit():
		return "Limite de %d personagens nesta qualidade gráfica." % Quality.ragdoll_limit()
	return ""


# --- Criar e remover ------------------------------------------------------------

## Cria pelo catálogo. Devolve null se não couber ou se o id não existir.
func spawn(kind: String, id: String, xf: Transform3D, extra := {}) -> Node3D:
	var reason := why_full(SandboxItem.BODY_COST.get(kind, 1), 1 if kind == "actor" else 0)
	if not reason.is_empty():
		Events.toast.emit(reason)
		return null
	var data := {"uid": _next, "kind": kind, "id": id, "xf": SandboxJson.from_xf(xf)}
	data.merge(extra)
	return restore(data)


## Registra um nó que outro criou (o jogador da partida, por exemplo).
func adopt(e: Node3D) -> int:
	return uid_of(e)


func remove(uid: int) -> void:
	var e := find(uid)
	if e == null:
		return
	removing.emit(uid)
	_empty_seat(e)
	if is_map_owned(e) or SandboxItem.kind_of(e) == "body":
		_banish(uid, e)
	else:
		_uids.erase(e.get_instance_id())
		_items.erase(uid)
		# Some da física já: quem consultar neste passo não o encontra mais.
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.visible = false
		e.queue_free()
	changed.emit()


## Tira tudo que foi criado e devolve ao mapa o que era dele.
func clear() -> void:
	for uid: int in _items.keys():
		var e := find(uid)
		if e == null:
			continue
		removing.emit(uid)
		if _banished.has(uid):
			_unbanish(uid, e)
		if is_map_owned(e):
			SandboxItem.set_frozen(e, false)
			SandboxItem.set_physics(e, true)
			SandboxItem.set_solid(e, true)
			SandboxPaint.apply(e, "")
		else:
			# Já some das consultas do mesmo passo, antes de liberar.
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.visible = false
			e.queue_free()
	_items.clear()
	_uids.clear()
	_banished.clear()
	_next = 1
	changed.emit()


# --- Retrato --------------------------------------------------------------------

## Estado completo em tipos de JSON.
func capture(e: Node3D) -> Dictionary:
	var kind := SandboxItem.kind_of(e)
	var data := {
		"uid": uid_of(e), "kind": kind, "id": SandboxItem.id_of(e),
		"xf": SandboxJson.from_xf(SandboxItem.transform_of(e)),
		"frozen": SandboxItem.is_frozen(e),
		"physics": SandboxItem.has_physics(e),
		"solid": SandboxItem.is_solid(e),
		"scale": SandboxItem.scale_of(e),
		"color": SandboxPaint.color_of(e),
		"state": e.call("serialize") if e.has_method("serialize") else {},
	}
	if is_map_owned(e):
		data["map_path"] = String(game.map.get_path_to(e))
	if e is Vehicle:
		data["setup"] = (e as Vehicle).setup_data.duplicate(true)
	if e is Actor:
		SandboxActors.capture(e as Actor, data)
	return data


## Recria (ou ajusta, se ainda existir) a partir de um retrato. null = conteúdo
## que esta versão do jogo não conhece.
func restore(raw: Dictionary) -> Node3D:
	var uid := int(SandboxJson.num(raw.get("uid"), _next))
	var e := find(uid)
	if e and _banished.has(uid):
		_unbanish(uid, e)
	if e == null:
		e = _build(raw)
		if e == null:
			return null
		if not is_registered(e):
			_register(e, uid)
	_apply(e, raw)
	changed.emit()
	return e


func _build(raw: Dictionary) -> Node3D:
	var map_path := SandboxJson.text(raw.get("map_path"))
	if not map_path.is_empty():
		var found := game.map.get_node_or_null(map_path) as Node3D
		if found and found is RigidBody3D and not is_registered(found):
			return found
	var id := SandboxJson.text(raw.get("id"))
	var e: Node3D = null
	match SandboxJson.text(raw.get("kind")):
		"prop":
			if Catalog.has("props", id):
				e = make_prop.call(id)
		"vehicle":
			if Catalog.has("vehicles", id):
				e = make_vehicle.call(id, SandboxJson.dict(raw.get("setup")).duplicate(true))
		"actor":
			e = make_actor.call()
	if e:
		game.world.add_child(e)
	return e


func _apply(e: Node3D, raw: Dictionary) -> void:
	# Solta antes de mover: corpo estático não aceita estado de movimento.
	SandboxItem.set_frozen(e, false)
	SandboxItem.set_physics(e, SandboxJson.flag(raw.get("physics"), true))
	var state := SandboxJson.dict(raw.get("state"))
	if e is Actor:
		SandboxActors.apply(e as Actor, raw)
	else:
		var s := SandboxJson.num(raw.get("scale"), 1.0)
		if not is_equal_approx(s, SandboxItem.scale_of(e)):
			SandboxItem.set_scale(e, s)
		if not state.is_empty() and e.has_method("apply_state"):
			e.call("apply_state", state)
		SandboxItem.place(e, SandboxJson.to_xf(raw.get("xf"), e.global_transform))
		SandboxItem.set_solid(e, SandboxJson.flag(raw.get("solid"), true))
		SandboxItem.set_frozen(e, SandboxJson.flag(raw.get("frozen")))
	SandboxPaint.apply(e, SandboxJson.text(raw.get("color")))


func removed_from_map() -> Array:
	var out: Array = []
	for uid: int in _banished:
		var e := find(uid)
		if e and is_map_owned(e):
			out.append(String(game.map.get_path_to(e)))
	return out


# --- Interno --------------------------------------------------------------------

func _register(e: Node3D, uid: int) -> void:
	_items[uid] = e
	_uids[e.get_instance_id()] = uid
	_next = maxi(_next, uid + 1)


## Ninguém fica preso a um banco que vai sumir (nem o banco a quem vai sumir).
func _empty_seat(e: Node3D) -> void:
	for other: Node3D in entities():
		if other is Actor and (other as Actor).vehicle and (other == e or (other as Actor).vehicle == e):
			(other as Actor).exit_vehicle()


## Peça do mapa não é liberada: o mapa guarda referência dela para reiniciar.
func _banish(uid: int, e: Node3D) -> void:
	var c := e as CollisionObject3D
	_banished[uid] = {"layer": c.collision_layer, "mask": c.collision_mask}
	c.collision_layer = 0
	c.collision_mask = 0
	e.visible = false
	e.process_mode = Node.PROCESS_MODE_DISABLED


func _unbanish(uid: int, e: Node3D) -> void:
	var c := e as CollisionObject3D
	c.collision_layer = _banished[uid].layer
	c.collision_mask = _banished[uid].mask
	e.visible = true
	e.process_mode = Node.PROCESS_MODE_INHERIT
	_banished.erase(uid)


## Uma vez por segundo recolhe o que caiu para fora do mapa.
func _physics_process(delta: float) -> void:
	_check += delta
	if _check < 1.0 or game == null or game.map == null:
		return
	_check = 0.0
	var lost := 0
	for e: Node3D in entities():
		if SandboxItem.transform_of(e).origin.y > FALL_LIMIT:
			continue
		if e == game.player:
			SandboxActors.stand_at(e as Actor, game.map.get_spawn(&"player"))
		else:
			remove(uid_of(e))
			lost += 1
	if lost > 0:
		Events.toast.emit("%d objeto(s) caíram do mapa e foram removidos" % lost)
