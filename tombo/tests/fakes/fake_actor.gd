extends Actor
## Ator de mentira para testar regras: quem manda em posição, velocidade e modo
## é o teste. Não anda, não cai, não tem corpo.


func _ready() -> void:
	pass


func _process(_delta: float) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass


func focus_point() -> Vector3:
	return global_position + Vector3.UP * 1.2


func focus_velocity() -> Vector3:
	return velocity


func teleport(xf: Transform3D) -> void:
	global_transform = xf
	velocity = Vector3.ZERO
