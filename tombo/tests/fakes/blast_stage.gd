extends "res://tests/fakes/fx_stage.gd"
## Explosão do carro (centro), do barril (direita) e motor em chamas (esquerda):
## tools/shot.sh --scene=res://tests/fakes/blast_stage.tscn --cam=0,3,20 --look=0,2.5,0 --at=0.45,0.6,0.9,1.5,3


func _ready() -> void:
	_fired = true
	super()
	for x: float in [0.0, -9.0]:
		var car: Node3D = (load("res://assets/vehicles/compacto.glb") as PackedScene).instantiate()
		car.position = Vector3(x, 0.0, 0)
		car.rotation.y = 0.7
		add_child(car)
	var engine := Node3D.new()
	engine.position = Vector3(-8.2, 0.8, 1.0)
	add_child(engine)
	Fx.attach(&"car_fire", engine)


func _process(delta: float) -> void:
	var before := _t
	_t += delta
	if before <= 0.4 and _t > 0.4:
		Fx.burst(&"car_explosion", Vector3(0, 0.7, 0), Vector3.UP, 1.0)
		Fx.burst(&"explosion", Vector3(10, 0.5, 0), Vector3.UP, 1.0)
