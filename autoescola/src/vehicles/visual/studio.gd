extends Node3D
## Banca de fotos dos veículos, para conferir a arte sem abrir uma aula:
##   tools/shot.sh --scene=res://src/vehicles/visual/studio.tscn --car=hatch --cams=olho,frente --at=0.4,0.9 --out=base
## `--cams` troca de câmera a cada meio segundo, na ordem. Câmeras de fora: ângulo:altura:distância
## (graus, m, comprimentos) ou um nome de LADOS. Câmeras de dentro: um nome de OLHARES.
## Estado: --lod=1 --noite --cor=#c02020 --rodas=liga5 --extras=rack+aerofolio --escola --porta=1
## --esterco=0.3 --farol=2 --freio --re --seta=1 --kmh=60 --giro=2500 --limpador=1 --deita=0.3

const LADOS := {"frente": "35:1.4:1.5", "tras": "215:1.5:1.5", "lado": "90:1.0:1.7", "outro": "270:1.0:1.7", "nariz": "0:0.9:1.5", "rabo": "180:0.9:1.5",
	"alto": "40:4.5:1.3", "perto": "60:0.8:0.85", "longe": "40:3.0:7.0"}
## giro para a esquerda e para baixo, em graus.
const OLHARES := {"olho": Vector2(0, 2), "painel": Vector2(-8, 26), "colo": Vector2(-28, 48), "esq": Vector2(48, 8), "dir": Vector2(-50, 8), "porta": Vector2(70, 32), "atras": Vector2(150, 10), "teto": Vector2(-12, -28), "pes": Vector2(0, 62)}

var visual: VehicleVisual
var camera := Camera3D.new()
var _args: Dictionary = {}
var _cams: PackedStringArray = []
var _clock := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var eq := a.find("=")
		_args[a.substr(2, eq - 2) if eq > 0 else a.substr(2)] = a.substr(eq + 1) if eq > 0 else ""
	_cams = _text("cams", "frente").split(",")
	_scenery(_args.has("noite"))
	visual = VehicleVisual.create_model(_text("car", "hatch"), int(_text("lod", "0")))
	add_child(visual)
	if visual.trailer:
		add_child(visual.trailer)
		visual.trailer.position.z = float(visual.meta.hitch[2])
		visual.trailer.rotation.y = _number("dobra")
	_apply_state()
	add_child(camera)
	camera.near = 0.05
	camera.make_current()


func _text(key: String, fallback: String) -> String:
	return String(_args.get(key, fallback))


func _number(key: String, fallback := 0.0) -> float:
	return float(_text(key, str(fallback)))


func _apply_state() -> void:
	var look := {}
	if _args.has("cor"):
		look.color = _args.cor
	if _args.has("rodas"):
		look.wheels = _args.rodas
	if _args.has("extras"):
		look.accessories = Array(_text("extras", "").split("+"))
	visual.set_look(look)
	visual.set_school(_args.has("escola"))
	visual.set_lights(int(_number("farol")), _args.has("freio"), _args.has("re"), int(_number("seta")), false)
	visual.set_panel(true, _args.has("espias"), _args.has("espias"), not _args.has("espias"), _args.has("espias"))
	for side: String in visual.meta.get("doors", []):
		visual.set_door(side, _number("porta"))
	visual.set_needles(_number("kmh", 60), _number("giro", 2500))
	visual.set_wiper(int(_number("limpador")))
	var turn := _number("esterco")
	var spin := PackedFloat32Array()
	spin.resize(12)
	visual.set_wheels(turn, spin, spin)
	if visual.part(&"fork") == null:
		visual.set_steering_wheel(turn * 14.0)
	visual.set_lean(_number("deita"))


func _process(delta: float) -> void:
	_clock += delta
	var id := _cams[mini(floori(_clock * 2.0), _cams.size() - 1)]
	if OLHARES.has(id):
		_sit(OLHARES[id])
	else:
		_orbit(String(LADOS.get(id, id)))


func _sit(turn: Vector2) -> void:
	var eye := visual.part(&"eye")
	if eye == null:
		return
	camera.fov = 74.0
	camera.global_transform = eye.global_transform
	camera.rotate_object_local(Vector3.UP, deg_to_rad(turn.x))
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(-turn.y))


func _orbit(recipe: String) -> void:
	var n := recipe.split_floats(":")
	var size: Array = visual.meta.size
	var long := maxf(float(size[2]), float(size[1]) * 1.5)
	var middle := Vector3(0, float(size[1]) * 0.45, float(visual.meta.front) + float(size[2]) * 0.5)
	var a := deg_to_rad(n[0])
	camera.fov = 32.0
	camera.position = middle + Vector3(-sin(a), 0, -cos(a)) * long * n[2]
	camera.position.y = n[1] * maxf(float(size[1]) / 1.5, 1.0)
	camera.look_at(middle)


func _scenery(night: bool) -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.015, 0.02, 0.05) if night else Color(0.2, 0.42, 0.75)
	sky.sky_horizon_color = Color(0.04, 0.05, 0.09) if night else Color(0.75, 0.82, 0.9)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = sky.sky_horizon_color * 0.3
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 218, 0)
	sun.light_energy = 0.04 if night else 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	# Rua de verdade em escala: pista de 3,5 m, guia, calçada e fachadas.
	_box(Vector3(200, 0.1, 400), Vector3(0, -0.05, 0), Color(0.17, 0.17, 0.18))
	for i in 24:
		_box(Vector3(0.1, 0.01, 2.0), Vector3(-1.75, 0.0, 12.0 - i * 6.0), Color(0.92, 0.75, 0.15))
	_box(Vector3(3.0, 0.15, 220), Vector3(3.6, 0.075, -90), Color(0.62, 0.61, 0.58))
	for i in 9:
		_box(Vector3(9, 5 + (i * 7) % 5, 13), Vector3(10.5, 3, -4.0 - i * 15.0), Color.from_hsv(fmod(0.05 + i * 0.13, 1.0), 0.25, 0.75))
		_box(Vector3(0.14, 6, 0.14), Vector3(2.5, 3, -9.0 - i * 22.0), Color(0.55, 0.55, 0.57))


func _box(size: Vector3, at: Vector3, tint: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = BoxMesh.new()
	(node.mesh as BoxMesh).size = size
	node.position = at
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.9
	node.material_override = paint
	add_child(node)
