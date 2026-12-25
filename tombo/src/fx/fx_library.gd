class_name FxLibrary
extends RefCounted
## Receitas dos efeitos e fábrica de emissores. Poucos materiais: tufo, brilho,
## estrela, chama e lasca; o resto é número no shader de movimento.

const MOVE := preload("res://src/fx/particula.gdshader")

## look, amount, life e os parâmetros do shader. `with`: efeito que sai junto,
## com a fração de força.
const KINDS := {
	&"dust": {"look": "puff", "amount": 14, "life": 0.9, "speed": Vector2(0.6, 2.4), "spread": 0.95, "radius": 0.2, "gravity": -0.25, "drag": 2.6,
		"size": Vector2(0.28, 0.6), "grow": 1.3, "spin": 0.8, "color_a": Color(0.80, 0.74, 0.64, 0.46), "color_b": Color(0.66, 0.60, 0.52, 0.36)},
	&"smoke": {"look": "puff", "amount": 20, "life": 2.0, "speed": Vector2(1.0, 4.2), "spread": 0.8, "radius": 0.45, "gravity": -1.3, "drag": 1.9,
		"size": Vector2(0.7, 1.5), "grow": 1.5, "spin": 0.6, "color_a": Color(0.20, 0.19, 0.20, 0.72), "color_b": Color(0.42, 0.40, 0.39, 0.6)},
	&"sparks": {"look": "streak", "amount": 26, "life": 0.55, "speed": Vector2(3.0, 11.0), "spread": 0.8, "radius": 0.05, "gravity": 14.0, "drag": 0.6,
		"size": Vector2(0.10, 0.24), "shape": Vector3(0.28, 1.6, 1.0), "bounce": 0.35, "shrink": 1.0,
		"color_a": Color(1.0, 0.92, 0.55), "color_b": Color(1.0, 0.62, 0.16), "color_end": Color(0.9, 0.2, 0.04), "end_mix": 0.9},
	&"glass": {"look": "shard", "amount": 30, "life": 1.5, "speed": Vector2(1.2, 6.0), "spread": 0.85, "radius": 0.3, "gravity": 11.0, "drag": 0.35,
		"size": Vector2(0.03, 0.10), "shape": Vector3(1.0, 1.3, 0.2), "spin": 16.0, "tumble": true, "bounce": 0.28, "shrink": 1.0,
		"color_a": Color(0.72, 0.90, 0.92), "color_b": Color(0.93, 1.0, 1.0)},
	&"wood": {"look": "chip", "amount": 20, "life": 1.5, "speed": Vector2(1.4, 5.6), "spread": 0.9, "radius": 0.25, "gravity": 11.0, "drag": 0.5,
		"size": Vector2(0.05, 0.12), "shape": Vector3(0.45, 2.4, 0.3), "spin": 14.0, "tumble": true, "bounce": 0.3, "shrink": 1.0,
		"color_a": Color(0.74, 0.52, 0.30), "color_b": Color(0.50, 0.32, 0.18), "with": [&"dust", 0.45]},
	&"concrete": {"look": "chip", "amount": 20, "life": 1.4, "speed": Vector2(1.2, 5.4), "spread": 0.9, "radius": 0.2, "gravity": 13.0, "drag": 0.35,
		"size": Vector2(0.04, 0.14), "shape": Vector3(1.0, 0.8, 1.1), "spin": 12.0, "tumble": true, "bounce": 0.22, "shrink": 1.0,
		"color_a": Color(0.72, 0.70, 0.67), "color_b": Color(0.50, 0.49, 0.48), "with": [&"dust", 0.8]},
	&"dirt": {"look": "chip", "amount": 22, "life": 1.0, "speed": Vector2(1.4, 5.0), "spread": 0.6, "radius": 0.2, "gravity": 13.0, "drag": 0.5,
		"size": Vector2(0.03, 0.11), "spin": 10.0, "tumble": true, "bounce": 0.08, "shrink": 1.0,
		"color_a": Color(0.42, 0.28, 0.17), "color_b": Color(0.30, 0.20, 0.13), "with": [&"dust", 0.5]},
	&"metal": {"look": "chip", "amount": 14, "life": 1.6, "speed": Vector2(1.8, 6.5), "spread": 0.8, "radius": 0.15, "gravity": 12.0, "drag": 0.3,
		"size": Vector2(0.03, 0.09), "shape": Vector3(1.4, 1.0, 0.35), "spin": 18.0, "tumble": true, "bounce": 0.4, "shrink": 1.0,
		"color_a": Color(0.72, 0.74, 0.78), "color_b": Color(0.34, 0.35, 0.38), "with": [&"sparks", 0.7]},
	&"confetti": {"look": "chip", "amount": 60, "life": 3.2, "speed": Vector2(4.0, 10.0), "spread": 0.5, "radius": 0.3, "gravity": 4.0, "drag": 1.6,
		"size": Vector2(0.06, 0.11), "shape": Vector3(1.0, 1.5, 0.08), "spin": 12.0, "tumble": true, "bounce": 0.0, "shrink": 1.0, "rainbow": 1.0},
	&"stars": {"look": "star", "amount": 7, "life": 0.9, "speed": Vector2(1.6, 3.6), "spread": 0.9, "radius": 0.15, "gravity": 2.0, "drag": 2.2,
		"size": Vector2(0.16, 0.30), "spin": 5.0, "shrink": 1.0, "color_a": Color(1.0, 0.86, 0.22), "color_b": Color(1.0, 0.70, 0.12)},
	&"fire": {"look": "flame", "amount": 26, "life": 0.6, "speed": Vector2(1.5, 7.0), "spread": 1.0, "radius": 0.5, "gravity": -3.0, "drag": 3.0,
		"size": Vector2(0.9, 2.0), "grow": 0.6, "spin": 0.8, "color_a": Color(1.0, 0.78, 0.30, 0.9), "color_b": Color(1.0, 0.45, 0.10, 0.9), "color_end": Color(0.85, 0.20, 0.05), "end_mix": 0.8},
}
## Contínuos (attach). "tire" é interno: fumaça da roda patinando.
const STREAMS := {
	&"smoke": {"look": "puff", "amount": 18, "life": 1.7, "speed": Vector2(0.8, 1.7), "spread": 0.25, "radius": 0.15, "gravity": -1.4, "drag": 0.8,
		"size": Vector2(0.3, 0.6), "grow": 2.2, "spin": 0.7, "color_a": Color(0.16, 0.16, 0.17, 0.62), "color_b": Color(0.40, 0.39, 0.39, 0.5)},
	&"steam": {"look": "puff", "amount": 16, "life": 1.2, "speed": Vector2(1.4, 2.6), "spread": 0.2, "radius": 0.08, "gravity": -0.8, "drag": 1.2,
		"size": Vector2(0.2, 0.4), "grow": 2.4, "spin": 0.7, "color_a": Color(0.95, 0.96, 0.98, 0.4), "color_b": Color(0.85, 0.88, 0.92, 0.32)},
	&"exhaust": {"look": "puff", "amount": 10, "life": 0.7, "speed": Vector2(0.8, 1.6), "spread": 0.15, "radius": 0.03, "gravity": -0.4, "drag": 1.6,
		"size": Vector2(0.08, 0.16), "grow": 2.4, "spin": 0.7, "color_a": Color(0.62, 0.62, 0.64, 0.3), "color_b": Color(0.45, 0.45, 0.47, 0.26)},
	&"fire": {"look": "flame", "amount": 22, "life": 0.6, "speed": Vector2(0.8, 2.2), "spread": 0.2, "radius": 0.18, "gravity": -3.0, "drag": 0.6,
		"size": Vector2(0.35, 0.7), "grow": -0.4, "color_a": Color(1.0, 0.80, 0.30, 0.9), "color_b": Color(1.0, 0.45, 0.10, 0.9), "color_end": Color(0.7, 0.08, 0.02), "end_mix": 1.0},
	&"tire": {"look": "puff", "amount": 16, "life": 1.1, "speed": Vector2(0.4, 1.4), "spread": 0.7, "radius": 0.12, "gravity": -0.5, "drag": 1.4,
		"size": Vector2(0.3, 0.5), "grow": 2.6, "spin": 0.9, "color_a": Color(0.90, 0.90, 0.92, 0.36), "color_b": Color(0.74, 0.74, 0.77, 0.3)},
}

static var _meshes := {}


## Emissor pronto. Cada um tem o próprio material de movimento (força e piso
## mudam por disparo); malha e material de desenho são divididos.
static func build(recipe: Dictionary, one_shot: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = one_shot
	p.explosiveness = 0.97 if one_shot else 0.0
	p.lifetime = recipe.life
	p.local_coords = false
	p.fixed_fps = 30
	p.interpolate = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if one_shot else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	p.visibility_aabb = AABB(Vector3(-7, -7, -7), Vector3(14, 14, 14))
	p.draw_pass_1 = mesh_for(recipe.look)
	if recipe.look == "streak":
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var m := ShaderMaterial.new()
	m.shader = MOVE
	for key: String in recipe:
		if key not in ["look", "amount", "life", "with"]:
			m.set_shader_parameter(key, recipe[key])
	p.process_material = m
	p.emitting = false
	size_for_quality(p, recipe)
	return p


static func size_for_quality(p: GPUParticles3D, recipe: Dictionary) -> void:
	p.amount = maxi(roundi(float(recipe.amount) * Quality.particle_scale()), 4)


static func mesh_for(look: String) -> Mesh:
	if _meshes.has(look):
		return _meshes[look]
	var mesh: PrimitiveMesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	match look:
		"chip", "shard":
			mesh = BoxMesh.new() if look == "chip" else PrismMesh.new()
			(mesh as Mesh).set("size", Vector3.ONE)
			mat.roughness = 0.9 if look == "chip" else 0.15
			if look == "shard":
				# Caco quase branco: precisa brilhar mesmo na sombra.
				mat.emission_enabled = true
				mat.emission = Color(0.30, 0.42, 0.44)
		_:
			mesh = QuadMesh.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.albedo_texture = load("res://assets/fx/%s.png" % {"puff": "fumaca", "streak": "faisca", "star": "estrela", "flame": "chama"}[look])
			mat.disable_receive_shadows = true
			if look != "streak":
				mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
				mat.billboard_keep_scale = true
				mat.particles_anim_h_frames = 2 if look == "puff" else 1
				mat.particles_anim_v_frames = 2 if look == "puff" else 1
			if look == "streak":  # chama aditiva some contra o céu claro
				mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = mat
	_meshes[look] = mesh
	return mesh


static func release() -> void:
	_meshes.clear()
