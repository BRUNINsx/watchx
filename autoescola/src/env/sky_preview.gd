extends Node3D
## Banco de provas do céu: rua simples, dois prédios e um poste, sem o resto do
## jogo. Args depois de `--`: --climate=chuva --glass=0|1|2 (limpador; sem isto, câmera de rua).

class Stage:
	extends Session


var stage := Stage.new()


func _ready() -> void:
	var opt := {}
	for a: String in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else ""
	_slab(Vector3(400, 0.1, 400), Vector3(0, -0.05, 0), Color("5b6b45"), 0.95)
	_slab(Vector3(9, 0.1, 400), Vector3(0, 0.0, 0), Color("47484b"), 0.85)
	for i in 14:
		_slab(Vector3(0.15, 0.01, 3), Vector3(0, 0.056, 20 - i * 9), Color("e8e6dc"), 0.7)
		_slab(Vector3(8, 6 + (i * 7) % 11, 9), Vector3(-13 if i % 2 else 13, 3, 14 - i * 9), Color.from_hsv(0.08 + 0.03 * (i % 4), 0.25, 0.75), 0.9)
	for i in 5:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(5.2, 6, 4 - i * 22)
		lamp.light_color = Color("ffd9a0")
		lamp.light_energy = 3.0
		lamp.omni_range = 15
		lamp.visible = opt.get("climate", "dia").begins_with("noite")
		add_child(lamp)
	Climate.apply(opt.get("climate", "dia"))
	add_child(stage)
	var cam := Camera3D.new()
	cam.position = Vector3(1.8, 1.5, 12)
	cam.rotation.x = 0.06
	cam.fov = 70
	add_child(cam)
	cam.make_current()
	if opt.has("glass"):
		stage.vehicle = SimVehicle.new()
		stage.vehicle.spec = Catalog.get_def("vehicles", opt.get("vehicle", "hatch_manual"))
		stage.vehicle.kind = StringName(stage.vehicle.spec.kind)
		stage.vehicle.freeze = true
		stage.vehicle.headlight = 1
		stage.vehicle.wiper = int(opt.glass)
		stage.vehicle.helmet = true
		stage.vehicle.visor_closed = true
		stage.vehicle.position = Vector3(1.8, 0.05, 11)
		stage.add_child(stage.vehicle)
		stage.camera = CameraRig.new()
		cam.position = Vector3(1.44, 1.25, 11.1)
		cam.fov = 74
		cam.rotation.x = -0.03
	var sky := SkyEnv.new()
	stage.add_child(sky)
	sky.setup(stage)


func _exit_tree() -> void:
	if stage.camera:
		stage.camera.free()


func _slab(size: Vector3, at: Vector3, color: Color, rough: float) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	box.material = m
	mi.mesh = box
	mi.position = at
	add_child(mi)
