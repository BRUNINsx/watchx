class_name ZoneTrigger
extends Area3D
## Zona de objetivo (chegada, ponto de passagem). As fases procuram por `zone_id`
## no grupo "zones".

signal entered(zone_id: StringName, body: Node3D)

@export var zone_id: StringName


func _init() -> void:
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.CHARACTER | Layers.VEHICLES | Layers.RAGDOLL
	add_to_group("zones")
	body_entered.connect(func(b: Node3D) -> void: entered.emit(zone_id, b))
