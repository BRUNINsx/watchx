class_name ToolSpawn
extends SandboxTool
## Criar: a prévia fantasma mostra onde vai nascer; cada toque cria mais um do
## mesmo. O item vem do catálogo.

const GHOST := preload("res://src/sandbox/fx/outline.gdshader")
const REACH := 30.0

## {kind, id, name, look}
var item: Dictionary = {}
var placer := SandboxPlacer.new()

var _ghost: Node3D
var _box := AABB()
var _material: ShaderMaterial


func _init() -> void:
	id = "spawn"
	title = "Criar"
	icon = "spawn"
	hint = "Escolha no catálogo e toque em Criar"
	_material = ShaderMaterial.new()
	_material.shader = GHOST
	_material.set_shader_parameter("color", UiKit.CYAN)
	_material.set_shader_parameter("fill", 0.38)
	_material.set_shader_parameter("pulse", 1.0)


func enter() -> void:
	if item.is_empty():
		mode.catalog_requested.emit()
	else:
		_build_ghost()


func exit() -> void:
	_clear_ghost()


func set_item(new_item: Dictionary) -> void:
	item = new_item
	placer.reset()
	hint = String(item.get("name", ""))
	_build_ghost()
	changed.emit()


func primary_label() -> String:
	return "Criar" if not item.is_empty() else "Escolher"


func secondary_label() -> String:
	return "Girar" if not item.is_empty() else ""


func actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": "catalog", "icon": "catalog", "label": "Catálogo"}]
	if item.is_empty():
		return out
	out.append({"id": "grid", "icon": "grid", "label": placer.grid_label(), "on": placer.grid > 0.0})
	if item.kind == "prop":
		out.append({"id": "tilt", "icon": "tilt", "label": "Tombar"})
		out.append({"id": "align", "icon": "align", "label": "Na rampa" if placer.align else "Em pé", "on": placer.align})
	return out


func action(action_id: String, pressed: bool) -> void:
	if not pressed:
		return
	match action_id:
		"catalog":
			mode.catalog_requested.emit()
		"grid":
			placer.next_grid()
		"tilt":
			placer.tilt = wrapf(placer.tilt + PI * 0.5, 0.0, TAU)
		"align":
			placer.align = not placer.align
	changed.emit()


func secondary_pressed() -> void:
	placer.turn()


func primary_pressed() -> void:
	if item.is_empty():
		mode.catalog_requested.emit()
		return
	var extra := {}
	if item.kind == "actor":
		extra["look"] = SandboxLooks.make(item.id)
	elif item.kind == "vehicle":
		extra["setup"] = {}
	mode.undo.begin("Criar", [])
	var e := mode.world.spawn(item.kind, "" if item.kind == "actor" else item.id, spot(), extra)
	if e == null:
		mode.undo.cancel()
		return
	mode.undo.created(mode.world.uid_of(e))
	mode.undo.commit()
	mode.last_item = item
	if item.kind != "prop":
		mode.selection.set_items([e])
	mode.touch()
	Fx.burst(&"dust", spot().origin, Vector3.UP, 0.4)
	Sfx.ui("spawn")


## Onde o item nasceria agora.
func spot() -> Transform3D:
	var aim := mode.aim
	var at := aim.position
	var normal := aim.normal
	if not aim.hit or aim.origin.distance_to(at) > REACH:
		at = aim.origin + aim.direction * 8.0
		normal = Vector3.UP
	var saved := placer.align
	# Gente e carro nascem em pé; só objeto acompanha parede e rampa.
	placer.align = saved and item.get("kind", "") == "prop" and normal.y > 0.2
	var xf := placer.place(_box, at, normal, aim.flat_forward())
	placer.align = saved
	return xf


func tick(_delta: float) -> void:
	if _ghost:
		_ghost.global_transform = spot()


func _build_ghost() -> void:
	_clear_ghost()
	if item.is_empty():
		return
	var model := mode.models.get_model(item)
	_box = mode.models.get_box(item)
	_ghost = model.duplicate()
	_ghost.name = "Ghost"
	SandboxVisuals.set_material(_ghost, _material)
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mode.add_child(_ghost)


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
