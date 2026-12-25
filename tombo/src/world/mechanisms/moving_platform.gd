extends PropMechanism
## Mesa que vai e volta. "axis" nos dados: "x" desliza no trilho, "y" é elevador.

const SPEED := 1.0          ## fator do ciclo
const PERIOD := 7.0

var _table: AnimatableBody3D
var _rod: MeshInstance3D
var _axis := Vector3.RIGHT
var _span := 4.0
var _base_height := 0.24


func _ready() -> void:
	var vertical := String(prop.def.get("axis", "x")) == "y"
	_axis = Vector3.UP if vertical else Vector3.RIGHT
	_span = float(prop.def.get("span", 4.0))
	_table = make_kinematic([["box", [2.2, 0.16, 2.2], [0, 0.08, 0]]], "plataforma_movel__mesa")
	if vertical:
		_rod = PropFactory.mesh_node("elevador__haste")
		add_child(_rod)
	_pose()


func reset() -> void:
	super()
	_pose()


func step(delta: float) -> void:
	if active:
		time += delta * strength * SPEED
		_pose()


## Vai e volta com parada suave nas pontas.
func travel() -> float:
	return 0.5 - 0.5 * cos(time * TAU / PERIOD)


func _pose() -> void:
	var t := travel()
	if _rod:
		_table.position = Vector3(0, _base_height + _span * t, 0)
		_rod.scale.y = maxf(_table.position.y - 0.1, 0.05)
		_rod.position.y = 0.1
	else:
		_table.position = _axis * _span * (t - 0.5) + Vector3(0, _base_height, 0)
