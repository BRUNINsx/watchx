extends Node3D
## Sala de testes do personagem: piso e blocos por código. Sem class_name: é
## carregada em tempo de execução, quando os autoloads já existem.


func _ready() -> void:
	block(Vector3(0, -0.5, 0), Vector3(120, 1, 120))


func block(center: Vector3, size: Vector3, surface := "concrete") -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	b.collision_mask = 0
	b.set_meta("surface", surface)
	_shape(b, size)
	b.position = center      # antes de entrar na árvore: não passa um quadro na origem
	add_child(b)
	return b


func crate(center: Vector3, size: Vector3, mass: float, friction := 0.5) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = Layers.PROPS
	b.collision_mask = Layers.SOLID | Layers.CHARACTER | Layers.RAGDOLL
	b.mass = mass
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = friction
	_shape(b, size)
	b.position = center      # antes de entrar na árvore: não passa um quadro na origem
	add_child(b)
	return b


func _shape(b: Node3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d8813c") if size.x < 50.0 else Color("b9bec6")
	mi.material_override = mat
	b.add_child(mi)


## Cria um ator virado para `yaw` (0 = olhando para -Z).
func actor(at: Vector3, yaw := 0.0) -> Actor:
	var a := Actor.create()
	a.position = at
	add_child(a)
	a.teleport(Transform3D(Basis(Vector3.UP, yaw), at))
	return a
