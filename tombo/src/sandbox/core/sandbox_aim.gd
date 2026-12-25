class_name SandboxAim
extends RefCounted
## O que está no centro da tela. Um raio por passo de física, compartilhado por
## todas as ferramentas.

const REACH := 120.0

var origin := Vector3.ZERO      ## de onde a mira parte (na altura do personagem)
var direction := Vector3.FORWARD
var hit := false
var position := Vector3.ZERO
var normal := Vector3.UP
var collider: Node3D            ## corpo atingido
var entity: Node3D              ## a coisa manipulável dona do corpo (null = mapa)
var camera_basis := Basis.IDENTITY

var _game: Gameplay


func setup(game: Gameplay) -> void:
	_game = game


## `skip`: corpos que o raio atravessa (o que está sendo movido).
func update(skip: Array[RID] = []) -> void:
	var cam := _game.camera.camera
	var xf := cam.global_transform
	camera_basis = xf.basis.orthonormalized()
	direction = -camera_basis.z
	origin = xf.origin
	var exclude := skip.duplicate()
	var body: Node3D = _game.control_target
	if is_instance_valid(body):
		exclude.append_array(SandboxItem.body_rids(body))
		# Terceira pessoa: o que está entre a câmera e o personagem não conta.
		var focus: Vector3 = body.call("focus_point") if body.has_method("focus_point") else body.global_position
		origin += direction * maxf((focus - origin).dot(direction), 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * REACH, SandboxItem.AIM_MASK, exclude)
	var result := _game.get_world_3d().direct_space_state.intersect_ray(query)
	hit = not result.is_empty()
	position = result.position if hit else origin + direction * 12.0
	normal = result.normal if hit else Vector3.UP
	collider = result.collider as Node3D if hit else null
	entity = SandboxItem.entity_of(collider) if collider else null


## Direção horizontal da câmera, para o que nasce de frente para o jogador.
func flat_forward() -> Vector3:
	var f := Vector3(direction.x, 0.0, direction.z)
	return f.normalized() if f.length_squared() > 0.001 else Vector3.FORWARD
