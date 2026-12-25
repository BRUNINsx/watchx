class_name SandboxPaint
extends RefCounted
## Pintura de qualquer objeto: cópia do material com outra cor, guardada em
## cache para que cem caixas azuis usem um material só.

const COLOR := &"sb_color"
const ORIGINAL := &"sb_original"

static var _cache: Dictionary = {}   # "id do material|cor" -> Material


static func color_of(e: Node3D) -> String:
	return e.get_meta(COLOR, "")


## `html` vazio devolve a cor de fábrica.
static func apply(e: Node3D, html: String) -> void:
	var paint := html if html.is_empty() or Color.html_is_valid(html) else ""
	if paint == color_of(e):
		return
	e.set_meta(COLOR, paint)
	if e is Vehicle:
		var v := e as Vehicle
		var factory: Dictionary = v.setup_data.get("paint", {})
		v.visual.apply_paint(factory if paint.is_empty() else factory.merged({"body": paint}, true))
		return
	if e is Actor:
		return
	for n: Node in e.find_children("*", "MeshInstance3D", true, false):
		_paint_mesh(n as MeshInstance3D, paint)


static func _paint_mesh(mi: MeshInstance3D, html: String) -> void:
	if mi.mesh == null:
		return
	if not mi.has_meta(ORIGINAL):
		var originals: Array = []
		for i in mi.mesh.get_surface_count():
			originals.append([mi.get_surface_override_material(i), mi.get_active_material(i)])
		mi.set_meta(ORIGINAL, originals)
	var saved: Array = mi.get_meta(ORIGINAL)
	for i in mini(saved.size(), mi.mesh.get_surface_count()):
		if html.is_empty():
			mi.set_surface_override_material(i, saved[i][0])
		elif saved[i][1] is BaseMaterial3D and not _keeps_color(saved[i][1]):
			mi.set_surface_override_material(i, _tinted(saved[i][1], html))
		elif saved[i][1] is ShaderMaterial and _has_paint(saved[i][1]):
			mi.set_surface_override_material(i, _tinted(saved[i][1], html))


## Vidro e luz continuam como são.
static func _keeps_color(m: BaseMaterial3D) -> bool:
	return m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or m.emission_enabled


static func _has_paint(m: ShaderMaterial) -> bool:
	return m.shader != null and m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == "pintura")


static func _tinted(base: Material, html: String) -> Material:
	var key := "%d|%s" % [base.get_instance_id(), html]
	if not _cache.has(key):
		var m := base.duplicate() as Material
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter(&"pintura", Color.html(html))
		else:
			(m as BaseMaterial3D).albedo_color = Color.html(html)
		_cache[key] = m
	return _cache[key]


## Chamado ao sair do modo: o cache guarda materiais de um mapa que vai embora.
static func clear_cache() -> void:
	_cache.clear()
