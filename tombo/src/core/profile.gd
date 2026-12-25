extends Node
## Progresso do jogador: dinheiro, posses, melhorias, fases, aparência e
## estatísticas. Única porta para gastar ou ganhar dinheiro.

signal changed()

const FILE := "profile.json"
const VERSION := 1
const START := {
	"version": VERSION,
	"money": 500,
	"owned": {
		"vehicles": ["compacto"],
		"maps": ["vila_tombo"],
		"levels": ["primeiro_tombo"],
		"cosmetics": [],
	},
	"vehicle_setup": {},        # id -> {"upgrades": {slot: tier}, "paint": {"body": "#hex", "rim": "#hex"}}
	"selected_vehicle": "compacto",
	"look": {},                 # aparência do personagem, ver Actor.apply_look
	"favorites": [],            # ids de emotes/poses favoritos
	"levels": {},               # id -> {"best": int, "stars": int, "plays": int, "secret": bool}
	"stats": {},                # nome -> número
}

var data: Dictionary = {}
var _dirty := false


func _enter_tree() -> void:
	load_profile()


func load_profile() -> void:
	data = START.duplicate(true)
	var saved := Save.read_json(FILE)
	# Mescla por chave: um save antigo ganha os campos novos com o valor inicial.
	for key: String in saved:
		if not data.has(key):
			continue
		if data[key] is Dictionary and saved[key] is Dictionary:
			(data[key] as Dictionary).merge(saved[key], true)
		elif typeof(data[key]) == typeof(saved[key]) or (data[key] is int and saved[key] is float):
			data[key] = int(saved[key]) if data[key] is int else saved[key]
	data["version"] = VERSION


func reset() -> void:
	data = START.duplicate(true)
	mark_dirty()
	Events.money_changed.emit(money(), 0)


# --- Dinheiro -----------------------------------------------------------------

func money() -> int:
	return int(data.money)


func add_money(amount: int) -> void:
	if amount <= 0:
		return
	data.money = money() + amount
	add_stat("money_earned", amount)
	mark_dirty()
	Events.money_changed.emit(money(), amount)


## Gasta se houver saldo. Devolve se a compra aconteceu.
func try_spend(amount: int) -> bool:
	if amount < 0 or money() < amount:
		return false
	data.money = money() - amount
	add_stat("money_spent", amount)
	mark_dirty()
	Events.money_changed.emit(money(), -amount)
	return true


# --- Posses -------------------------------------------------------------------
# kind: "vehicles" | "maps" | "levels" | "cosmetics" (mesmos nomes do Catalog).

func owns(kind: String, id: String) -> bool:
	if (data.owned[kind] as Array).has(id):
		return true
	return int(Catalog.get_def(kind, id).get("price", -1)) == 0


## Compra pelo preço do Catalog. Falha se não existir, já for dono ou faltar dinheiro.
func buy(kind: String, id: String) -> bool:
	if owns(kind, id) or not Catalog.has(kind, id):
		return false
	if not try_spend(int(Catalog.get_def(kind, id).get("price", 0))):
		return false
	(data.owned[kind] as Array).append(id)
	mark_dirty()
	return true


# --- Veículos -----------------------------------------------------------------

func vehicle_setup(id: String) -> Dictionary:
	if not data.vehicle_setup.has(id):
		data.vehicle_setup[id] = {"upgrades": {}, "paint": {}}
	return data.vehicle_setup[id]


func set_vehicle_upgrade(id: String, slot: String, tier: int) -> void:
	vehicle_setup(id).upgrades[slot] = tier
	mark_dirty()


func set_vehicle_paint(id: String, paint: Dictionary) -> void:
	vehicle_setup(id)["paint"] = paint
	mark_dirty()


func select_vehicle(id: String) -> void:
	if owns("vehicles", id):
		data.selected_vehicle = id
		mark_dirty()


# --- Aparência, favoritos, estatísticas -----------------------------------------

func set_look(look: Dictionary) -> void:
	data.look = look.duplicate(true)
	mark_dirty()


func toggle_favorite(emote_id: String) -> bool:
	var favs: Array = data.favorites
	if favs.has(emote_id):
		favs.erase(emote_id)
	else:
		favs.append(emote_id)
	mark_dirty()
	return favs.has(emote_id)


func stat(key: String) -> float:
	return float(data.stats.get(key, 0.0))


func add_stat(key: String, amount: float) -> void:
	data.stats[key] = stat(key) + amount
	mark_dirty()


func max_stat(key: String, value: float) -> void:
	if value > stat(key):
		data.stats[key] = value
		mark_dirty()


# --- Gravação -----------------------------------------------------------------

func mark_dirty() -> void:
	changed.emit()
	if _dirty:
		return
	_dirty = true
	# Junta as mudanças do mesmo instante numa gravação só.
	get_tree().create_timer(0.5, true, false, true).timeout.connect(flush)


func flush() -> void:
	if _dirty:
		_dirty = false
		Save.write_json(FILE, data)


func _notification(what: int) -> void:
	# No Android o processo pode morrer em segundo plano sem aviso.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		flush()
