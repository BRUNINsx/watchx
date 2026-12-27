extends Node
## Qualidade gráfica e orçamento de física. Os outros sistemas perguntam aqui
## quantos carros, pedestres e partículas podem existir.

signal changed()

## `height`: linhas desenhadas em 3D (a interface fica nativa). `lod`: erro aceito,
## em px de uma tela de LOD_WIDTH. `prop_shadow`: até onde um objeto de ~1,5 m faz sombra.
const PRESETS := {
	"low": {"height": 600, "cars": 12, "peds": 14, "mirrors": 1, "msaa": Viewport.MSAA_DISABLED, "shadow": 1024, "shadow_dist": 38.0, "splits": 0, "soft": 0,
		"prop_shadow": 13.0, "aniso": 1, "glow": false, "particles": 0.4, "ragdolls": 3, "lod": 3.5},
	"medium": {"height": 720, "cars": 20, "peds": 26, "mirrors": 2, "msaa": Viewport.MSAA_DISABLED, "shadow": 2048, "shadow_dist": 65.0, "splits": 1, "soft": 1,
		"prop_shadow": 24.0, "aniso": 2, "glow": true, "particles": 0.7, "ragdolls": 5, "lod": 1.6},
	"high": {"height": 1080, "cars": 30, "peds": 40, "mirrors": 3, "msaa": Viewport.MSAA_2X, "shadow": 2048, "shadow_dist": 100.0, "splits": 1, "soft": 2,
		"prop_shadow": 45.0, "aniso": 2, "glow": true, "particles": 1.0, "ragdolls": 8, "lod": 0.8},
	"ultra": {"height": 2160, "cars": 40, "peds": 60, "mirrors": 3, "msaa": Viewport.MSAA_4X, "shadow": 4096, "shadow_dist": 160.0, "splits": 2, "soft": 3,
		"prop_shadow": 120.0, "aniso": 3, "glow": true, "particles": 1.0, "ragdolls": 12, "lod": 0.5},
}
const LOD_WIDTH := 1280.0

var preset := "medium"
var values: Dictionary = PRESETS["medium"]
var dynamic := DynamicResolution.new()
var heat := HeatGuard.new()
var _last_frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.changed.connect(func(key: String) -> void:
		if key == "gfx/preset":
			apply()
		elif key.begins_with("gfx/"):
			_apply_pace())
	get_viewport().size_changed.connect(_apply_size)
	heat.changed.connect(_apply_size)
	add_child(heat)
	apply()


func apply() -> void:
	var wanted := String(Settings.get_value("gfx/preset"))
	preset = DeviceProfile.detect() if wanted == "auto" else wanted
	values = PRESETS.get(preset, PRESETS["medium"])
	var vp := get_viewport()
	vp.msaa_3d = values.msaa
	vp.anisotropic_filtering_level = values.aniso
	RenderingServer.directional_shadow_atlas_set_size(values.shadow, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(values.soft)
	_apply_pace()
	_apply_size()
	changed.emit()


## Taxa de quadros e resolução dinâmica: não mexem em malhas nem sombras.
func _apply_pace() -> void:
	Engine.max_fps = int(Settings.get_value("gfx/fps_cap"))
	var on: bool = has_dynamic_resolution() and Settings.get_value("gfx/dynamic_resolution") and DisplayServer.get_name() != "headless"
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	set_process(on)
	dynamic.reset()
	_apply_size()


## No GL Compatibility cada mudança de escala apaga as cores por instância por um
## quadro: carros e pessoas piscariam em preto.
func has_dynamic_resolution() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"


func _apply_size() -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = render_scale(vp.get_window().size) * dynamic.factor * heat.scale()
	vp.mesh_lod_threshold = lod_threshold(vp.get_window().size.x)


## Fração da tela desenhada em 3D: o mesmo preset pesa o mesmo em 720p e em 1440p.
func render_scale(window: Vector2i) -> float:
	return clampf(float(values.height) / maxf(minf(window.x, window.y), 1.0), 0.25, 1.0)


## O motor mede o LOD em px da janela; sem isto, tela densa pediria malha mais
## pesada justamente no celular.
func lod_threshold(width: float) -> float:
	return float(values.lod) * maxf(width, 1.0) / LOD_WIDTH


func _process(_delta: float) -> void:
	# Relógio de verdade: o delta do motor muda com câmera lenta e é suavizado.
	var now := Time.get_ticks_usec()
	var real := (now - _last_frame) / 1000.0
	_last_frame = now
	if dynamic.add(real, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), frame_budget_ms()):
		_apply_size()


## Quanto cada quadro pode durar: o limite escolhido ou o da tela, o que for mais lento.
func frame_budget_ms() -> float:
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz <= 1.0:
		hz = 60.0
	return 1000.0 / (hz if Engine.max_fps <= 0 else minf(hz, Engine.max_fps))


## O mapa chama ao carregar o sol e o ambiente.
func setup_sun(sun: DirectionalLight3D, env: Environment) -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = values.shadow_dist
	sun.directional_shadow_mode = values.splits
	# Desvio curto ou raio largo com poucas amostras: o chão ao sol fica pontilhado.
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 2.4
	sun.shadow_blur = 0.5 if values.soft < 2 else 1.2
	if env:
		env.glow_enabled = values.glow
		# Sem Vulkan o sol é somado em outra passada, já em sRGB: estoura o claro e
		# apaga a sombra. Compensa uma vez por mapa.
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			_scale_once(sun, "light_energy", 0.6)
			_scale_once(env, "ambient_light_energy", 1.3)


## A marca fica no próprio objeto: o ambiente do mapa é reaproveitado entre partidas.
func _scale_once(what: Object, property: String, by: float) -> void:
	if not what.has_meta(&"toned"):
		what.set_meta(&"toned", true)
		what.set(property, float(what.get(property)) * by)


## Até que distância algo de `size` metros projeta sombra. Sombra é um desenho a
## mais por cascata, e a de um caixote a 40 m mal ocupa um pixel do mapa de sombra.
func shadow_range(size: float) -> float:
	return float(values.prop_shadow) * clampf(size / 1.5, 0.6, 3.0)


## Fração das partículas de cada efeito.
func particle_scale() -> float:
	return values.particles


## Carros do trânsito simulados ao mesmo tempo em volta do jogador.
func car_limit() -> int:
	return values.cars


func pedestrian_limit() -> int:
	return values.peds


func ragdoll_limit() -> int:
	return values.ragdolls


## Quantos espelhos têm imagem de verdade (1 = só o interno).
func mirror_count() -> int:
	return int(values.mirrors) if Settings.get_value("gfx/mirrors") else 0
