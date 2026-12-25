class_name Door
extends Node3D
## Porta com dobradiça física. O `Interactable` destrava e empurra; pancada
## forte arromba; mais forte ainda arranca da dobradiça.
## Origem na dobradiça, no chão; a folha vai para +X e abre para -Z.

const LEAF := 0.95
const BURST := 200.0         ## J para arrombar
const RIP := 900.0           ## J para arrancar
const PUSH_TIME := 0.9

@export var open_angle := deg_to_rad(100.0)

var leaf: Prop
var is_open := false
var _hinge: HingeJoint3D
var _handle: Interactable
var _push := 0.0
var _target := 0.0


func _ready() -> void:
	leaf = PropFactory.create("porta")
	leaf.keep_on_break = true
	leaf.position = Vector3(0, 0.02, 0)
	add_child(leaf)
	leaf.angular_damp = 1.6
	leaf.remember()
	leaf.damaged.connect(_on_damaged)
	leaf.broken.connect(func(_p: Prop) -> void: _drop_hinge())
	_handle = Interactable.attach(leaf, "Abrir", 0.7, Vector3(LEAF * 0.7, 1.0, 0))
	_handle.used.connect(toggle)
	_make_hinge()


func _make_hinge() -> void:
	_hinge = HingeJoint3D.new()
	add_child(_hinge)
	# O eixo da dobradiça é o Z do nó: deita para virar o Y do mundo.
	_hinge.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 1.0, 0))
	_hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	_hinge.node_a = _hinge.get_path_to(leaf)
	# Presa na dobradiça, a folha não raspa no batente.
	leaf.collision_mask = Layers.MASK_PROP & ~Layers.WORLD
	_latch(true)


func _latch(closed: bool) -> void:
	if not is_instance_valid(_hinge):
		return
	_hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, 0.0 if closed else -open_angle)
	_hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 0.0 if closed else open_angle)


## Ângulo atual da folha (0 = fechada, positivo = para -Z).
func angle() -> float:
	var x := leaf.global_basis.x * global_basis.orthonormalized()
	return atan2(-x.z, x.x)


func toggle(actor: Actor = null) -> void:
	if not is_instance_valid(_hinge):
		return
	is_open = not is_open
	_handle.prompt = "Fechar" if is_open else "Abrir"
	_latch(false)
	var side := 1.0
	if actor:   # abre para longe de quem empurra
		side = 1.0 if to_local(actor.global_position).z > 0.0 else -1.0
	_target = open_angle * 0.92 * side if is_open else 0.0
	_push = PUSH_TIME
	leaf.sleeping = false
	Sfx.play_3d(&"door", leaf.global_position)


func _physics_process(delta: float) -> void:
	if _push <= 0.0:
		return
	_push -= delta
	var error := _target - angle()
	leaf.angular_velocity = global_basis.y.normalized() * clampf(error * 6.0, -4.0, 4.0)
	if _push <= 0.0 and not is_open and absf(angle()) < 0.06:
		_latch(true)


func _on_damaged(energy: float, _pos: Vector3, _dir: Vector3) -> void:
	if energy > RIP:
		_drop_hinge()
	elif energy > BURST and not is_open:
		is_open = true
		_handle.prompt = "Fechar"
		_latch(false)


func _drop_hinge() -> void:
	_push = 0.0
	if is_instance_valid(_hinge):
		_hinge.queue_free()
		_hinge = null
		if not leaf.is_broken:
			leaf.collision_mask = Layers.MASK_PROP
	_handle.enabled = false


func restore() -> void:
	is_open = false
	_push = 0.0
	if is_instance_valid(_hinge):
		_hinge.free()
	leaf.restore()
	_handle.enabled = true
	_handle.prompt = "Abrir"
	_make_hinge()
