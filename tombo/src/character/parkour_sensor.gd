class_name ParkourSensor
extends RefCounted
## Mede o cenário com raios e formas: parede, borda, espessura, espaço em cima e
## do outro lado. Só mede; quem decide o movimento é o Parkour.

const PROBE_HEIGHTS := [0.45, 0.85, 1.3, 1.8, 2.3]
const AIR_HEIGHTS := [0.06, 0.25, 0.45, 0.85, 1.3, 1.8, 2.3]

var a: Actor
var _ray := PhysicsRayQueryParameters3D.new()
var _fit := PhysicsShapeQueryParameters3D.new()
var _fit_shape := CapsuleShape3D.new()


func _init(actor: Actor) -> void:
	a = actor
	_ray.collision_mask = Layers.SOLID
	_ray.exclude = [a.get_rid()]
	_fit_shape.radius = 0.26
	_fit.shape = _fit_shape
	_fit.collision_mask = Layers.SOLID
	_fit.exclude = [a.get_rid()]


func ray(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	return a.get_world_3d().direct_space_state.intersect_ray(_ray)


func solid_at(p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = Layers.SOLID
	q.exclude = [a.get_rid()]
	return not a.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()


func fits(feet: Vector3, height: float) -> bool:
	_fit_shape.height = maxf(height - 0.08, 0.53)
	_fit.transform.origin = feet + Vector3.UP * (0.06 + height * 0.5)
	return a.get_world_3d().direct_space_state.intersect_shape(_fit, 1).is_empty()


## Parede vertical na direção `dir`: {position, normal, collider} ou {}.
func wall(dir: Vector3, reach: float, heights := PROBE_HEIGHTS) -> Dictionary:
	var best := {}
	var best_d := INF
	for h: float in heights:
		var from := a.global_position + Vector3.UP * h
		var hit := ray(from, from + dir * (Actor.RADIUS + reach))
		if hit.is_empty() or absf(hit.normal.y) > 0.4 or hit.normal.dot(dir) > -0.45:
			continue
		var d: float = from.distance_to(hit.position)
		if d < best_d - 0.02:
			best_d = d
			best = hit
	return best


## Obstáculo com topo alcançável entre `min_h` e `max_h` acima dos pés, ou null.
func scan(dir: Vector3, reach: float, min_h: float, max_h: float, heights := PROBE_HEIGHTS) -> Obstacle:
	var hit := wall(dir, reach, heights)
	if hit.is_empty():
		return null
	return ledge(hit, min_h, max_h)


## Sobe a partir de um ponto de parede e procura a borda.
func ledge(hit: Dictionary, min_h: float, max_h: float) -> Obstacle:
	var feet := a.global_position.y
	var n := Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
	var inside: Vector3 = hit.position - n * 0.1
	var start := Vector3(inside.x, feet + max_h + 0.15, inside.z)
	if solid_at(start):
		return null       # parede alta demais
	var top := ray(start, Vector3(inside.x, feet + min_h - 0.05, inside.z))
	if top.is_empty() or top.normal.y < 0.7:
		return null
	var o := Obstacle.new()
	var top_y: float = top.position.y
	o.height = top_y - feet
	var edge := Vector3(hit.position.x, top_y, hit.position.z)
	# Escadaria: o degrau de baixo está logo ali. Quem cuida dela é o passo.
	var foot := ray(edge + n * 0.15 + Vector3.UP * 0.05, edge + n * 0.15 + Vector3.DOWN * Locomotion.STEP_HEIGHT)
	if o.height > Locomotion.STEP_HEIGHT and not foot.is_empty():
		return null
	o.place(top.collider, edge, n)
	var stand_at := edge - n * 0.42
	o.can_crouch = fits(stand_at, Locomotion.CROUCH_HEIGHT)
	o.can_stand = o.can_crouch and fits(stand_at, Actor.HEIGHT)
	for d: float in [0.25, 0.5, 0.75, 1.05]:
		var p := edge - n * d + Vector3.UP * 0.25
		if ray(p, p + Vector3.DOWN * 0.6).is_empty():
			o.depth = d
			break
	if o.depth < 2.0:
		var land := edge - n * (o.depth + 0.5)
		var below := ray(land + Vector3.UP * 0.3, land + Vector3.DOWN * 6.0)
		o.drop = (top_y - below.position.y) if not below.is_empty() else 99.0
		o.can_pass = fits(edge - n * o.depth * 0.5 + Vector3.UP * 0.02, 0.8) and fits(land, 0.8)
	return o


## Parede ao lado para correr nela: -1 esquerda, +1 direita. {} se não houver.
func side_wall(dir: Vector3) -> Dictionary:
	var right := dir.cross(Vector3.UP).normalized()
	for side: float in [1.0, -1.0]:
		var from := a.global_position + Vector3.UP * 1.0
		var hit := ray(from, from + right * side * (Actor.RADIUS + 0.5))
		if hit.is_empty() or absf(hit.normal.y) > 0.25:
			continue
		var high := from + Vector3.UP * 0.6
		if ray(high, high + right * side * (Actor.RADIUS + 0.55)).is_empty():
			continue
		hit["side"] = side
		return hit
	return {}
