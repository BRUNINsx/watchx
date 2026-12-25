class_name VehicleWheel
extends RefCounted
## Estado de uma roda. Os números fixos vêm do VehicleSpec; os do dano mudam em jogo.

var index := 0                    ## 0 DE, 1 DD, 2 TE, 3 TD.
var axle := 0                     ## 0 dianteiro, 1 traseiro.
var side := -1.0
var anchor := Vector3.ZERO        ## Centro da roda em repouso, no espaço do carro.
var radius := 0.3

var steer := 0.0
var spin := 0.0                   ## rad/s, positivo para a frente.
var angle := 0.0
var compression := 0.0            ## m; 0 = repouso, negativo = estendida.
var load := 0.0                   ## N
var grounded := false
var point := Vector3.ZERO
var normal := Vector3.UP
var collider_id := 0
var ground_velocity := Vector3.ZERO
var surface: StringName = &"asphalt"
var surface_grip := 1.0
var surface_roll := 0.012
var surface_keep := 0.8           ## Quanto da aderência sobra depois do pico.

var slip := 0.0                   ## 1 = pico do pneu; acima disso escorrega.
var slide_speed := 0.0            ## m/s entre a borracha e o chão.
var drive_torque := 0.0
var brake_torque := 0.0
var hold := Vector2.ZERO          ## Deformação da borracha parada: segura o carro na ladeira.

# Dano
var attached := true
var toe := 0.0                    ## Roda torta: puxa a direção (rad).
var camber := 0.0
var grip_mul := 1.0
var spring_mul := 1.0
var damper_mul := 1.0


func reset_motion() -> void:
	spin = 0.0
	steer = 0.0
	compression = 0.0
	hold = Vector2.ZERO
	slip = 0.0
	slide_speed = 0.0
	collider_id = 0


func heal() -> void:
	attached = true
	toe = 0.0
	camber = 0.0
	grip_mul = 1.0
	spring_mul = 1.0
	damper_mul = 1.0
