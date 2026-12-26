class_name ActorIntent
extends RefCounted
## O que o personagem QUER fazer neste passo. O jogador preenche pela entrada;
## NPC, teste ou replay preenchem direto. O resto do sistema não sabe a diferença.

const JUMP_BUFFER := 0.14

## Direção desejada no mundo (XZ), comprimento 0..1.
var move := Vector3.ZERO
var sprint := false
var walk := false
var jump_held := false
var crouch_held := false
var parkour_held := false
var grab_held := false
var crouch_pressed := false
var prone_pressed := false
var parkour_pressed := false
var grab_pressed := false
var ragdoll_pressed := false
var interact_pressed := false

var _jump_left := 0.0


func press_jump() -> void:
	_jump_left = JUMP_BUFFER


## O pulo fica guardado por um instante: apertar um pouco antes de tocar o chão vale.
func wants_jump() -> bool:
	return _jump_left > 0.0


func consume_jump() -> void:
	_jump_left = 0.0


func tick(delta: float) -> void:
	_jump_left = maxf(_jump_left - delta, 0.0)


func clear_presses() -> void:
	crouch_pressed = false
	prone_pressed = false
	parkour_pressed = false
	grab_pressed = false
	ragdoll_pressed = false
	interact_pressed = false


func clear() -> void:
	move = Vector3.ZERO
	sprint = false
	walk = false
	jump_held = false
	crouch_held = false
	parkour_held = false
	grab_held = false
	_jump_left = 0.0
	clear_presses()


## Agachar ou deitar desliga a corrida travada; senão o corpo levantaria sozinho.
func stop_sprint(is_player: bool) -> void:
	sprint = false
	if is_player:
		Controls.sprinting = false


## Lê a entrada unificada. `cam_yaw` gira o analógico para o mundo.
func read_player(cam_yaw: float) -> void:
	var v := Controls.move_vector()
	move = Vector3(v.x, 0.0, v.y).rotated(Vector3.UP, cam_yaw)
	sprint = Controls.read_sprint()
	walk = Input.is_action_pressed("walk")
	jump_held = Input.is_action_pressed("jump")
	crouch_held = Input.is_action_pressed("crouch")
	parkour_held = Input.is_action_pressed("parkour")
	grab_held = Input.is_action_pressed("grab")
	if Input.is_action_just_pressed("jump"):
		press_jump()
	crouch_pressed = Input.is_action_just_pressed("crouch")
	prone_pressed = Input.is_action_just_pressed("prone")
	parkour_pressed = Input.is_action_just_pressed("parkour")
	grab_pressed = Input.is_action_just_pressed("grab")
	ragdoll_pressed = Input.is_action_just_pressed("ragdoll")
	interact_pressed = Input.is_action_just_pressed("interact")
