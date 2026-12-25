class_name ToolLink
extends SandboxTool
## Prender e conectar: toque no primeiro objeto, depois no segundo (ou no mapa).
## Uma instância por tipo: solda, corda, elástico, dobradiça e eixo com motor.

const HINTS := {
	"weld": "Junta dois objetos num só",
	"rope": "Limita a distância entre dois pontos",
	"elastic": "Estica e puxa de volta",
	"hinge": "Gira livre em volta do primeiro ponto",
	"axle": "Toque na roda, depois no que ela move",
}
const AXES := ["Face", "Vertical", "Lateral"]
const SLACKS := [["Justa", 1.0], ["Folgada", 1.4], ["Longa", 2.2]]
const SPEEDS := [["Médio", 10.0], ["Rápido", 22.0], ["Devagar", 4.0]]

var type := "weld"

var _axis := 0
var _slack := 0
var _speed := 0
var _reverse := false
var _first: Dictionary = {}      # {entity, body, at_local, normal}
var _tube: CurveTube
var _pending: Actor
var _pending_at := Vector3.ZERO
var _pending_left := 0


func _init(link_type := "weld") -> void:
	type = link_type
	id = link_type
	title = SandboxLink.TYPES[link_type]
	icon = link_type
	hint = HINTS[link_type]
	_axis = 1 if link_type == "hinge" else 0


func primary_label() -> String:
	return "Prender" if not _first.is_empty() else "1º ponto"


func secondary_label() -> String:
	return "Cancelar" if not _first.is_empty() else "Soltar"


func actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match type:
		"weld":
			if mode.selection.size() >= 2:
				out.append({"id": "all", "icon": "weld", "label": "A seleção"})
		"rope", "elastic":
			out.append({"id": "slack", "icon": "rope", "label": SLACKS[_slack][0]})
		"axle":
			out.append({"id": "speed", "icon": "power", "label": SPEEDS[_speed][0]})
			out.append({"id": "reverse", "icon": "reverse", "label": "Inverter", "on": _reverse})
	if type == "hinge" or type == "axle":
		out.append({"id": "axis", "icon": "axis", "label": "Eixo: %s" % AXES[_axis]})
	return out


func action(action_id: String, pressed: bool) -> void:
	if not pressed:
		return
	match action_id:
		"all":
			_weld_selection()
		"slack":
			_slack = (_slack + 1) % SLACKS.size()
		"speed":
			_speed = (_speed + 1) % SPEEDS.size()
		"reverse":
			_reverse = not _reverse
		"axis":
			_axis = (_axis + 1) % AXES.size()
	changed.emit()


func marks() -> Dictionary:
	if _first.is_empty() or not is_instance_valid(_first.entity):
		return {}
	return {_first.entity: SandboxHighlight.Role.ANCHOR}


func primary_pressed() -> void:
	var aim := mode.aim
	if _pending or not aim.hit:
		return
	if aim.entity == null:
		if _first.is_empty():
			say("Comece por um objeto; o mapa vale como segundo ponto")
		else:
			_finish(null, aim.position)
		return
	if not _first.is_empty() and _first.entity == aim.entity:
		say("Escolha outro objeto ou o mapa")
		return
	if aim.entity is Actor and not SandboxItem.is_ragdoll(aim.entity):
		# Precisa dos ossos: derruba e continua quando eles existirem.
		_pending = aim.entity as Actor
		_pending_at = aim.position
		_pending_left = 20
		SandboxActors.hold_down(_pending, aim.position)
		return
	_point(aim.entity, aim.collider as PhysicsBody3D, aim.position)


func secondary_pressed() -> void:
	if not _first.is_empty():
		cancel()
		return
	unlink(need_targets())


func unlink(list: Array[Node3D]) -> void:
	var uids := mode.world.uids_of(list)
	if not uids.any(func(uid: int) -> bool: return not mode.links.links_of(uid).is_empty()):
		if not list.is_empty():
			say("Não há ligação aqui")
		return
	mode.undo.begin("Soltar ligações", uids)
	for uid: int in uids:
		mode.links.remove_of(uid)
	mode.undo.commit()
	mode.touch()
	say("Ligações soltas")


func _point(e: Node3D, body: PhysicsBody3D, at: Vector3) -> void:
	if body == null:
		return
	if e is Actor:
		SandboxActors.hold_down(e as Actor)
	if not _first.is_empty():
		_finish(body, at)
		return
	_first = {"entity": e, "body": body, "at": body.global_transform.affine_inverse() * at, "normal": mode.aim.normal}
	_tube = CurveTube.create(UiKit.YELLOW, 0.02, 0.6)
	mode.add_child(_tube)
	Sfx.ui("ui_tap")
	changed.emit()


func _finish(body: PhysicsBody3D, at: Vector3) -> void:
	var a: PhysicsBody3D = _first.body
	if not is_instance_valid(a):
		cancel()
		return
	var from: Vector3 = a.global_transform * (_first.at as Vector3)
	var world_axis: Vector3 = [_first.normal, Vector3.UP, mode.aim.flat_forward().cross(Vector3.UP)][_axis]
	var uids: Array = [mode.world.uid_of(_first.entity)]
	if body:
		uids.append(mode.world.uid_of(SandboxItem.entity_of(body)))
	mode.undo.begin(title, uids)
	var speed: float = SPEEDS[_speed][1] * (-1.0 if _reverse else 1.0) if type == "axle" else 0.0
	var l := mode.links.connect_bodies(type, a, from, body, at, world_axis, speed)
	l.length *= float(SLACKS[_slack][1])
	mode.undo.created_link(l.uid)
	mode.undo.commit()
	mode.touch()
	_clear_first()
	Fx.burst(&"sparks", from, Vector3.UP, 0.4)
	Sfx.ui("weld")
	say("%s pronta" % title if type != "elastic" and type != "axle" else "%s pronto" % title)


func _weld_selection() -> void:
	var list := mode.selection.items().filter(func(e: Node3D) -> bool: return e is RigidBody3D)
	if list.size() < 2:
		say("Selecione dois ou mais objetos")
		return
	mode.undo.begin("Soldar seleção", mode.world.uids_of(list))
	# Em estrela a partir do mais pesado: a junta mais longa fica com quem aguenta.
	list.sort_custom(func(x: Node3D, y: Node3D) -> bool: return SandboxItem.mass_of(x) > SandboxItem.mass_of(y))
	for i in range(1, list.size()):
		var mid: Vector3 = (list[0].global_position + list[i].global_position) * 0.5
		var l := mode.links.connect_bodies("weld", list[i] as PhysicsBody3D, mid, list[0] as PhysicsBody3D, mid)
		mode.undo.created_link(l.uid)
	mode.undo.commit()
	mode.touch()
	say("%d objetos soldados" % list.size())


func tick(_delta: float) -> void:
	if _pending:
		_pending_left -= 1
		var bone := SandboxActors.nearest_bone(_pending, _pending_at) if is_instance_valid(_pending) else null
		if bone:
			var a := _pending
			_pending = null
			_point(a, bone, bone.global_position)
		elif _pending_left <= 0:
			_pending = null
	if _first.is_empty():
		return
	if not is_instance_valid(_first.body):
		_clear_first()
		return
	var from: Vector3 = (_first.body as Node3D).global_transform * (_first.at as Vector3)
	_tube.set_curve(from, (from + mode.aim.position) * 0.5, mode.aim.position)


func cancel() -> void:
	if not _first.is_empty() and is_instance_valid(_first.entity) and _first.entity is Actor:
		SandboxActors.let_go(_first.entity as Actor)
	_pending = null
	_clear_first()


func _clear_first() -> void:
	_first = {}
	if _tube:
		_tube.queue_free()
		_tube = null
	changed.emit()
