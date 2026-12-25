class_name MapProps
extends Node3D
## Objetos dinâmicos do mapa: cria a partir da lista gravada pela ferramenta,
## devolve todos ao começo e mantém o custo de física dentro do orçamento.

const CHECK_EVERY := 0.5
## Mecanismo longe da câmera para (o ciclo é só relógio, ninguém vê).
const MECHANISM_RANGE := 110.0

## [{id, pos, yaw, groups?, scale?, mech?}]
@export var entries: Array = []

var props: Array[Prop] = []
var _clock := 0.0


func _ready() -> void:
	for e: Dictionary in entries:
		var p := PropFactory.create(e.id)
		if p == null:
			continue
		p.keep_on_break = true
		p.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(e.yaw)), Vector3(e.pos[0], e.pos[1], e.pos[2]))
		add_child(p)
		if e.has("scale"):
			p.set_scale_factor(e.scale)
		for g: String in e.get("groups", []):
			p.add_to_group(g)
		if p.mechanism and e.has("mech"):
			_tune(p.mechanism, e.mech)
		# Vidro de fachada fica no lugar até alguém bater nele.
		p.freeze = e.id == "vitrine"
		p.sleeping = not p.freeze and p.mechanism == null
		p.remember()
		props.append(p)


func _tune(m: PropMechanism, state: Dictionary) -> void:
	for key: String in state:
		m.set(key, state[key])


func restore() -> void:
	for p in props:
		if is_instance_valid(p):
			p.restore()
			p.sleeping = not p.freeze and p.mechanism == null


func _physics_process(delta: float) -> void:
	_clock += delta
	if _clock < CHECK_EVERY:
		return
	_clock = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	for p in props:
		if is_instance_valid(p) and p.mechanism and not p.is_broken:
			p.mechanism.set_physics_process(p.global_position.distance_squared_to(eye) < MECHANISM_RANGE * MECHANISM_RANGE)
	_budget(eye)


## Passou do limite de corpos acordados: os mais distantes dormem primeiro.
func _budget(eye: Vector3) -> void:
	var extra := Prop.awake.size() - Quality.body_limit()
	if extra <= 0:
		return
	var list: Array = Prop.awake.values()
	list.sort_custom(func(a: Prop, b: Prop) -> bool:
		return a.global_position.distance_squared_to(eye) > b.global_position.distance_squared_to(eye))
	for i in extra:
		(list[i] as Prop).sleeping = true
