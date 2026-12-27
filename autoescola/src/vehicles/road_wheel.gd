class_name RoadWheel
extends RefCounted
## Uma roda com o seu pneu. A borracha é modelada como uma escova: o ponto de
## contato torce `twist` metros antes de escorregar e destorce conforme a roda
## gira. Parado, essa torção segura o veículo na ladeira; andando, vira a curva
## de aderência. Longitudinal e lateral dividem o mesmo limite.

const STIFF_LONG := 40.0          ## N por N de carga, por metro torcido.
const STIFF_SIDE := 34.0
const RELAX_LONG := 0.30          ## m rodados para o pneu "assentar".
const RELAX_SIDE := 0.42
const SLIDE_AT := 1.5             ## Torção (relativa ao limite) em que o pneu solta de vez.
const REST_DAMP := 1.1            ## Amortecimento da borracha quase parada (N·s/m por N).

# Medidas e regulagens, vindas de VehicleParams
var axle := 0
var side := -1.0                  ## -1 esquerda, 1 direita, 0 moto.
var twin: RoadWheel               ## A do outro lado do eixo (null na moto).
var anchor := Vector3.ZERO        ## Centro da roda com o veículo em repouso.
var radius := 0.3
var inertia := 1.0
var rest_load := 2500.0           ## N na balança.
var rate := 30000.0               ## Mola, N/m.
var damping := 2500.0             ## N·s/m
var bar := 0.0                    ## Barra estabilizadora, N por m de diferença entre os lados.
var steers := 0.0                 ## Fração do esterço.
var drive := 0.0                  ## Fração do torque total.
var brake_max := 0.0              ## N·m com o pedal no fundo.
var park_max := 0.0               ## N·m do freio de mão (0 = não atua aqui).

# Comandos deste passo
var steer := 0.0
var brake := 0.0                  ## N·m pedidos pelo freio de serviço.
var park := 0.0
var esc := 0.0                    ## N·m extras do controle de estabilidade.

# Leituras
var spin := 0.0                   ## rad/s para a frente.
var angle := 0.0
var travel := 0.0                 ## m além do repouso; positivo = mola comprimida.
var load := 0.0                   ## N
var slip := 0.0                   ## 1 = limite do pneu; acima, arrasta ou patina.
var locked := false               ## Travada pelo freio com o veículo andando.
var limit := 0.0                  ## Força máxima do pneu agora (N).

# Piso
var grounded := false
var point := Vector3.ZERO
var normal := Vector3.UP
var ground_id := 0
var surface: StringName = &"asphalt"
var grip := 1.0                   ## Do piso, seco.
var wet_factor := 1.0             ## Quanto este piso perde no molhado além do asfalto.
var resist := 1.0                 ## Multiplica a resistência ao rolar.
var loose := 0.8                  ## Aderência que sobra depois de escorregar.

# Conta do passo: giro novo = (num ∓ stop + dt·motor) / div
var num := 0.0
var div := 1.0
var stop := 0.0
var vx := 0.0
var vy := 0.0
var _twist := Vector2.ZERO
var _ahead := Vector3.FORWARD
var _right := Vector3.RIGHT
var _soft := 1.0                  ## Rigidez que resta com o pneu já torcido.
var _damp := 0.0
var _ease_x := 1.0
var _ease_y := 1.0


func settle() -> void:
	_twist = Vector2.ZERO
	ground_id = 0
	load = rest_load
	for zeroed: StringName in [&"spin", &"steer", &"travel", &"slip", &"esc"]:
		set(zeroed, 0.0)
	locked = false


## No ar: só o freio e o motor mexem no giro.
func float_free(dt: float) -> void:
	load = 0.0
	limit = 0.0
	slip = 0.0
	locked = false
	_twist = Vector2.ZERO
	num = inertia * spin
	div = inertia
	stop = dt * (brake + park + 2.0)


## Prepara o contato. `v` = velocidade do corpo no ponto; `mu` = aderência final.
func touch(body: Basis, v: Vector3, mu: float, rolling: float, abs_on: bool, dt: float) -> void:
	_ahead = -body.z if steer == 0.0 else (-body.z).rotated(body.y, -steer)
	_right = _ahead.cross(normal).normalized()
	_ahead = normal.cross(_right)
	vx = v.dot(_ahead)
	vy = v.dot(_right)
	var tread := absf(spin * radius)
	var gap := Vector2(vx - spin * radius, vy)
	# Quanto maior a carga, menos cada quilo agarra.
	limit = mu * load * (1.08 - 0.08 * load / rest_load)
	# Escorregando de verdade, a borracha perde parte do que segurava.
	var ratio := gap.length() / (maxf(absf(vx), tread) + 1.5)
	limit = maxf(limit * (1.0 - (1.0 - loose) * clampf((ratio - 0.17) / 0.35, 0.0, 1.0)), 1.0)
	_ease_x = 1.0 / (1.0 + dt * tread / RELAX_LONG)
	_ease_y = 1.0 / (1.0 + dt * tread / RELAX_SIDE)
	var strain := _strain((_twist.x + dt * gap.x) * _ease_x, (_twist.y + dt * gap.y) * _ease_y)
	_soft = _yielding(strain)
	slip = minf(strain / SLIDE_AT, 1.0) + maxf(ratio - 0.17, 0.0) * 5.0
	_damp = REST_DAMP * load / (1.0 + vx * vx * 0.45)
	# Força = base + pull · (giro novo · raio): dá para resolver o giro sem oscilar.
	var give := _soft * STIFF_LONG * load
	var pull := give * dt * _ease_x + _damp
	var base := -give * _twist.x * _ease_x - pull * vx
	num = inertia * spin - dt * radius * base
	div = inertia + dt * radius * radius * pull
	var holding := brake + esc
	if abs_on and absf(vx) > 1.4:
		# ABS: fica no limite, descontado o que a curva já usa.
		var used := clampf(_soft * STIFF_SIDE * load * _twist.y / limit, -0.9, 0.9)
		holding = minf(holding, limit * radius * 0.95 * sqrt(1.0 - used * used))
	holding += park
	stop = dt * (holding + rolling * resist * load * radius)
	locked = holding > 1.0 and absf(num) <= stop and absf(vx) > 1.4


## Aplica o torque do motor nesta roda e resolve o giro.
func turn(torque: float, dt: float) -> void:
	var total := num + dt * torque
	spin = 0.0 if absf(total) <= stop else (total - signf(total) * stop) / div
	angle = wrapf(angle + spin * dt, -PI, PI)


## Força do chão no pneu, já com a carga da suspensão.
func ground_force(dt: float) -> Vector3:
	_twist.x = (_twist.x + dt * (vx - spin * radius)) * _ease_x
	_twist.y = (_twist.y + dt * vy) * _ease_y
	var push := Vector2(
		-_soft * STIFF_LONG * load * _twist.x - _damp * (vx - spin * radius),
		-_soft * STIFF_SIDE * load * _twist.y - _damp * vy).limit_length(limit)
	var strain := _strain(_twist.x, _twist.y)
	if strain > SLIDE_AT:
		_twist *= SLIDE_AT / strain
	return normal * load + _ahead * push.x + _right * push.y


func _strain(x: float, y: float) -> float:
	return Vector2(STIFF_LONG * x, STIFF_SIDE * y).length() * load / limit


## Cede aos poucos: a força chega ao limite exatamente em SLIDE_AT.
static func _yielding(strain: float) -> float:
	return 1.0 - strain * strain * 4.0 / 27.0 if strain < SLIDE_AT else 1.0 / strain
