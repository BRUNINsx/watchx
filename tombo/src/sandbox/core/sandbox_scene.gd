class_name SandboxScene
extends RefCounted
## Cena inteira para dicionário e de volta, e o arquivo em que ela mora. Lê com
## desconfiança: id que esta versão não conhece é pulado e contado, nunca derruba
## o carregamento.

const VERSION := 1
const AUTO_SLOT := "autosave"
const AUTO_NAME := "Salvamento automático"
## Teto de segurança para arquivo estranho; cenas normais ficam muito abaixo.
const MAX_OBJECTS := 900
const AUTOSAVE_EVERY := 60.0

var mode: SandboxMode
## Onde o Salvar grava. Vazio = cena ainda sem arquivo.
var slot := ""
var name := ""
var dirty := false

var _since_save := 0.0


# --- Arquivo ------------------------------------------------------------------------

func tick(real_delta: float) -> void:
	_since_save += real_delta
	if _since_save >= AUTOSAVE_EVERY:
		_since_save = 0.0
		# No meio de um arrasto o estado é provisório: espera a próxima volta.
		if dirty and not mode.undo.is_open():
			autosave()


## Fim da partida: o que não foi salvo vai para a recuperação automática.
func close() -> void:
	mode.tool.cancel()
	if dirty:
		autosave()


## Grava por cima da cena atual, ou cria um arquivo novo se `new_name` vier.
func save(new_name := "") -> bool:
	mode.tool.cancel()
	if not new_name.is_empty() or slot.is_empty():
		slot = Save.new_scene_slot()
		name = new_name if not new_name.is_empty() else suggest_name()
	if not Save.save_scene(slot, to_dict(name)):
		Events.toast.emit("Não consegui salvar: verifique o espaço do aparelho")
		return false
	dirty = false
	_since_save = 0.0
	Events.toast.emit("Cena \"%s\" salva" % name)
	mode.touched.emit()
	return true


func autosave() -> void:
	if Save.save_scene(AUTO_SLOT, to_dict(AUTO_NAME)):
		dirty = false


## Abre pelo slot. Cena de outro mapa recomeça a partida nele.
func open(wanted: String) -> bool:
	var data := Save.load_scene(wanted)
	if data.is_empty():
		Events.toast.emit("Não consegui ler esta cena")
		return false
	var map_id := SandboxJson.text(data.get("map"))
	if map_id != String(Game.session.get("map", "")) and Catalog.has("maps", map_id):
		Game.start_sandbox(map_id, wanted)
		return true
	var result := apply(data)
	Events.toast.emit(result.message)
	if not result.ok:
		return false
	# A recuperação automática vira cena nova ao salvar, sem tomar o slot dela.
	slot = "" if wanted == AUTO_SLOT else wanted
	name = "" if slot.is_empty() else SandboxJson.text(data.get("name"), "Cena")
	dirty = false
	mode.touched.emit()
	return true


func suggest_name() -> String:
	var used := Save.list_scenes().map(func(s: Dictionary) -> String: return s.name)
	var n := 1
	while used.has("Cena %d" % n):
		n += 1
	return "Cena %d" % n


## "Limpar tudo": guarda uma cópia antes, porque isto não se desfaz.
func start_over() -> void:
	autosave()
	mode.clear_all()
	mode.take_player(null)
	slot = ""
	name = ""
	mode.touched.emit()
	Events.toast.emit("Cena limpa. A anterior ficou no salvamento automático")


# --- Conteúdo -------------------------------------------------------------------------

func to_dict(title: String) -> Dictionary:
	var objects: Array = []
	var saved := {}
	for e: Node3D in mode.world.entities():
		# Peça solta (não vem do catálogo) só dá para achar de novo se for do mapa.
		if SandboxItem.kind_of(e) != "body" or mode.world.is_map_owned(e):
			var data := mode.world.capture(e)
			objects.append(data)
			saved[int(data.uid)] = true
	var links: Array = []
	for l: SandboxLink in mode.links.all():
		if saved.has(l.a_uid) and (l.b_uid == 0 or saved.has(l.b_uid)):
			links.append(mode.links.capture(l))
	return {
		"version": VERSION, "name": title, "map": Game.session.get("map", ""),
		"objects": objects, "links": links, "removed": mode.world.removed_from_map(),
		"camera": {"xf": SandboxJson.from_xf(mode.game.camera.camera.global_transform), "free": mode.is_flying()},
		"gravity": mode.physics.gravity, "time": mode.physics.time,
	}


## Monta a cena no lugar da atual. Devolve {ok, loaded, skipped, message}.
func apply(data: Dictionary) -> Dictionary:
	if SandboxJson.list(data.get("objects")).is_empty() and not data.has("version"):
		return {"ok": false, "loaded": 0, "skipped": 0, "message": "Não consegui ler esta cena"}
	mode.clear_all()
	var loaded := 0
	var skipped := 0
	var player: Actor = null
	for raw: Variant in SandboxJson.list(data.get("objects")):
		var entry := SandboxJson.dict(raw)
		var e: Node3D = mode.world.restore(entry) if not entry.is_empty() and loaded < MAX_OBJECTS else null
		if e == null:
			skipped += 1
			continue
		loaded += 1
		if e is Actor and SandboxJson.flag(entry.get("player")):
			player = e as Actor
	skipped += mode.links.restore_all(SandboxJson.list(data.get("links")))
	for path: Variant in SandboxJson.list(data.get("removed")):
		var gone := mode.game.map.get_node_or_null(SandboxJson.text(path)) as RigidBody3D
		if gone:
			mode.world.remove(mode.world.uid_of(gone))
	mode.physics.set_gravity(SandboxJson.text(data.get("gravity"), "normal"))
	mode.physics.set_time(SandboxJson.text(data.get("time"), "normal"))
	mode.take_player(player)
	var cam := SandboxJson.dict(data.get("camera"))
	if SandboxJson.flag(cam.get("free")):
		mode.set_flying(true, SandboxJson.to_xf(cam.get("xf"), mode.game.camera.camera.global_transform))
	return {"ok": true, "loaded": loaded, "skipped": skipped, "message": _summary(data, skipped)}


func _summary(data: Dictionary, skipped: int) -> String:
	var text := "\"%s\" carregada" % SandboxJson.text(data.get("name"), "Cena")
	if skipped > 0:
		text += ". %d item(ns) desta cena não existem nesta versão e foram pulados" % skipped
	if mode.world.body_count() > Quality.body_limit():
		text += ". Acima do limite de %d corpos: pode ficar lenta" % Quality.body_limit()
	return text
