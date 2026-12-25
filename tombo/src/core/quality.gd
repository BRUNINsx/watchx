extends Node
## Qualidade gráfica e orçamento de física. Os outros sistemas perguntam aqui
## quantos fragmentos, partículas e corpos ativos podem existir.

signal changed()

const PRESETS := {
	"low": {"scale": 0.7, "msaa": Viewport.MSAA_DISABLED, "shadow": 1024, "shadow_dist": 40.0, "splits": 0,
		"glow": false, "particles": 0.4, "debris": 24, "bodies": 120, "ragdolls": 3, "lod": 4.0},
	"medium": {"scale": 0.85, "msaa": Viewport.MSAA_DISABLED, "shadow": 2048, "shadow_dist": 70.0, "splits": 1,
		"glow": true, "particles": 0.7, "debris": 48, "bodies": 200, "ragdolls": 5, "lod": 2.0},
	"high": {"scale": 1.0, "msaa": Viewport.MSAA_2X, "shadow": 2048, "shadow_dist": 110.0, "splits": 1,
		"glow": true, "particles": 1.0, "debris": 90, "bodies": 320, "ragdolls": 8, "lod": 1.0},
	"ultra": {"scale": 1.0, "msaa": Viewport.MSAA_4X, "shadow": 4096, "shadow_dist": 160.0, "splits": 2,
		"glow": true, "particles": 1.0, "debris": 140, "bodies": 450, "ragdolls": 12, "lod": 1.0},
}

var preset := "medium"
var values: Dictionary = PRESETS["medium"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.changed.connect(func(key: String) -> void:
		if key.begins_with("gfx/"):
			apply())
	apply()


func apply() -> void:
	var wanted := String(Settings.get_value("gfx/preset"))
	preset = _detect() if wanted == "auto" else wanted
	values = PRESETS.get(preset, PRESETS["medium"])
	Engine.max_fps = int(Settings.get_value("gfx/fps_cap"))
	var vp := get_viewport()
	vp.msaa_3d = values.msaa
	vp.scaling_3d_scale = values.scale
	vp.mesh_lod_threshold = values.lod
	RenderingServer.directional_shadow_atlas_set_size(values.shadow, true)
	changed.emit()


## Escolha inicial por memória e núcleos.
func _detect() -> String:
	if not OS.has_feature("mobile"):
		return "high"
	var ram_gb := float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	if ram_gb < 3.5 or OS.get_processor_count() < 6:
		return "low"
	return "medium" if ram_gb < 7.0 else "high"


## O mapa chama ao carregar o sol e o ambiente.
func setup_sun(sun: DirectionalLight3D, env: Environment) -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = values.shadow_dist
	sun.directional_shadow_mode = values.splits
	if env:
		env.glow_enabled = values.glow


func debris_limit() -> int:
	return values.debris


func particle_scale() -> float:
	return values.particles


func body_limit() -> int:
	return values.bodies


func ragdoll_limit() -> int:
	return values.ragdolls
