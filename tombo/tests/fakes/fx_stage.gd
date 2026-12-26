extends Node3D
## Palco para olhar os efeitos: tools/shot.sh --scene=res://tests/fakes/fx_stage.tscn
## --cam=0,3.2,11 --look=0,1,0 --at=0.65,1.1

const ROWS := [[&"dust", &"smoke", &"sparks", &"glass", &"wood", &"fire"], [&"concrete", &"dirt", &"metal", &"confetti", &"stars"]]

var _t := 0.0
var _fired := false


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.72, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	add_child(env)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.44, 0.45, 0.47)
	plane.material = mat
	mesh.mesh = plane
	body.add_child(mesh)
	add_child(body)
	if _fired:
		return
	var x := -4.5
	for kind: StringName in [&"smoke", &"steam", &"exhaust", &"fire"]:
		var holder := Node3D.new()
		holder.position = Vector3(x, 0.3, -6.0)
		add_child(holder)
		Fx.attach(kind, holder)
		x += 3.0


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.4 and not _fired:
		_fired = true
		for r in ROWS.size():
			for i in (ROWS[r] as Array).size():
				Fx.burst(ROWS[r][i], Vector3(-6.0 + i * 2.4 + r * 1.2, 0.4, 0.5 - r * 0.2 + r * 3.0), Vector3.UP, 0.8)
	# Duas rodas em curva, com fumaça.
	var a := minf(_t, 1.6) * 1.8
	for w in 2:
		var radius := 5.0 + w * 1.4
		Fx.skid(9 + w, Vector3(cos(a) * radius - 2.0, 0, 9.0 - sin(a) * radius), Vector3.UP, 0.22, clampf(_t, 0.0, 1.0) if _t < 1.6 else 0.0)
