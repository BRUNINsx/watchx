class_name ToolDuplicate
extends SandboxTool
## Copia o alvo (ou a seleção, com as ligações entre as peças) para o lado.
## Repetir continua a fila: bom para cercas e escadas.

const SIDES := [["Direita", "right"], ["Cima", "up"], ["Frente", "far"]]

var side := 0


func _init() -> void:
	id = "duplicate"
	title = "Duplicar"
	icon = "duplicate"
	hint = "Cada toque cria mais uma cópia na fila"


func primary_label() -> String:
	return "Duplicar"


func actions() -> Array[Dictionary]:
	return [{"id": "side", "icon": SIDES[side][1], "label": SIDES[side][0]}]


func action(_action_id: String, pressed: bool) -> void:
	if pressed:
		side = (side + 1) % SIDES.size()
		changed.emit()


func primary_pressed() -> void:
	# Com seleção, a mira não importa: é assim que a fila continua.
	var list := mode.selection.items()
	if list.is_empty():
		list = need_targets()
	if list.is_empty():
		return
	var copies := copy(mode, list, _step(list))
	if copies.is_empty():
		return
	mode.selection.set_items(copies)
	mode.touch()
	Sfx.ui("spawn")
	say(plural(copies.size(), "cópia criada", "cópias criadas"))


func _step(list: Array[Node3D]) -> Vector3:
	var box := ToolRotate._bounds(list)
	var fwd := mode.aim.flat_forward()
	var dir: Vector3 = [fwd.cross(Vector3.UP), Vector3.UP, fwd][side]
	# Alinha ao eixo mais próximo para a fila sair reta.
	var axis := dir.abs().max_axis_index()
	var out := Vector3.ZERO
	out[axis] = signf(dir[axis]) * (box.size[axis] + 0.02)
	return out


static func copy(m: SandboxMode, list: Array[Node3D], offset: Vector3) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var cost := 0
	var actors := 0
	for e: Node3D in list:
		var kind := SandboxItem.kind_of(e)
		if kind == "body":
			continue
		cost += int(SandboxItem.BODY_COST[kind])
		actors += 1 if kind == "actor" else 0
	var reason := m.world.why_full(cost, actors)
	if cost == 0:
		reason = "Esta peça não pode ser copiada"
	if not reason.is_empty():
		Events.toast.emit(reason)
		return out
	var new_uid := {}
	m.undo.begin("Duplicar", [])
	for e: Node3D in list:
		if SandboxItem.kind_of(e) == "body":
			continue
		var data := m.world.capture(e)
		var old := int(data.uid)
		for key: String in ["uid", "map_path", "player"]:
			data.erase(key)
		data["xf"] = _shift(data.xf, offset)
		for bone: String in data.get("bones", {}):
			data.bones[bone] = _shift(data.bones[bone], offset)
		var twin := m.world.restore(data)
		if twin:
			out.append(twin)
			new_uid[old] = m.world.uid_of(twin)
			m.undo.created(new_uid[old])
	for data: Dictionary in _inner_links(m, new_uid):
		m.links.restore_all([data])
	m.undo.commit()
	return out


## Ligações com as duas pontas dentro do que foi copiado (ou presas ao mapa não:
## a cópia nasce solta).
static func _inner_links(m: SandboxMode, new_uid: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: SandboxLink in m.links.all():
		if new_uid.has(l.a_uid) and new_uid.has(l.b_uid):
			var data := m.links.capture(l)
			data.erase("uid")
			data["a"] = new_uid[l.a_uid]
			data["b"] = new_uid[l.b_uid]
			out.append(data)
	return out


static func _shift(raw: Array, offset: Vector3) -> Array:
	return SandboxJson.from_xf(SandboxJson.to_xf(raw).translated(offset))
