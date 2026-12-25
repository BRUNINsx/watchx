class_name LadderArea
extends Area3D
## Escada de mão. O Actor encontra a área, encaixa em `bottom()` e sobe até
## `top()` olhando contra `normal()`. Origem na base, degraus virados para +Z.

@export var height := 3.0
@export var width := 0.6


func _init() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	monitoring = false
	add_to_group("ladders")


static func add_to(parent: Node3D, at: Vector3, h: float, w: float, yaw := 0.0) -> LadderArea:
	var ladder := LadderArea.new()
	ladder.name = "Ladder"
	ladder.height = h
	ladder.width = w
	parent.add_child(ladder)
	ladder.position = at
	ladder.rotation.y = yaw
	return ladder


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height + 0.6, 0.7)
	shape.shape = box
	shape.position = Vector3(0, height * 0.5 + 0.1, 0.3)
	add_child(shape)


## Pé da escada, rente à parede: o Actor procura a laje 10 cm atrás deste plano.
func bottom() -> Vector3:
	return global_position


func top() -> Vector3:
	return global_transform * Vector3(0, height, 0)


## Para fora dos degraus: de onde o personagem sobe.
func normal() -> Vector3:
	return global_basis.z.normalized()


## Escada deitada não serve para subir.
func is_climbable() -> bool:
	return global_basis.y.normalized().y > 0.7
