class_name SandboxLink
extends Node3D
## Uma ligação entre dois corpos (ou um corpo e o mapa). Solda, dobradiça e eixo
## usam junta do motor de física; corda e elástico são resolvidos em
## SandboxLinks, porque o Godot não tem junta de distância.

const TYPES := {
	"weld": "Solda", "rope": "Corda", "elastic": "Elástico", "hinge": "Dobradiça", "axle": "Eixo com motor",
}
const RIGID := ["weld", "hinge", "axle"]
const MOTOR_STEPS := [0.0, 4.0, 10.0, 22.0]   # rad/s

var uid := 0
var type := "weld"
var a: PhysicsBody3D
var b: PhysicsBody3D            ## null = preso ao mapa
var a_uid := 0
var b_uid := 0
var a_local := Vector3.ZERO     ## âncora no espaço de `a`
var b_local := Vector3.ZERO     ## no espaço de `b`, ou do mundo se b == null
var axis := Vector3.UP          ## no espaço de `a` (dobradiça e eixo)
var length := 1.0               ## comprimento máximo (corda) ou de repouso (elástico)
var motor := 0.0                ## rad/s, com sinal

var _joint: Joint3D
var _tube: CurveTube
var _bolt: MeshInstance3D

static var _bolt_mesh: Mesh


func is_flexible() -> bool:
	return type == "rope" or type == "elastic"


func anchor_a() -> Vector3:
	return a.global_transform * a_local


func anchor_b() -> Vector3:
	return b.global_transform * b_local if b else b_local


func is_alive() -> bool:
	return is_instance_valid(a) and a.is_inside_tree() and (b_uid == 0 or (is_instance_valid(b) and b.is_inside_tree()))


## Monta junta e desenho. Os corpos já precisam estar na posição certa: a junta
## guarda a posição relativa deste instante.
func build() -> void:
	if is_flexible():
		var rope := type == "rope"
		_tube = CurveTube.create(Color("c9a46b") if rope else UiKit.RED, 0.028 if rope else 0.034, 0.0, 9.0 if rope else 0.0)
		add_child(_tube)
		return
	var at := anchor_a()
	if type == "weld":
		_joint = _locked_joint()
	else:
		_joint = HingeJoint3D.new()
	var world_axis := (a.global_basis * axis).normalized()
	var up := Vector3.UP if absf(world_axis.y) < 0.95 else Vector3.RIGHT
	add_child(_joint)
	_joint.global_transform = Transform3D(Basis.looking_at(world_axis, up), at)
	_joint.exclude_nodes_from_collision = true
	_joint.node_a = a.get_path()
	if b:
		_joint.node_b = b.get_path()
	if type == "axle":
		_apply_motor()
	_bolt = MeshInstance3D.new()
	_bolt.mesh = _shared_bolt()
	_bolt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bolt.top_level = true
	add_child(_bolt)


func set_motor(speed: float) -> void:
	motor = speed
	_apply_motor()


func _apply_motor() -> void:
	if _joint is not HingeJoint3D:
		return
	var h := _joint as HingeJoint3D
	var load_mass := float(a.get("mass")) + (float(b.get("mass")) if b else 0.0)
	h.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, not is_zero_approx(motor))
	h.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, motor)
	# Torque proporcional ao peso: gira uma roda de caminhão sem estourar uma caixinha.
	h.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, load_mass * 14.0 / Engine.physics_ticks_per_second)
	SandboxItem.wake(a)
	if b:
		SandboxItem.wake(b)


static func _locked_joint() -> Joint3D:
	# Os seis eixos já nascem travados em zero.
	return Generic6DOFJoint3D.new()


func _process(_delta: float) -> void:
	if not is_alive():
		return
	var ta := a.get_global_transform_interpolated()
	var from := ta * a_local
	if _bolt:
		var dir := (ta.basis * axis).normalized()
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		_bolt.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI * 0.5), from)
	elif _tube:
		var to := b.get_global_transform_interpolated() * b_local if b else b_local
		var slack := maxf(length - from.distance_to(to), 0.0) if type == "rope" else 0.0
		_tube.set_curve(from, (from + to) * 0.5 + Vector3.DOWN * slack * 0.9, to)


static func _shared_bolt() -> Mesh:
	if _bolt_mesh == null:
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.06
		c.height = 0.05
		c.radial_segments = 6
		c.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = UiKit.YELLOW
		m.metallic = 0.5
		m.roughness = 0.4
		c.material = m
		_bolt_mesh = c
	return _bolt_mesh
