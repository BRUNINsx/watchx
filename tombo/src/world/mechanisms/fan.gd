extends PropMechanism
## Ventilador industrial: sopra em -Z. Coisa leve voa, coisa pesada só sente.

const REACH := 9.0
const FORCE := 420.0        ## N perto da boca
const MAX_ACCEL := 32.0
const SPIN := 22.0

var _blades: MeshInstance3D
var _area: Area3D
var _spin := 0.0


func _ready() -> void:
	_blades = PropFactory.mesh_node("ventilador__helice")
	_blades.position = Vector3(0, 1.05, 0)
	add_child(_blades)
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.9, REACH)
	_area = make_area(box, Vector3(0, 1.05, -REACH * 0.5))


func step(delta: float) -> void:
	if not active:
		return
	var dir := -global_basis.z.normalized()
	var reach := REACH * scale.x
	for body: Node3D in _area.get_overlapping_bodies():
		if body == prop:
			continue
		var dist := maxf((body.global_position - global_position).dot(dir), 0.0)
		var m := 80.0
		if body is RigidBody3D:
			m = (body as RigidBody3D).mass
		elif body is PhysicalBone3D:
			m = (body as PhysicalBone3D).mass * 3.0
		var push := minf(FORCE * strength * scale.x / m, MAX_ACCEL) * clampf(1.0 - dist / reach, 0.0, 1.0)
		# Não passa da velocidade do vento.
		if velocity_of(body).dot(dir) < 18.0 * strength:
			add_velocity(body, dir * push * delta)


func _process(delta: float) -> void:
	_spin = move_toward(_spin, SPIN * strength if active else 0.0, delta * 18.0)
	if _spin > 0.1:
		_blades.rotate_z(_spin * delta)
