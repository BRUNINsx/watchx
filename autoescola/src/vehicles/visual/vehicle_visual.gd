class_name VehicleVisual
extends Node3D
## Visual de um veículo em três níveis: 0 jogador (interior e peças móveis),
## 1 trânsito perto, 2 longe. Não aloca por quadro.
## Convenções: esterço e volante positivos = direita; giro positivo = para a frente;
## `travel` positivo = roda subiu em relação ao repouso, em metros.
## A lógica de mexer na cabine é de src/cabin: aqui só ficam as peças, cada uma com a
## origem na articulação, achadas por `part(nome)`.

signal blink_tick(on: bool)          ## Clique do relé da seta.

const DOOR_OPEN := deg_to_rad(62.0)
const DIAL_FROM := deg_to_rad(225.0) ## Zero do mostrador; o máximo fica 270° adiante.
const DIAL_SPAN := deg_to_rad(270.0)
const WIPER_HZ: Array[float] = [0.75, 0.75, 1.15]
const RIMS := {"aco": "#b9bcc0", "liga5": "#a8abb0", "liga10": "#7d8187", "ferro": "#1d1e20", "off": "#5a5d61", "aerodinamica": "#c4c7cb",
	"raiada": "#b9bcc0", "liga3": "#8d9095", "liga6": "#a8abb0", "aluminio": "#c9ccd0"}
## Peças penduradas em outra, em ordem.
const HANG := {"window_l": "door_l", "school_door_l": "door_l", "mirror_l": "door_l", "door_handle_in": "door_l", "window_switch": "door_l",
	"window_r": "door_r", "school_door_r": "door_r", "mirror_r": "door_r", "seat_back": "driver_seat"}
const HANG_MOTO := {"fork_lower": "fork", "needle_speed": "fork", "needle_rpm": "fork", "mirror_l": "fork", "mirror_r": "fork", "key": "fork",
	"lever_clutch": "fork", "lever_brake": "fork", "start_button": "fork", "stalk_l": "fork", "headlight_switch": "fork"}

var meta: Dictionary = {}
var model := ""
var unit := ""                       ## Nome do arquivo; o reboque tem o próprio.
var detail := 0
var rig := Node3D.new()              ## Tudo fica aqui dentro: é o que inclina na moto.
var _lite: VehicleVisual             ## Dublê leve que só os espelhos de fora veem.
var trailer: VehicleVisual           ## Reboque: quem monta o conjunto o põe na cena, com a origem no pino-rei.
var lamps := VehicleLamps.new()

var _nodes: Dictionary = {}          ## nome -> Node3D
var _home: Dictionary = {}           ## nome -> Transform3D de repouso
var _painted: Array[MeshInstance3D] = []
var _hubs: Array[Node3D] = []        ## Um por roda (nível 0).
var _tires: Array[MeshInstance3D] = []
var _wiper_mode := 0
var _wiper_phase := 0.0
var _pose := Vector4.ZERO
var _look := {}


static func create(vehicle_id: String, lod: int) -> VehicleVisual:
	var spec := _spec(vehicle_id)
	var v := create_model(String(spec.get("model", vehicle_id)), lod)
	if lod == 0:
		v.set_school(bool(spec.get("school", false)))
	return v


static func create_model(model_name: String, lod: int) -> VehicleVisual:
	var data := VehicleMeshes.meta(model_name)
	var v := VehicleVisual.new()
	v._assemble(model_name, model_name, lod, data)
	if data.has("trailer"):
		v.trailer = VehicleVisual.new()
		v.trailer._assemble(model_name, model_name + "_trailer", lod, data["trailer"])
	return v


static func meta_of(vehicle_id: String) -> Dictionary:
	return VehicleMeshes.meta(String(_spec(vehicle_id).get("model", vehicle_id)))


static func _spec(vehicle_id: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var catalog: Node = tree.root.get_node_or_null(^"Catalog") if tree else null
	if catalog == null:
		return {}
	var d: Dictionary = catalog.call("get_def", "vehicles", vehicle_id)
	return d


func _assemble(model_name: String, unit_name: String, lod: int, data: Dictionary) -> void:
	model = model_name
	unit = unit_name
	detail = lod
	meta = data
	name = "Visual_" + unit_name
	add_child(rig)
	var lib := VehicleMeshes.parts(unit, detail)
	for id: String in lib:
		if not id.begins_with("wheel_") and not id.begins_with("wheelr_") and not id.begins_with("hub"):
			var mesh: Mesh = lib[id][0]
			var at: Transform3D = lib[id][1]
			_add(id, mesh, at)
	var hang: Dictionary = HANG_MOTO if _nodes.has("fork") else HANG
	var fixed: Array = meta.get("fixed", [])   # presas à carenagem: não viram com o guidão
	for id: String in hang:
		if id not in fixed:
			_attach(id, String(hang[id]))
	if detail == 0:
		_add_wheels(lib)
		_add_markers()
	var at_head: Array = meta.get("headlight", [0.6, 0.7, -2.0])
	lamps.setup(_painted, rig if detail == 0 and meta.has("headlight") else null, Vector3(at_head[0], at_head[1], at_head[2]))
	lamps.ticked.connect(blink_tick.emit)
	set_look({})
	set_process(false)


func _add(id: String, mesh: Mesh, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh
	mi.transform = at
	rig.add_child(mi)
	_nodes[id] = mi
	_home[id] = at
	if id.begins_with("glass") or id == "window_l" or id == "window_r":
		mi.material_override = VehicleMeshes.material("window")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if detail > 0:
			mi.set_instance_shader_parameter(&"smoke", 0.7)
		return
	mi.material_override = VehicleMeshes.material("body" if detail == 0 else "far")
	mi.visible = not (id.trim_prefix("glass_").begins_with("acc_") or id.begins_with("school"))
	_painted.append(mi)


func _attach(id: String, to: String) -> void:
	if not _nodes.has(id) or not _nodes.has(to):
		return
	var child: Node3D = _nodes[id]
	var host: Node3D = _nodes[to]
	var host_home: Transform3D = _home[to]
	var child_home: Transform3D = _home[id]
	rig.remove_child(child)
	host.add_child(child)
	_home[id] = host_home.affine_inverse() * child_home
	child.transform = _home[id]


func _add_wheels(lib: Dictionary) -> void:
	for w: Dictionary in meta.get("wheels", []):
		if bool(w.get("trailer", false)) and unit == model:
			continue
		var hub := Node3D.new()
		hub.name = "Wheel_" + String(w.name)
		hub.position = Vector3(w.pos[0], w.pos[1], w.pos[2])
		rig.add_child(hub)
		var flip := hub.position.x < -0.01
		var fixed := "hubr" if _rear_wheel(w) and lib.has("hubr") else "hub"
		if lib.has(fixed):
			_wheel_mesh(hub, lib[fixed][0], flip)
		_tires.append(_wheel_mesh(hub, null, flip))
		_hubs.append(hub)


## Roda de trás tem malha própria; o eixo auxiliar de rodado simples (rodoviário) usa a da frente.
func _rear_wheel(w: Dictionary) -> bool:
	return not bool(w.steer) and (bool(w.get("dual", false)) or float(w.width) < 0.28)


func _wheel_mesh(hub: Node3D, mesh: Mesh, flip: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = VehicleMeshes.material("body")
	mi.rotation.y = PI if flip else 0.0
	hub.add_child(mi)
	_painted.append(mi)
	return mi


## Pontos sem malha: olhos, banco do instrutor e câmera de trás.
func _add_markers() -> void:
	var seats: Array = meta.get("seats", [])
	var size: Array = meta.get("size", [1.7, 1.5, 4.0])
	var spots: Dictionary = {"eye": meta.get("eye"), "instructor_eye": meta.get("instructor_eye"),
		"driver_seat": seats[0] if seats.size() > 0 else null, "instructor_seat": seats[1] if seats.size() > 1 else null,
		"cam_rear": [0.0, minf(float(size[1]) * 0.7, 1.4), float(meta.get("rear", 2.0)) + 0.05]}
	for id: String in spots:
		if spots[id] is Array and not _nodes.has(id):
			var mark := Marker3D.new()
			mark.name = id
			mark.position = Vector3(spots[id][0], spots[id][1], spots[id][2])
			rig.add_child(mark)
			_nodes[id] = mark
			_home[id] = mark.transform


## Peça pelo nome do contrato (ARQUITETURA.md); null se o modelo não tiver.
func part(id: StringName) -> Node3D:
	if id == &"wheel" and not _nodes.has("wheel"):
		return _nodes.get("fork")
	return _nodes.get(String(id))


## Transformação de repouso da peça, em relação ao pai.
func home(id: StringName) -> Transform3D:
	return _home.get(String(id), Transform3D.IDENTITY)


func has_mesh() -> bool:
	return not _painted.is_empty()


## Os espelhos de fora mostram só o flanco, pequeno: ali o veículo do jogador aparece
## na malha de trânsito, e a completa (60 mil triângulos) fica para a vista e o interno.
func split_for_mirrors() -> void:
	if _lite or detail > 0 or not VehicleMeshes.has(unit, 1):
		return
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = Layers.VIEW_OWN
	_lite = VehicleVisual.new()
	_lite._assemble(model, unit, 1, meta)
	_lite.set_look(_look)
	for n: Node in _lite.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = Layers.VIEW_OWN_LITE
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(_lite)
	if trailer:
		trailer.split_for_mirrors()


# --- Movimento -----------------------------------------------------------------------

## Na ordem de meta.wheels. As rodas do reboque (marcadas `trailer`) vêm no fim da lista.
func set_wheels(steer: float, spin: PackedFloat32Array, travel: PackedFloat32Array) -> void:
	_place_wheels(steer, spin, travel, 0)
	if trailer:
		trailer._place_wheels(0.0, spin, travel, _hubs.size() if detail == 0 else 0)


func _place_wheels(steer: float, spin: PackedFloat32Array, travel: PackedFloat32Array, first: int) -> void:
	_set_pose(Vector4(fposmod(spin[0], TAU) if detail > 0 and spin.size() > 0 else 0.0, steer if detail > 0 else 0.0, _joint(), 0.0))
	if detail > 0:
		return
	var fork: Node3D = _nodes.get("fork")
	if fork:
		_turn("fork", Vector3.UP, -steer)
	for i in _hubs.size():
		var w: Dictionary = meta.wheels[i]
		var up := travel[first + i] if first + i < travel.size() else 0.0
		var rest := Vector3(w.pos[0], w.pos[1], w.pos[2])
		if bool(w.steer) and fork:
			_fork_wheel(i, fork, rest, up)
		else:
			_hubs[i].position = rest + Vector3(0, up, 0)
			_hubs[i].rotation.y = -steer if bool(w.steer) else 0.0
			if _nodes.has("swing") and not bool(w.steer):
				var arm: Transform3D = _home["swing"]
				_turn("swing", Vector3.RIGHT, -up / maxf(rest.z - arm.origin.z, 0.2))
		if first + i < spin.size():
			var a := fposmod(spin[first + i], TAU)
			_tires[i].rotation.x = a if rest.x < -0.01 else -a


## A roda da frente da moto corre no garfo e gira com ele.
func _fork_wheel(i: int, fork: Node3D, rest: Vector3, up: float) -> void:
	var at: Transform3D = _home["fork"]
	if _nodes.has("fork_lower"):
		(_nodes["fork_lower"] as Node3D).position = (_home["fork_lower"] as Transform3D).origin + Vector3(0, up, 0)
	_hubs[i].transform = Transform3D(fork.basis * at.basis.inverse(), fork.transform * (at.affine_inverse() * rest + Vector3(0, up, 0)))


func _joint() -> float:
	if trailer == null or not trailer.is_inside_tree() or not is_inside_tree():
		return 0.0
	var back := global_basis.inverse() * trailer.global_basis.z
	return -atan2(back.x, back.z)


func _set_pose(p: Vector4) -> void:
	if p.is_equal_approx(_pose):
		return
	_pose = p
	for mi in _painted:
		mi.set_instance_shader_parameter(&"pose", p)


func _turn(id: String, axis: Vector3, angle: float) -> void:
	var n: Node3D = _nodes.get(id)
	if n:
		var at: Transform3D = _home[id]
		n.transform = at * Transform3D(Basis(axis, angle), Vector3.ZERO)


## Na moto o guidão é o próprio garfo: já vem do esterço de set_wheels.
func set_steering_wheel(angle: float) -> void:
	_turn("wheel", Vector3.BACK, -angle)


func set_needles(kmh: float, rpm: float) -> void:
	var g: Dictionary = meta.get("gauges", {})
	_turn("needle_speed", Vector3.BACK, DIAL_FROM - DIAL_SPAN * clampf(kmh / float(g.get("speed", 220.0)), 0.0, 1.02))
	_turn("needle_rpm", Vector3.BACK, DIAL_FROM - DIAL_SPAN * clampf(rpm / float(g.get("rpm", 8000.0)), 0.0, 1.02))


## Porta de abrir gira na dobradiça; a de ônibus corre conforme meta.sliding.
func set_door(side: String, open: float) -> void:
	var a := clampf(open, 0.0, 1.0)
	var slides: Dictionary = meta.get("sliding", {})
	if slides.has(side) and _nodes.has("door_" + side):
		var s: Array = slides[side]
		var at: Transform3D = _home["door_" + side]
		(_nodes["door_" + side] as Node3D).position = at.origin + Vector3(s[0], s[1], s[2]) * a
	else:
		_turn("door_" + side, Vector3.UP, a * DOOR_OPEN * (-1.0 if side == "l" else 1.0))


func set_lean(rad: float) -> void:
	rig.rotation.z = -rad


## 0 parado, 1 lento, 2 rápido. Ao desligar, termina o curso e estaciona.
func set_wiper(mode: int) -> void:
	_wiper_mode = clampi(mode, 0, 2) if _nodes.has("wiper_l") else 0
	_wake()


# --- Luzes ----------------------------------------------------------------------------

## head: 0 apagado, 1 baixo, 2 alto. blink: -1 esquerda, 1 direita; pisca sozinho.
func set_lights(head: int, brake: bool, reverse: bool, blink: int, hazard: bool) -> void:
	lamps.set_road(head, brake, reverse, blink, hazard)
	_wake()
	if trailer:
		trailer.set_lights(head, brake, reverse, blink, hazard)


## Chave ligada e luzes-espia. Motor parado com a chave ligada acende bateria e óleo.
func set_panel(key: bool, belt: bool, handbrake: bool, engine_on: bool, reserve := false) -> void:
	var bits := 0
	if key:
		bits = VehicleLamps.KEY | (VehicleLamps.BELT if belt else 0) | (VehicleLamps.HANDBRAKE if handbrake else 0) | (VehicleLamps.FUEL if reserve else 0)
		if not engine_on:
			bits |= VehicleLamps.ENGINE | VehicleLamps.BATTERY | VehicleLamps.OIL
	lamps.set_panel(bits)


func _wake() -> void:
	set_process(lamps.blinking() or _wiper_mode > 0 or _wiper_phase > 0.0)


func _process(delta: float) -> void:
	if lamps.blinking():
		lamps.advance(delta)
	if _wiper_mode > 0 or _wiper_phase > 0.0:
		_wiper_phase += delta * WIPER_HZ[_wiper_mode]
		if _wiper_phase >= 1.0:
			_wiper_phase = _wiper_phase - 1.0 if _wiper_mode > 0 else 0.0
			_wake()
		var a := (1.0 - cos(_wiper_phase * TAU)) * 0.5 * float(meta.get("wiper_sweep", -1.45))
		_turn("wiper_l", Vector3.BACK, a)
		_turn("wiper_r", Vector3.BACK, a)


# --- Garagem --------------------------------------------------------------------------

## {color: "#rrggbb" ou Color, wheels: id, accessories: [ids]}, valores de meta.look_options.
## O que faltar volta ao padrão do modelo.
func set_look(look: Dictionary) -> void:
	_look = look
	var options: Dictionary = VehicleMeshes.meta(model).get("look_options", {})
	var colors: Array = options.get("colors", [])
	var styles: Array = options.get("wheels", [])
	var pick: Variant = look.get("color", colors[0]["value"] if colors.size() > 0 else "#d8d8d8")
	var tint: Color = pick if pick is Color else Color(String(pick))
	var style := String(look.get("wheels", styles[0]["id"] if styles.size() > 0 else ""))
	var lib := VehicleMeshes.parts(unit, detail)
	for i in _tires.size():
		var id := "wheel_" + style
		if _rear_wheel(meta.wheels[i]) and lib.has("wheelr_" + style):
			id = "wheelr_" + style
		if lib.has(id):
			_tires[i].mesh = lib[id][0]
	var extras: Array = look.get("accessories", [])
	for id: String in _nodes:
		var extra := id.trim_prefix("glass_")
		if extra.begins_with("acc_"):
			(_nodes[id] as Node3D).visible = extra.trim_prefix("acc_") in extras
	for mi in _painted:
		mi.set_instance_shader_parameter(&"paint", tint)
		mi.set_instance_shader_parameter(&"rim", Color(String(RIMS.get(style, "#a8abb0"))))
	if trailer:
		trailer.set_look(look)
	if _lite:
		_lite.set_look(look)


## Faixa amarela AUTOESCOLA (Res. Contran 1.020, art. 128).
func set_school(on: bool) -> void:
	for id: String in _nodes:
		if id.begins_with("school"):
			(_nodes[id] as Node3D).visible = on
	if trailer:
		trailer.set_school(on)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(trailer) and trailer.get_parent() == null:
		trailer.free()
