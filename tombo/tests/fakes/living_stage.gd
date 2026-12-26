extends "res://tests/fakes/fx_stage.gd"
## Palco dos detalhes de chão: uma faixa por superfície, pegada, chute, sulco e
## respingo. tools/shot.sh --scene=res://tests/fakes/living_stage.tscn

const STRIPS := {"asphalt": Color(0.30, 0.30, 0.32), "dirt": Color(0.52, 0.37, 0.24), "sand": Color(0.87, 0.75, 0.53), "snow": Color(0.93, 0.95, 0.98), "grass": Color(0.36, 0.52, 0.22), "water": Color(0.25, 0.45, 0.55)}

var _step := 0


func _init() -> void:
	_fired = true


func _ready() -> void:
	super()
	var x := -7.5
	for s: String in STRIPS:
		var m := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(3, 30)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = STRIPS[s]
		mat.roughness = 0.9
		plane.material = mat
		m.mesh = plane
		m.position = Vector3(x, 0.004, 0)
		add_child(m)
		x += 3.0
	Fx.get_node("Air").call("enter", OS.get_environment("AR") if OS.has_environment("AR") else "vila_tombo")
	Fx.get_node("Air").set_process(false)
	if OS.has_environment("QUEDA"):
		var lines: MultiMeshInstance3D = Fx.get_node("Air").get_child(1)
		lines.visible = true
		(lines.material_override as ShaderMaterial).set_shader_parameter(&"stretch", Vector3(0, -1.0, -0.8))


func _process(delta: float) -> void:
	_t += delta
	var living: Node = Fx.get_node("Living")
	var skids: Node = Fx.get_node("Skids")
	var z := 7.0 - _t * 7.0
	var i := 0
	for s: String in STRIPS:
		var g: Dictionary = SurfaceFx.of(s)
		var x := -7.5 + i * 3.0
		i += 1
		if float(g["print"]) > 0.0 and g.tone > 0:
			for w in 2:
				skids.call("mark", 40 + i * 2 + w, Vector3(x + 0.55 + w * 0.6, 0, z), Vector3.UP, 0.22, float(g["print"]), g, 0.7 * float(g.dust) if w == 0 else 0.0)
	if _t > _step * 0.22:
		_step += 1
		i = 0
		for s: String in STRIPS:
			var g: Dictionary = SurfaceFx.of(s)
			var at := Vector3(-8.2 + i * 3.0 + (0.1 if _step % 2 else -0.1), 0.0, z)
			i += 1
			if g.has("splash"):
				Fx.burst(&"splash", at, Vector3.UP, 0.9)
				continue
			if float(g["print"]) > 0.0:
				skids.call("footprint", at, Vector3.FORWARD, Vector3.UP, 1 + _step % 2, int(g.tone), float(g["print"]))
			living.call("_kick", g, at + Vector3.UP * 0.06, Vector3(0, 1, 1).normalized(), 0.8)
