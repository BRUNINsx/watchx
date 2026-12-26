extends RefCounted
## Sol, céu, neblina e mar dos mapas. O padrão é o fim de tarde da Vila; o
## layout do mapa troca o que quiser em "env" (cores em [r, g, b]).

const BASE := {
	"sky": "ceu_tarde", "sky_energy": 1.0,
	"sun_dir": [-0.75, 0.66, 0.66],   # do chão para o sol
	"sun": [1.0, 0.86, 0.66], "sun_energy": 1.75,
	"ambient": [0.70, 0.76, 0.90], "ambient_energy": 0.9,
	"fog": [0.78, 0.74, 0.72], "fog_begin": 60.0, "fog_end": 700.0, "fog_density": 0.72,
	"exposure": 1.0, "saturation": 1.0, "contrast": 1.04, "glow": 0.35, "glow_from": 1.1,
}


static func add_to(scene: Node3D, data: Dictionary) -> void:
	var v := BASE.duplicate()
	v.merge(data.get("env", {}), true)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://assets/textures/%s.webp" % v.sky)
	pano.energy_multiplier = v.sky_energy
	env.sky = Sky.new()
	env.sky.sky_material = pano
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _color(v.ambient)
	env.ambient_light_energy = v.ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = v.exposure
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = _color(v.fog)
	env.fog_depth_begin = v.fog_begin
	env.fog_depth_end = v.fog_end
	env.fog_depth_curve = 1.0
	env.fog_density = v.fog_density
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = v.glow
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = v.glow_from
	env.adjustment_enabled = true
	env.adjustment_saturation = v.saturation
	env.adjustment_contrast = v.contrast
	var node := WorldEnvironment.new()
	node.name = "Env"
	node.environment = env
	scene.add_child(node)
	node.owner = scene
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.look_at_from_position(Vector3(v.sun_dir[0], v.sun_dir[1], v.sun_dir[2]), Vector3.ZERO)
	sun.position = Vector3(0, 40, 0)
	sun.light_color = _color(v.sun)
	sun.light_energy = v.sun_energy
	sun.light_angular_distance = 0.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_blend_splits = true
	scene.add_child(sun)
	sun.owner = scene
	if data.has("sea"):
		_sea(scene, data.sea)
	if data.has("air"):
		var air := MapAir.new()
		air.name = "Air"
		air.kind = StringName(data.air)
		scene.add_child(air)
		air.owner = scene


static func _color(c: Array) -> Color:
	return Color(c[0], c[1], c[2])


## [z da praia, altura]: plano do mar até o horizonte.
static func _sea(scene: Node3D, spec: Array) -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 700)
	sea.mesh = plane
	sea.material_override = load("res://assets/textures/mar.tres")
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.position = Vector3(0, spec[1], float(spec[0]) + 350.0)
	scene.add_child(sea)
	sea.owner = scene
