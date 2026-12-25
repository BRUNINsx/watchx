extends Prop
## Objeto de teste: caixa simples com massa, escala e estado próprios.

var size := Vector3.ONE * 0.5
var extra := 0
var _shape := BoxShape3D.new()
var _mesh := BoxMesh.new()


func setup(id: String) -> void:
	super.setup(id)
	var s: Array = def.get("size", [0.5, 0.5, 0.5])
	size = Vector3(s[0], s[1], s[2])
	var c := CollisionShape3D.new()
	c.shape = _shape
	add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(def.get("color", "#a8763e"))
	_mesh.material = mat
	add_child(m)
	set_scale_factor(1.0)


func set_scale_factor(s: float) -> void:
	scale_factor = s
	_shape.size = size * s
	_mesh.size = size * s
	mass = float(def.get("mass", 10.0)) * s * s * s


func serialize() -> Dictionary:
	return {"extra": extra}


func apply_state(state: Dictionary) -> void:
	extra = int(state.get("extra", 0))
