extends Node3D
## Pista de prova dos testes de veículo: chão plano, muro e medições.


func box(size: Vector3, at: Vector3, basis_ := Basis(), surface := &"") -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	b.transform = Transform3D(basis_, at)
	if surface != &"":
		b.set_meta(&"surface", surface)
	add_child(b)
	return b


func floor_(surface := &"asphalt") -> void:
	box(Vector3(3000, 2, 3000), Vector3(0, -1, 0), Basis(), surface)


func car(id: String, at := Vector3.ZERO, setup := {}) -> Variant:
	var v: Variant = load("res://src/vehicles/vehicle.gd").create(id, setup)
	add_child(v)
	v.teleport(Transform3D(Basis(), at))
	return v


## Lança o carro para a frente já com as rodas girando.
func launch(v: Variant, kmh: float) -> void:
	var speed := kmh / 3.6
	v.linear_velocity = -v.global_basis.z * speed
	v.pre_velocity = v.linear_velocity
	for w: Variant in v.dynamics.wheels:
		w.spin = speed / w.radius
