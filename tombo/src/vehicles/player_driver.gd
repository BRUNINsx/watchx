class_name PlayerDriver
extends Node
## Liga a entrada do jogador ao veículo pai enquanto ele for o alvo do controle.

const HORNS := {"esportivo": "buzina_esportivo", "caminhao": "buzina_caminhao"}

var vehicle: Vehicle
var _active := false


func _ready() -> void:
	vehicle = get_parent() as Vehicle
	process_physics_priority = -10


func _physics_process(_delta: float) -> void:
	var mine := Game.gameplay != null and Game.gameplay.control_target == vehicle
	if not mine:
		if _active:
			_active = false
			_release()
		return
	_active = true
	vehicle.throttle = Input.get_action_strength("veh_accel")
	vehicle.brake = Input.get_action_strength("veh_brake")
	vehicle.handbrake = Input.get_action_strength("veh_handbrake")
	vehicle.steer = Controls.steer()
	if Input.is_action_just_pressed("veh_horn"):
		Sfx.play_3d(HORNS.get(vehicle.vehicle_id, "buzina"), vehicle.global_position + Vector3.UP)
		Events.horn.emit(vehicle)


func _release() -> void:
	vehicle.throttle = 0.0
	vehicle.brake = 0.0
	vehicle.handbrake = 0.0
	vehicle.steer = 0.0
