extends Vehicle
## Veículo de teste: uma caixa pesada.


func _init() -> void:
	mass = 900.0
	collision_layer = Layers.VEHICLES
	collision_mask = Layers.MASK_VEHICLE
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.7, 1.2, 3.8)
	c.shape = s
	c.position.y = 0.6
	add_child(c)
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s.size
	m.mesh = b
	m.position.y = 0.6
	add_child(m)
