class_name MenuStage
extends Node3D
## Cenário vivo do menu: carro na plataforma, personagem na marca e a câmera
## que viaja entre os enquadramentos. O assunto fica sempre no pedaço da tela
## que a interface deixou livre, do 16:9 ao 21:9.

const FOV := 38.0
const TRAVEL := 0.9
## vista -> [alvo, giro (graus), subida (graus), distância ou 0 = calcula pelo tamanho]
const VIEWS := {
	&"home": [Vector3(2.1, 1.0, 1.2), 24.0, 7.5, 10.4],
	&"vehicle": [Vector3(0, 0.55, 0), 32.0, 13.0, 0.0],
	&"actor": [Vector3(4.4, 0.92, 2.7), 14.0, 5.0, 4.5],
	&"face": [Vector3(4.4, 1.55, 2.7), 14.0, 2.0, 2.1],
	&"wall": [Vector3(0, 2.6, -17.0), 12.0, 4.0, 15.0],
	&"yard": [Vector3(-10.5, 1.1, -6.6), -16.0, 11.0, 13.5],
}

var lab: LabSet
var vehicle: Vehicle
var actor: Actor
var camera: Camera3D

var _view: StringName = &"home"
var _free := Vector2.ZERO        # px ocupados à esquerda e à direita
var _free_bottom := 0.0          # px ocupados embaixo
var _top := 90.0                 # cabeçalho do menu
var _vehicle_id := ""
var _spin := 0.0
var _actor_yaw := 0.0
var _car_len := 4.2
var _pose := {"target": Vector3(1.9, 0.95, 1.2), "yaw": 24.0, "pitch": 7.0, "dist": 10.6, "nx": 0.0, "ny": 0.0}
var _tween: Tween
var _time := 0.0


func _ready() -> void:
	lab = LabSet.new()
	add_child(lab)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.1
	camera.far = 90.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()
	lab.turntable.rotation.y = deg_to_rad(-28)
	get_viewport().size_changed.connect(func() -> void: view(_view, true))


# --- Assuntos -----------------------------------------------------------------

func show_vehicle(id: String, setup := {}) -> void:
	if not Catalog.has("vehicles", id):
		return
	var use: Dictionary = setup if not setup.is_empty() else Profile.vehicle_setup(id)
	if id == _vehicle_id and is_instance_valid(vehicle) and vehicle.has_method("apply_setup"):
		vehicle.call("apply_setup", use.duplicate(true))
		return
	if is_instance_valid(vehicle):
		vehicle.queue_free()
	_vehicle_id = id
	vehicle = Vehicle.create(id, use.duplicate(true))
	vehicle.freeze = true
	lab.turntable.add_child(vehicle)
	vehicle.reset_physics_interpolation()
	vehicle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var box := visual_bounds(vehicle)
	# Centraliza na plataforma e apoia o ponto mais baixo no disco.
	if box.has_volume():
		vehicle.position = Vector3(-box.get_center().x, 0.02 - box.position.y, -box.get_center().z)
		_car_len = clampf(maxf(box.size.z, box.size.x), 2.0, 8.0)
	else:
		_car_len = 4.2
	_drop_in(vehicle)
	if _view == &"vehicle":
		view(&"vehicle")


func show_actor(look: Dictionary) -> void:
	if not is_instance_valid(actor):
		actor = Actor.create()
		add_child(actor)
		actor.teleport(Transform3D(Basis(Vector3.UP, _actor_facing()), lab.actor_spot.global_position + Vector3.UP * 0.02))
	actor.apply_look(look.duplicate(true))


## Pequena festa do voluntário depois de uma compra.
func celebrate() -> void:
	for def: Dictionary in Catalog.all("emotes"):
		if def.get("kind", "") == "gesto" and is_instance_valid(actor):
			actor.play_emote(def.id)
			return


func play_emote(id: String) -> void:
	if is_instance_valid(actor):
		actor.play_emote(id)


## Gira o que estiver em foco.
func turn(amount: float) -> void:
	if is_zero_approx(amount):
		return
	if _view in [&"actor", &"face"]:
		_actor_yaw += amount
		if is_instance_valid(actor):
			actor.rotation.y = _actor_facing()
	elif _view in [&"vehicle", &"home"]:
		_spin = amount * 60.0
		lab.turntable.rotation.y += amount


## Caixa que envolve tudo que se vê num nó, no espaço dele.
static func visual_bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for n: Node in root.find_children("*", "VisualInstance3D", true, false):
		var v := n as VisualInstance3D
		if not v.is_visible_in_tree() or v is GPUParticles3D or v is Light3D:
			continue
		var b := inv * v.global_transform * v.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _actor_facing() -> float:
	# Frente = -Z; de frente para a câmera da vista "actor".
	return PI + deg_to_rad(VIEWS[&"actor"][1]) + _actor_yaw


func _drop_in(node: Node3D) -> void:
	var rest := node.position.y
	node.position.y = rest + 0.35
	create_tween().tween_property(node, "position:y", rest, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


# --- Câmera -------------------------------------------------------------------

func set_free(left: float, right: float, bottom := 0.0) -> void:
	_free = Vector2(left, right)
	_free_bottom = bottom


func view(id: StringName, instant := false) -> void:
	_view = id
	var to := _solve(id)
	if _tween:
		_tween.kill()
	if instant or not is_inside_tree():
		_pose = to
		return
	var from := _pose.duplicate()
	_tween = create_tween()
	_tween.tween_method(func(t: float) -> void:
		for key: String in to:
			_pose[key] = lerp(from[key], to[key], t), 0.0, 1.0, TRAVEL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Pose da câmera para a vista: distância pelo tamanho do assunto e desvio
## horizontal (nx, -1..1) para o meio da área livre.
func _solve(id: StringName) -> Dictionary:
	var v: Array = VIEWS.get(id, VIEWS[&"home"])
	var screen := get_viewport().get_visible_rect().size
	var aspect := screen.x / maxf(screen.y, 1.0)
	var nx := (_free.x - _free.y) / maxf(screen.x, 1.0)
	var tall := maxf(screen.y, 1.0)
	var ny := (_free_bottom - _top) / tall if _free_bottom > 0.0 else 0.0
	var dist: float = v[3]
	if dist <= 0.0:
		var free_half := maxf(1.0 - (_free.x + _free.y) / maxf(screen.x, 1.0), 0.3)
		dist = maxf(_car_len * 0.62 / (tan(deg_to_rad(FOV * 0.5)) * aspect * free_half), _car_len * 1.45)
		dist = maxf(dist, _car_len * 0.27 / (tan(deg_to_rad(FOV * 0.5)) * maxf(1.0 - (_free_bottom + _top) / tall, 0.3)))
	return {"target": v[0], "yaw": v[1], "pitch": v[2], "dist": dist, "nx": nx, "ny": ny}


func _process(delta: float) -> void:
	_time += delta
	# Inércia curta do giro da plataforma e respiração da câmera.
	if absf(_spin) > 0.01:
		_spin = lerpf(_spin, 0.0, 1.0 - exp(-5.0 * delta))
		lab.turntable.rotation.y += _spin * delta * 0.35
	var yaw := deg_to_rad(_pose.yaw + sin(_time * 0.31) * 0.8)
	var pitch := deg_to_rad(_pose.pitch + sin(_time * 0.23) * 0.3)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var target: Vector3 = _pose.target
	camera.position = target + dir * float(_pose.dist)
	camera.look_at(target)
	var screen := get_viewport().get_visible_rect().size
	var half := float(_pose.dist) * tan(deg_to_rad(FOV * 0.5))
	camera.h_offset = -float(_pose.nx) * half * screen.x / maxf(screen.y, 1.0)
	camera.v_offset = -float(_pose.ny) * half
