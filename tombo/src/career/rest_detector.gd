class_name RestDetector
extends RefCounted
## Sabe quando a poeira baixou: corpo e veículo quietos, sem comando do
## jogador, por um tempo, depois de ter havido ação.

const BODY_SPEED := 0.5
const CAR_SPEED := 0.6
const CAR_SPIN := 0.4
const MIN_POINTS := 60      ## menos que isto é objeto se acomodando, não ação

var quiet_time := 0.0
var had_action := false
var _points := 0


func reset() -> void:
	quiet_time = 0.0
	had_action = false
	_points = 0


## `points`: pontuação atual. Se ela ainda sobe, ainda tem coisa caindo.
func step(delta: float, game: Gameplay, points: int) -> void:
	if points != _points:
		_points = points
		had_action = points >= MIN_POINTS
		quiet_time = 0.0
	quiet_time = quiet_time + delta if _is_quiet(game) else 0.0


func _is_quiet(game: Gameplay) -> bool:
	if Controls.move_vector().length() > 0.1 or Input.is_action_pressed("veh_accel") or Input.is_action_pressed("veh_brake"):
		return false
	if is_instance_valid(game.player) and game.player.mode != Actor.Mode.SEATED:
		if game.player.focus_velocity().length() > BODY_SPEED or game.player.mode == Actor.Mode.RECOVERING:
			return false
	if is_instance_valid(game.vehicle):
		if _fuse_lit(game.vehicle):
			return false          # pegou fogo: a explosão ainda vem
		if game.vehicle.linear_velocity.length() > CAR_SPEED or game.vehicle.angular_velocity.length() > CAR_SPIN:
			return false
	return true


static func _fuse_lit(car: Vehicle) -> bool:
	var e: Variant = car.get(&"explosion")
	return e is Object and float((e as Object).get(&"fuse")) >= 0.0
