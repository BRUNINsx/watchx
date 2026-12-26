class_name MapAir
extends GPUParticles3D
## O que voa no ar do mapa (neve, poeira, papel picado). Uma caixa de partículas
## que anda com a câmera: barata e sempre em volta de quem joga.

## tipo -> [quantidade, tamanho, cor, vento mínimo, vento máximo, giro, vida]
const KINDS := {
	&"neve": [420, 0.075, Color(1, 1, 1, 0.9), Vector3(-1.2, -1.9, 0.2), 0.7, 7.0],
	&"poeira": [130, 0.05, Color(1.0, 0.86, 0.62, 0.45), Vector3(2.6, -0.05, 0.5), 1.0, 6.0],
	&"confete": [110, 0.10, Color(1, 1, 1, 1), Vector3(0.3, -1.0, 0.1), 0.6, 8.0],
}
const CONFETTI := [Color("ffc21a"), Color("e23b3b"), Color("2f9e62"), Color("3a86c8"), Color("f26a9c")]
const BOX := Vector3(22, 8, 22)

@export var kind := &"neve"


func _ready() -> void:
	var k: Array = KINDS[kind]
	amount = maxi(int(k[0] * Quality.particle_scale()), 24)
	lifetime = k[5]
	preprocess = k[5]
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visibility_aabb = AABB(-BOX * 1.6, BOX * 3.2)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = BOX
	mat.gravity = Vector3.ZERO
	var wind: Vector3 = k[3]
	mat.direction = wind.normalized()
	mat.spread = 12.0
	mat.initial_velocity_min = wind.length() * (1.0 - k[4] * 0.4)
	mat.initial_velocity_max = wind.length() * (1.0 + k[4] * 0.6)
	mat.scale_min = 0.5
	mat.scale_max = 1.3
	mat.turbulence_enabled = false
	if kind == &"confete":
		var ramp := Gradient.new()
		ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
		ramp.colors = PackedColorArray(CONFETTI)
		var tex := GradientTexture1D.new()
		tex.gradient = ramp
		mat.color_initial_ramp = tex
	process_material = mat
	draw_pass_1 = _flake(k[1], k[2])


func _flake(size: float, tint: Color) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size * (0.55 if kind == &"confete" else 1.0))
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = tint
	if kind != &"confete":
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.albedo_texture = _soft_dot()
	quad.material = look
	return quad


func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.35, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 16
	t.height = 16
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		global_position = cam.global_position + Vector3.UP * 2.0 - cam.global_basis.z * 8.0
