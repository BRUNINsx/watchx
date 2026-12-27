class_name AxleWheel
extends RefCounted
## Estado de uma roda. Os números fixos vêm de VehicleParams.

var axle := 0
var side := -1.0                  ## -1 esquerda, 1 direita, 0 moto.
var anchor := Vector3.ZERO        ## Centro da roda em repouso, no espaço do corpo.
var radius := 0.3
var inertia := 1.0
var static_load := 2500.0         ## N
var spring := 30000.0
var damper := 2500.0
var antiroll := 0.0
var steers := 0.0                 ## Fração do esterço.
var drive := 0.0                  ## Fração do torque total que chega nesta roda.
var brake_max := 0.0              ## N·m com o pedal no fundo.
var park_max := 0.0               ## N·m do freio de mão (0 = não atua aqui).

var steer := 0.0
var spin := 0.0                   ## rad/s, positivo para a frente.
var angle := 0.0
var compression := 0.0            ## m; 0 = repouso, negativo = estendida.
var load := 0.0                   ## N
var grounded := false
var point := Vector3.ZERO
var normal := Vector3.UP
var forward := Vector3.FORWARD
var lateral := Vector3.RIGHT
var collider_id := 0
var surface: StringName = &"asphalt"
var surface_grip := 1.0
var surface_roll := 1.0
var surface_keep := 0.8
var hold := Vector2.ZERO          ## Borracha torcida parada: segura na ladeira.
var slip := 0.0                   ## 1 = pico do pneu; acima disso escorrega.
var locked := false               ## Travada pelo freio com o veículo andando.

# Rascunho do passo (calculado antes de resolver a transmissão)
var vx := 0.0
var vy := 0.0
var fmax := 0.0
var kx := 0.0
var k := 0.0
var num := 0.0                    ## Giro novo = (num ± freio) / div.
var div := 1.0
var stop := 0.0
var brake_torque := 0.0
var park_torque := 0.0


func reset_motion() -> void:
	spin = 0.0
	steer = 0.0
	compression = 0.0
	hold = Vector2.ZERO
	slip = 0.0
	locked = false
	load = static_load
	collider_id = 0
