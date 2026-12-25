extends Node
## Partículas e marcas com pool. (Versão mínima da fundação.)

func burst(_kind: StringName, _pos: Vector3, _normal := Vector3.UP, _intensity := 1.0) -> void:
	pass


## Marca de pneu contínua. `wheel_id` identifica a roda; `strength` 0 encerra a marca.
func skid(_wheel_id: int, _pos: Vector3, _normal: Vector3, _width: float, _strength: float) -> void:
	pass


## Emissor contínuo preso a um nó ("smoke", "steam", "exhaust", "fire").
## Quem chama guarda e ajusta `emitting`/`amount_ratio`, ou libera.
func attach(_kind: StringName, _parent: Node3D, _offset := Vector3.ZERO) -> GPUParticles3D:
	return null
