extends Vehicle
## Veículo de mentira para testar regras: congelado, o teste move.


func _init() -> void:
	vehicle_id = "compacto"
	freeze = true


func _ready() -> void:
	pass


func _process(_delta: float) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass


func _integrate_forces(_state: PhysicsDirectBodyState3D) -> void:
	pass


func _exit_tree() -> void:
	pass
