class_name ToolScale
extends SandboxTool
## Tamanho de 0,25x a 4x. A massa acompanha o volume (cubo da escala).

const STEP := 1.25


func _init() -> void:
	id = "scale"
	title = "Tamanho"
	icon = "scale"
	hint = "De 0,25x a 4x, com a massa junto"


func primary_label() -> String:
	return "Maior"


func secondary_label() -> String:
	return "Menor"


func actions() -> Array[Dictionary]:
	return [{"id": "one", "icon": "one", "label": "Original"}]


func action(_action_id: String, pressed: bool) -> void:
	if pressed:
		_resize(func(_s: float) -> float: return 1.0)


func primary_pressed() -> void:
	_resize(func(s: float) -> float: return s * STEP)


func secondary_pressed() -> void:
	_resize(func(s: float) -> float: return s / STEP)


func _resize(next: Callable) -> void:
	var list := need_targets()
	if list.is_empty():
		return
	var props := list.filter(func(e: Node3D) -> bool: return e is Prop)
	if props.is_empty():
		say("Só objetos mudam de tamanho")
		return
	apply_all("Tamanho", props, func(e: Node3D) -> void: resize(mode, e, next.call(SandboxItem.scale_of(e))))
	var s := SandboxItem.scale_of(props[0])
	say("%s x  ·  %s" % [str(snappedf(s, 0.01)).replace(".", ","), mass_text(SandboxItem.mass_of(props[0]))])


## Mantém a base no lugar e refaz as ligações, que guardam a medida antiga.
static func resize(m: SandboxMode, e: Node3D, s: float) -> void:
	var old := SandboxItem.scale_of(e)
	s = clampf(s, SandboxItem.MIN_SCALE, SandboxItem.MAX_SCALE)
	if is_equal_approx(s, old):
		return
	var uid := m.world.uid_of(e)
	var kept: Array = []
	for l: SandboxLink in m.links.links_of(uid):
		var data := m.links.capture(l)
		for end: String in ["a", "b"]:
			if int(data[end]) == uid:
				data[end + "_local"] = SandboxJson.from_vec(SandboxJson.to_vec(data[end + "_local"]) * s / old)
		kept.append(data)
		m.links.remove(l.uid)
	var bottom := SandboxVisuals.world_aabb(e).position.y
	SandboxItem.set_scale(e, s)
	var sunk := bottom - SandboxVisuals.world_aabb(e).position.y
	SandboxItem.place(e, SandboxItem.transform_of(e).translated(Vector3.UP * sunk))
	m.links.restore_all(kept)


static func mass_text(kg: float) -> String:
	if kg >= 1000.0:
		return ("%.1f t" % (kg / 1000.0)).replace(".", ",")
	return "%d kg" % roundi(kg) if kg >= 10.0 else ("%.1f kg" % kg).replace(".", ",")
