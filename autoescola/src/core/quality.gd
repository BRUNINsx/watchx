extends Node
## Nível gráfico. Junta num lugar só quanto o jogo pode gastar: pontos desenhados,
## sombras, carros e pedestres simulados, espelhos e partículas.

signal changed()

## Cada linha traz os quatro níveis, do mais leve ao mais pesado.
const LEVELS := ["low", "medium", "high", "ultra"]
const TABLE := {
	"lines": [576, 720, 1080, 1440],        # altura do 3D em linhas
	"traffic": [10, 18, 28, 40],
	"walkers": [12, 24, 40, 60],
	"fallen": [2, 4, 6, 10],
	"mirrors": [1, 2, 3, 3],
	"sun_map": [1024, 2048, 3072, 4096],
	"sun_reach": [40.0, 60.0, 95.0, 150.0],
	"sun_steps": [0, 1, 1, 2],              # 0 = um mapa, 1 = dois, 2 = quatro
	"sun_soft": [0, 1, 2, 3],
	"sharp_edges": [0, 0, 1, 2],            # MSAA
	"texture": [1, 2, 2, 3],
	"detail": [3.0, 1.75, 1.0, 0.6],        # erro de malha aceito, em pontos de uma tela HD
	"shine": [false, true, true, true],
	"dust": [0.35, 0.7, 1.0, 1.0],
}

var preset := "medium"
var pacer := FramePacer.new()
var _i := 1


func _ready() -> void:
	add_child(pacer)
	pacer.scale_changed.connect(func(_v: float) -> void: _resize())
	get_viewport().size_changed.connect(_resize)
	Settings.changed.connect(_on_setting)
	apply()


func _on_setting(key: String) -> void:
	match key:
		"gfx/preset":
			apply()
		"gfx/fps_cap", "gfx/dynamic_resolution", "gfx/cool":
			pacer.restart()
			_resize()
		"gfx/mirrors":
			changed.emit()


func get_level(what: String) -> Variant:
	return TABLE[what][_i]


func apply() -> void:
	var asked: String = Settings.get_value("gfx/preset")
	preset = asked if asked in LEVELS else guess()
	_i = LEVELS.find(preset)
	var view := get_viewport()
	view.msaa_3d = get_level("sharp_edges")
	view.anisotropic_filtering_level = get_level("texture")
	RenderingServer.directional_shadow_atlas_set_size(get_level("sun_map"), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(get_level("sun_soft"))
	pacer.restart()
	_resize()
	changed.emit()


## Primeiro palpite no celular; depois o FramePacer corrige pela medição.
func guess() -> String:
	if not OS.has_feature("mobile"):
		return "high"
	var gb := float(OS.get_memory_info().get("physical", 0)) / pow(2.0, 30.0)
	return guess_from(gb, OS.get_processor_count(), old_driver())


## Nota pela memória e pelos núcleos. Começa no médio por causa do calor: o alto
## fica para quem escolher.
static func guess_from(gb: float, cores: int, old: bool) -> String:
	if old or cores <= 4 or (gb > 0.0 and gb < 3.5):
		return "low"
	return "medium"


## Sem Vulkan o jogo cai no desenho compatível, sinal de aparelho antigo.
func old_driver() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func _resize() -> void:
	var view := get_viewport()
	var px := Vector2(view.get_window().size)
	view.scaling_3d_scale = scale_for(px)
	view.mesh_lod_threshold = float(get_level("detail")) * px.x / 1280.0


## Fração da tela desenhada em 3D; a interface continua na resolução nativa.
func scale_for(px: Vector2) -> float:
	var shortest := maxf(minf(px.x, px.y), 1.0)
	return clampf(float(get_level("lines")) / shortest * pacer.sharpness, 0.3, 1.0)


## O céu entrega aqui o sol e o ambiente do mapa.
func setup_sun(sun: DirectionalLight3D, env: Environment) -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_mode = get_level("sun_steps")
	sun.directional_shadow_max_distance = get_level("sun_reach")
	sun.shadow_blur = 1.0 if int(get_level("sun_soft")) > 1 else 0.6
	sun.shadow_normal_bias = 2.0
	sun.shadow_caster_mask = Layers.VIEW_COMMON
	if env:
		env.glow_enabled = get_level("shine")


## Distância até onde um objeto de `size` metros ainda faz sombra que se nota.
func shadow_range(size: float) -> float:
	return minf(float(get_level("sun_reach")), 12.0 + size * 14.0)


func particle_scale() -> float:
	return get_level("dust")


func car_limit() -> int:
	return get_level("traffic")


func pedestrian_limit() -> int:
	return get_level("walkers")


func ragdoll_limit() -> int:
	return get_level("fallen")


## Espelhos com imagem ao mesmo tempo (0 = desligados nas preferências).
func mirror_count() -> int:
	return get_level("mirrors") if Settings.get_value("gfx/mirrors") else 0


## Nos níveis leves o espelho mostra a rua sem o mapa de sombra dela, que custaria
## tanto quanto a própria imagem.
func mirror_shadows() -> bool:
	return _i > 1


## O aparelho não está dando conta (quente ou já com menos pontos)?
func strained() -> bool:
	return pacer.sharpness < 0.8 or pacer.heat >= 2
