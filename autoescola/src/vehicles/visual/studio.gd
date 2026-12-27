extends Node3D
## Estúdio para conferir os veículos: tools/shot.sh --scene=res://src/vehicles/visual/studio.tscn
## --model=hatch --detail=0 --views=front,rear,first --at=0.4,0.9,1.4 (uma vista a cada 0,5 s)
## Outros: --night --look=#rrggbb;rodas;acessório+acessório --school=1 --door=1 --steer=0.4 --lights=2 --sheet=hatch,sedan (lado a lado)

const STEP := 0.5
const VIEWS := {
	"front": [Vector3(-0.95, 0.42, -1.15), Vector3(0, 0.33, -0.05)], "rear": [Vector3(0.95, 0.5, 1.2), Vector3(0, 0.33, 0.05)],
	"side": [Vector3(-1.7, 0.28, 0), Vector3(0, 0.28, 0)], "right": [Vector3(1.7, 0.28, 0), Vector3(0, 0.28, 0)],
	"nose": [Vector3(0, 0.3, -1.45), Vector3(0, 0.27, 0)], "tail": [Vector3(0, 0.3, 1.45), Vector3(0, 0.27, 0)],
	"high": [Vector3(-0.8, 1.2, -0.9), Vector3(0, 0.1, 0)], "wheel": [Vector3(-0.75, 0.22, -0.62), Vector3(-0.1, 0.09, -0.3)],
	"far": [Vector3(-4, 1.2, -5), Vector3(0, 0.2, 0)], "under": [Vector3(-0.8, 0.06, -0.8), Vector3(0, 0.1, 0)],
}
const EYES := {"first": Vector2(0, -0.03), "left": Vector2(0.9, -0.1), "rightside": Vector2(-0.9, -0.1), "dash": Vector2(-0.15, -0.45), "back": Vector2(2.2, -0.1), "down": Vector2(-0.4, -0.75)}

var opt := {}
var cars: Array[VehicleVisual] = []
var cam := Camera3D.new()
var views: PackedStringArray
var time := 0.0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else "1"
	_light(opt.has("night"))
	_ground()
	var x := 0.0
	var detail := int(opt.get("detail", "0"))
	for m: String in String(opt.get("sheet", opt.get("model", "hatch"))).split(","):
		var v := VehicleVisual.create_model(m, detail)
		add_child(v)
		var w := float(v.meta.size[0])
		v.position.x = x + (w * 0.5 if x > 0.0 else 0.0)
		x += w + 1.0
		cars.append(v)
		_dress(v)
	add_child(cam)
	cam.near = 0.05
	cam.make_current()
	views = String(opt.get("views", "front")).split(",")


func _dress(v: VehicleVisual) -> void:
	if v.trailer:
		add_child(v.trailer)
		var k: Array = v.meta.hitch
		v.trailer.position = v.position + Vector3(0, 0, k[2])
	if opt.has("look"):
		var l := String(opt.look).split(";")
		var d := {"color": l[0]}
		if l.size() > 1 and l[1] != "":
			d["wheels"] = l[1]
		if l.size() > 2:
			d["accessories"] = Array(l[2].split("+"))
		v.set_look(d)
	v.set_school(opt.has("school"))
	v.set_lights(int(opt.get("lights", "0")), opt.has("brake"), opt.has("reverse"), int(opt.get("blink", "0")), false)
	v.set_door(&"l", float(opt.get("door", "0")))
	v.set_door(&"r", float(opt.get("door", "0")))
	v.set_needles(float(opt.get("kmh", "47")), float(opt.get("rpm", "2300")))
	v.set_wiper(int(opt.get("wiper", "0")))
	var st := float(opt.get("steer", "0"))
	v.set_wheels(st, PackedFloat32Array([0.3, 0.3, 0.3, 0.3, 0.3, 0.3]), PackedFloat32Array([0, 0, 0, 0, 0, 0]))
	if v.part(&"fork") == null:
		v.set_steering_wheel(st * 14.0)
	v.set_lean(float(opt.get("lean", "0")))


func _process(delta: float) -> void:
	time += delta
	var id := views[mini(int(time / STEP), views.size() - 1)]
	var v := cars[0]
	if EYES.has(id):
		var eye := v.part(&"eye")
		if eye:
			var a: Vector2 = EYES[id]
			var lean := Vector3(-sin(a.x) * 0.09, 0, 0)
			cam.global_transform = eye.global_transform * Transform3D(Basis(Vector3.UP, a.x) * Basis(Vector3.RIGHT, a.y), lean)
			cam.fov = 74.0
		return
	var s: Array = v.meta.size
	var l := maxf(float(s[2]), float(s[1]) * 1.4)
	var pair: Array = VIEWS[id]
	var mid := Vector3((cars[-1].position.x) * 0.5, 0, (float(v.meta.front) + float(s[2]) * 0.5) if v.meta.has("front") else 0.0)
	cam.fov = 38.0
	cam.position = mid + (pair[0] as Vector3) * l
	cam.look_at(mid + (pair[1] as Vector3) * l)


func _light(night: bool) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.02, 0.03, 0.06) if night else Color(0.25, 0.46, 0.78)
	mat.sky_horizon_color = Color(0.05, 0.06, 0.1) if night else Color(0.72, 0.8, 0.88)
	mat.ground_bottom_color = Color(0.02, 0.02, 0.02) if night else Color(0.2, 0.2, 0.19)
	mat.ground_horizon_color = mat.sky_horizon_color
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-142), 0)
	sun.light_energy = 0.05 if night else 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)


func _ground() -> void:
	var g := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	g.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.16, 0.17)
	m.roughness = 0.95
	g.material_override = m
	add_child(g)
	# Faixas e postes: dão escala para a vista do motorista.
	for i in 30:
		_block(Vector3(0.12, 0.004, 2.0), Vector3(-1.85, 0.002, 20.0 - i * 4.0), Color(0.9, 0.75, 0.2))
	_block(Vector3(0.3, 0.15, 140), Vector3(2.4, 0.075, -30), Color(0.6, 0.6, 0.58))
	for i in 8:
		_block(Vector3(0.15, 5, 0.15), Vector3(3.2, 2.5, -4.0 - i * 12.0), Color(0.5, 0.5, 0.52))
		_block(Vector3(8, 6 + (i % 3) * 2, 9), Vector3(12, 3, -6.0 - i * 12.0), Color(0.75, 0.6 + 0.04 * i, 0.5))


func _block(size: Vector3, at: Vector3, color: Color) -> void:
	var b := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	b.mesh = box
	b.position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	b.material_override = m
	add_child(b)
