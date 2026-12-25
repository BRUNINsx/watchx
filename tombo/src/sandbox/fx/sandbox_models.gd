class_name SandboxModels
extends Node
## Modelo visual de cada item do catálogo, para a prévia e para a miniatura.
## Nada é feito antes de alguém pedir; o que já foi feito fica guardado.

signal thumb_ready(key: String, texture: Texture2D)

const THUMB_SIZE := Vector2i(208, 156)

var world: SandboxWorld

var _models: Dictionary = {}   # chave -> Node3D fora da árvore
var _boxes: Dictionary = {}    # chave -> AABB
var _thumbs: Dictionary = {}   # chave -> Texture2D
var _queue: Array[Dictionary] = []
var _busy := false
var _viewport: SubViewport
var _camera: Camera3D
var _stage: Node3D


static func key_of(item: Dictionary) -> String:
	return "%s/%s" % [item.get("kind", ""), item.get("id", "")]


func get_model(item: Dictionary) -> Node3D:
	var key := key_of(item)
	if not _models.has(key):
		_build(item, key)
	return _models[key]


func get_box(item: Dictionary) -> AABB:
	get_model(item)
	return _boxes[key_of(item)]


## Textura pronta, ou null: aí ela chega depois por `thumb_ready`.
func thumb(item: Dictionary) -> Texture2D:
	var key := key_of(item)
	if _thumbs.has(key):
		return _thumbs[key]
	if not _queue.any(func(q: Dictionary) -> bool: return key_of(q) == key):
		_queue.append(item)
		_work()
	return null


## Quem saiu da tela não precisa mais de miniatura.
func drop_queue() -> void:
	_queue.clear()


func _exit_tree() -> void:
	for key: String in _models:
		(_models[key] as Node3D).free()
	_models.clear()
	_queue.clear()


## Cria a coisa de verdade por um instante, copia as malhas e descarta.
func _build(item: Dictionary, key: String) -> void:
	var e: Node3D = null
	match item.get("kind", ""):
		"prop":
			e = world.make_prop.call(item.id)
		"vehicle":
			e = world.make_vehicle.call(item.id, {})
		"actor":
			e = world.make_actor.call()
	if e == null:
		_models[key] = Node3D.new()
		_boxes[key] = AABB(Vector3.ONE * -0.25, Vector3.ONE * 0.5)
		return
	e.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(e)
	if e is Actor:
		(e as Actor).apply_look(SandboxLooks.make(item.id))
	_boxes[key] = SandboxVisuals.local_aabb(e)
	_models[key] = SandboxVisuals.snapshot(e)
	e.free()


func _work() -> void:
	if _busy:
		return
	_busy = true
	_make_stage()
	while not _queue.is_empty() and is_inside_tree():
		var item: Dictionary = _queue.pop_front()
		var key := key_of(item)
		var model := get_model(item).duplicate() as Node3D
		_stage.add_child(model)
		_frame(_boxes[key])
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var image := _viewport.get_texture().get_image()
		model.free()
		if image and not image.is_empty():
			_thumbs[key] = ImageTexture.create_from_image(image)
			thumb_ready.emit(key, _thumbs[key])
		# Um por quadro: a gaveta abre na hora e as fotos vão aparecendo.
		await get_tree().process_frame
	_busy = false


func _frame(box: AABB) -> void:
	var center := box.get_center()
	var radius := maxf(box.size.length() * 0.5, 0.1)
	var dir := Vector3(0.62, 0.42, -1.0).normalized()
	_camera.position = center + dir * radius / sin(deg_to_rad(_camera.fov * 0.5)) * 0.98
	_camera.look_at_from_position(_camera.position, center)
	_camera.near = radius * 0.05
	_camera.far = radius * 12.0


func _make_stage() -> void:
	if _viewport:
		return
	_viewport = SubViewport.new()
	_viewport.size = THUMB_SIZE
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	_camera = Camera3D.new()
	_camera.fov = 28.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9c6e0")
	env.ambient_light_energy = 0.75
	_camera.environment = env
	_stage.add_child(_camera)
	for l: Array in [[Vector3(-42, 150, 0), 1.25, Color("fff3dc")], [Vector3(-10, -70, 0), 0.45, Color("9fd4ff")]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = l[0]
		light.light_energy = l[1]
		light.light_color = l[2]
		_stage.add_child(light)
