class_name HitSensor
extends RefCounted
## O carro não enxerga a cápsula do personagem (senão ela o pararia no ato).
## Aqui o Actor vê o corpo rápido chegando e vira ragdoll um passo antes do
## contato, já com a velocidade que o golpe daria.

const KNOCK_DOWN := 3.0        # variação de velocidade que derruba (m/s)
const NUDGE := 1.2
const BODY_MASS := 75.0

var a: Actor
var ignore: Array[RID] = []

var _near := PhysicsShapeQueryParameters3D.new()
var _probe := PhysicsShapeQueryParameters3D.new()
var _probe_shape := CapsuleShape3D.new()


func _init(actor: Actor) -> void:
	a = actor
	var sphere := SphereShape3D.new()
	sphere.radius = 2.2
	_near.shape = sphere
	_near.collision_mask = Layers.VEHICLES | Layers.PROPS
	_probe_shape.radius = Actor.RADIUS + 0.06
	_probe.shape = _probe_shape
	_probe.collision_mask = Layers.VEHICLES | Layers.PROPS


## Devolve true se o golpe derrubou.
func check(delta: float) -> bool:
	var space := a.get_world_3d().direct_space_state
	var center := a.global_position + Vector3.UP * a.capsule_height() * 0.5
	_near.transform.origin = center
	_near.exclude = ignore
	for r: Dictionary in space.intersect_shape(_near, 8):
		var rb := r.collider as RigidBody3D
		if rb == null or rb.freeze or rb.sleeping:
			continue
		var rel := rb.linear_velocity + rb.angular_velocity.cross(center - rb.global_position) - a.velocity
		if rel.length() < 2.0:
			continue
		_probe_shape.height = maxf(a.capsule_height() - 0.2, _probe_shape.radius * 2.0)
		_probe.transform.origin = center + Vector3.UP * 0.1 - rel * delta * 1.6
		var others: Array[RID] = ignore.duplicate()
		_probe.exclude = others
		var hit := space.get_rest_info(_probe)
		if hit.is_empty() or hit.rid != rb.get_rid():
			continue
		if _struck(rb, rel, hit.point, hit.normal):
			return true
	return false


func _struck(rb: RigidBody3D, rel: Vector3, at: Vector3, normal: Vector3) -> bool:
	var closing := rel.dot(normal)
	if closing < 1.0:
		return false
	var share := rb.mass / (rb.mass + BODY_MASS)
	var dv := normal * closing * share * 1.15 + (rel - normal * closing) * 0.35 * share
	if rb is Vehicle:
		dv += Vector3.UP * closing * 0.22       # o capô levanta
	if dv.length() < NUDGE:
		return false
	var info := Impact.make(Impact.Kind.BODY, at, closing, closing * BODY_MASS * share, a, rb)
	info.material = &"flesh"
	info.tag = a.body_mod.nearest_region(at)
	Events.impact.emit(info)
	a.damage.hit(info.tag, closing * share, 0.2)
	if rb is Prop:
		(rb as Prop).take_hit(0.5 * BODY_MASS * share * closing * closing * 0.3, at, -normal)
	if dv.length() > KNOCK_DOWN:
		a.go_ragdoll(dv, at)
		return true
	a.shove(dv, at)
	return a.mode == Actor.Mode.RAGDOLL
