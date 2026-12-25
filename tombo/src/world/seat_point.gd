class_name SeatPoint
extends Interactable
## Lugar de sentar. Frente = -Z, origem na altura do assento.


static func add_to(parent: Node3D, at: Vector3) -> SeatPoint:
	var seat := SeatPoint.new()
	seat.name = "Seat"
	seat.prompt = "Sentar"
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	shape.shape = sphere
	seat.add_child(shape)
	parent.add_child(seat)
	seat.position = at
	return seat


## Só dá para sentar com o móvel de pé.
func can_interact(_actor: Actor) -> bool:
	return enabled and global_basis.y.y > 0.8


func interact(actor: Actor) -> void:
	actor.sit_at(global_transform.orthonormalized(), self)
	super(actor)
