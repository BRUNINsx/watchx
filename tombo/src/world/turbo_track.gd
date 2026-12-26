class_name TurboTrack
extends Area3D
## Fita turbo do loop: empurra o carro ao longo da pista até a velocidade que
## completa a volta e o traz para o meio. Sem ela, só os carros mais fortes
## venceriam a subida; quem entra devagar demais ainda cai.

const PUSH := 46.0          ## Aceleração máxima ao longo da pista (m/s²).
const MIN_ENTRY := 9.0      ## Abaixo disto a fita não pega (m/s).
const WINDOW := 5           ## Pontos à frente vigiados por passo.

@export var centers := PackedVector3Array()
@export var ups := PackedVector3Array()
@export var target_speed := 20.0

var _riders := {}           ## corpo -> índice do ponto mais próximo


func _init() -> void:
	collision_layer = 0
	collision_mask = Layers.VEHICLES
	monitorable = false


func _ready() -> void:
	set_physics_process(false)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node3D) -> void:
	if body is RigidBody3D and not _riders.has(body):
		_riders[body] = 0
		set_physics_process(true)


func _on_exit(body: Node3D) -> void:
	_riders.erase(body)
	set_physics_process(not _riders.is_empty())


func _physics_process(_delta: float) -> void:
	for body: RigidBody3D in _riders:
		_push(body)


func _push(body: RigidBody3D) -> void:
	var p := to_local(body.global_position)
	var at: int = _riders[body]
	var near := at
	for i in range(at, mini(at + WINDOW, centers.size() - 1)):
		if p.distance_squared_to(centers[i]) < p.distance_squared_to(centers[near]):
			near = i
	_riders[body] = near
	if near >= centers.size() - 2 or p.distance_to(centers[near]) > 3.2:
		return
	var along := (centers[near + 1] - centers[near]).normalized()
	var v := global_basis.inverse() * body.linear_velocity
	var speed := v.dot(along)
	if speed < MIN_ENTRY:
		return
	var accel := along * clampf((target_speed - speed) * 9.0, -6.0, PUSH)
	# Para o lado: mola e amortecedor até o meio da fita.
	var side := along.cross(ups[near]).normalized()
	accel += side * clampf((centers[near] - p).dot(side) * 14.0 - v.dot(side) * 5.0, -18.0, 18.0)
	body.apply_central_force(global_basis * accel * body.mass)
