class_name Interactable
extends Area3D
## Ponto de interação. O Actor mostra o texto do mais próximo e chama
## `interact(actor)` quando o jogador aperta o botão.

signal used(actor: Actor)

@export var prompt := "Usar"
## Desempate quando dois estão ao alcance: vence o maior `priority` (herdado de Area3D).
@export var enabled := true


func _init() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	monitoring = false


## Atalho para criar por código.
static func attach(parent: Node3D, text: String, radius: float, offset := Vector3.ZERO) -> Interactable:
	var area := Interactable.new()
	area.prompt = text
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	area.add_child(shape)
	parent.add_child(area)
	area.position = offset
	return area


func can_interact(_actor: Actor) -> bool:
	return enabled


func interact(actor: Actor) -> void:
	used.emit(actor)
