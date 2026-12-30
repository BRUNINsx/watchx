class_name NpcSenses
extends RefCounted
## O que o boneco percebe em volta. Só consulta; quem decide é o NpcBrain.

const CAR_TIME := 1.25          # vê a batida chegando com esta antecedência (s)
const CAR_WIDTH := 1.7          # passa a menos disto: vai pegar

var a: Actor


func _init(actor: Actor) -> void:
	a = actor


func player() -> Actor:
	if not Game.is_playing() or not is_instance_valid(Game.gameplay.player) or Game.gameplay.player == a:
		return null
	return Game.gameplay.player


func distance_to(other: Node3D) -> float:
	return a.global_position.distance_to(spot_of(other))


## Onde a pessoa está de verdade (quem dirige está onde o carro está).
static func spot_of(other: Node3D) -> Vector3:
	if other is Actor and (other as Actor).vehicle:
		return (other as Actor).vehicle.global_position
	return other.global_position


## Carro que vai passar por cima: {car, way} com o lado para onde pular. {} se nenhum.
func car_coming() -> Dictionary:
	for n: Node in a.get_tree().get_nodes_in_group(&"vehicles"):
		var car := n as Vehicle
		if car == null or a.vehicle == car:
			continue
		var v := Vector3(car.linear_velocity.x, 0.0, car.linear_velocity.z)
		var speed := v.length()
		if speed < 3.5:
			continue
		var to := a.global_position - car.global_position
		if absf(to.y) > 2.5:
			continue
		to.y = 0.0
		var ahead := to.dot(v / speed)
		if ahead < 0.0 or ahead - 2.0 > speed * CAR_TIME:
			continue
		var off := to - v / speed * ahead
		if off.length() > CAR_WIDTH:
			continue
		var way := off.normalized() if off.length() > 0.15 else (v / speed).cross(Vector3.UP) * (1.0 if a.get_instance_id() % 2 == 0 else -1.0)
		return {"car": car, "way": way}
	return {}


## Alguém caído e parado por perto.
func someone_down(reach: float) -> Actor:
	return _nearest(reach, func(o: Actor) -> bool: return o.mode == Actor.Mode.RAGDOLL and not o.dead and o.carried_by == null and o.ragdoll.is_touching() and o.ragdoll.average_velocity().length() < 1.0)


## Perigo que ainda está perto de quem caiu: fogo, carro andando ou briga. INF = nenhum.
func danger_near(at: Vector3, patient: Actor) -> Vector3:
	for n: Node in a.get_tree().get_nodes_in_group(&"vehicles"):
		var car := n as Vehicle
		if car and car.global_position.distance_to(at) < 7.0 and (car.explosion.is_burning() or car.linear_velocity.length() > 3.0):
			return car.global_position
	var foe := _nearest(7.0, func(o: Actor) -> bool:
		var b := NpcBrain.of(o)
		return o != patient and b != null and b.doing == NpcBrain.Do.FIGHT)
	return foe.global_position if foe else Vector3.INF


## Com quem arrumar briga: o boneco em pé mais perto.
func rival(reach: float) -> Actor:
	return _nearest(reach, func(o: Actor) -> bool: return not o.is_player and o.mode in [Actor.Mode.CONTROLLED, Actor.Mode.EMOTE])


## Outro boneco à toa, bom para conversar.
func idle_neighbour(reach: float) -> Actor:
	return _nearest(reach, func(o: Actor) -> bool:
		var b := NpcBrain.of(o)
		return b != null and b.is_free_to_talk())


func _nearest(reach: float, fits: Callable) -> Actor:
	var best: Actor = null
	for n: Node in a.get_tree().get_nodes_in_group("actors"):
		var other := n as Actor
		if other == null or other == a or not other.is_visible_in_tree():
			continue
		var d := distance_to(other)
		if d < reach and fits.call(other):
			reach = d
			best = other
	return best


## Quem estava por trás de uma batida: o motorista, ou a própria pessoa.
static func culprit(hit_by: Node3D) -> Actor:
	if hit_by is Vehicle:
		return (hit_by as Vehicle).driver
	return hit_by as Actor
