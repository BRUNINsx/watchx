class_name TrafficCar
extends RefCounted
## Estado de um veículo do trânsito. Anda sobre a rota (`x`) com desvio lateral
## próprio (`d`); quem decide é o `CarMind`. Posição = para-choque dianteiro.

enum Mode { DRIVE, PARKING, PARKED, KNOCKED }

var id := 0
var vehicle_id := ""
var kind := &"car"
var profile := &"normal"
var user := RoadUser.new()
var path: CarPath
var body: TrafficBody               ## null quando está longe.
var mode := Mode.DRIVE

# Medidas
var length := 4.0
var width := 1.7
var wheelbase := 2.5
var overhang := 0.8

# Movimento
var x := 0.0
var v := 0.0
var a := 0.0
var d := 0.0                        ## Desvio do eixo da faixa, + = direita (eixo dianteiro).
var dr := 0.0                       ## O mesmo, no eixo traseiro.
var d_goal := 0.0
var back := false                   ## Em ré.
var lane_id := -1
var lane_s := 0.0

# Motorista
var desire := 0.95
var headway := 1.6
var accel_max := 1.6
var brake := 1.9
var margin := 1.8
var patience := 6.0
var delay := 0.8
var drift := 0.05
var forgetful := false              ## Esquece a seta na próxima manobra.
var phase := 0.0
var hold_x := INF                   ## Não passa daqui (linha de retenção, faixa de pedestre).

# Planos
var cross: Crossing                 ## Próximo cruzamento, ou o atual.
var tail: Array[Crossing] = []      ## Já saiu com a frente, falta a traseira.
var sig := 0                        ## Seta pedida.
var sig_time := 0.0
var retreat := 0.0                  ## Metros que ainda vai recuar para dar espaço.
var retreat_t := 0.0
var retreated := 0.0
var ask_from := 0.0                 ## Quando ligou a seta para mudar de faixa.
var ask_last := -9.0
var blocker: RoadUser               ## Quem está impedindo de andar.
var blocked := 0.0
var pass_user: RoadUser             ## Quem está sendo ultrapassado ou contornado.
var pass_until := 0.0               ## Rota até onde o desvio vai.
var stall := 0.0                    ## Segundos parado sem motivo de regra.
var stop_reason := &""
var limit := 11.0                   ## m/s, relido de vez em quando.
var limit_t := 0.0
var think_t := 0.0
var react_t := 0.0                  ## Demora para sair.
var surprise := 0.0                 ## Freada por imprevisto em curso (s).
var bus_wait := 0.0
var bus_done := -1                  ## Faixa cujo ponto já foi atendido.
var slot: Dictionary = {}           ## Vaga em uso.
var park_t := 0.0
var emergency := false
var fixed := Transform3D.IDENTITY   ## Pose quando não segue a rota (estacionado, batido).


func set_size(size: Vector3, base := 0.0) -> void:
	width = size.x
	length = size.z
	wheelbase = base if base > 0.1 else length * (0.62 if length < 7.0 else 0.52)
	overhang = (length - wheelbase) * 0.5
	user.half_len = length * 0.5
	user.half_width = width * 0.5


func set_profile(p: StringName, rng: RandomNumberGenerator) -> void:
	profile = p
	var k: Dictionary = DriverProfile.KINDS[p]
	desire = k.desire * rng.randf_range(0.97, 1.03)
	headway = k.headway * rng.randf_range(0.95, 1.1)
	accel_max = k.accel
	brake = k.brake
	margin = k.margin
	patience = k.patience
	delay = k.delay * rng.randf_range(0.6, 1.3)
	drift = k.drift
	forgetful = rng.randf() < k.forget
	phase = rng.randf() * TAU
	if kind == &"moto":
		accel_max *= 1.25
	elif kind in [&"bus", &"truck"]:
		accel_max *= 0.6
		desire *= 0.92
		headway += 0.4


## Um passo. `dt` pode ser maior para quem está longe.
func move(dt: float) -> void:
	v = maxf(v + a * dt, 0.0)
	if v < 0.12 and a <= 0.0:
		v = 0.0
	var dx := v * dt * (-1.0 if back else 1.0)
	if not back and x + dx > hold_x:
		dx = maxf(hold_x - x, 0.0)
		if v < 1.0:
			v = 0.0
	x += dx
	var most := slope() * v
	var side := clampf((d_goal - d) * 2.0, -most, most) * dt
	d += side
	dr += (d - dr) * clampf(absf(dx) / wheelbase, 0.0, 1.0)
	place()


## Quanto pode andar de lado por metro: volante todo virado devagar, suave correndo.
func slope() -> float:
	return minf(0.42, 1.5 / maxf(v, 0.1))


## Atualiza faixa e o registro que os outros sistemas leem.
func place() -> void:
	var i := path.index_at(x)
	lane_id = path.ids[i]
	lane_s = x - path.starts[i]
	var xf := transform()
	var f := -xf.basis.z
	user.forward = f
	user.pos = xf.origin
	user.vel = f * v * (-1.0 if back else 1.0)
	user.lane = lane_id
	user.s = lane_s - length * 0.5


## Origem no chão, no centro do comprimento. Frente = -Z.
func transform() -> Transform3D:
	if path == null or mode == Mode.KNOCKED or mode == Mode.PARKED:
		return fixed
	var f := path.point(x - overhang, d)
	var r := path.point(x - overhang - wheelbase, dr)
	var dir := f - r
	if dir.length_squared() < 0.01:
		dir = path.dir(x)
	return Transform3D(Basis.looking_at(dir, Vector3.UP), (f + r) * 0.5)


## Fora do padrão "no meio da própria faixa": os outros não podem supor que passa.
func odd() -> bool:
	return absf(d) > 0.6 or mode != Mode.DRIVE or back


## Fica parado em `xf` (vaga ou depois de uma batida).
func rest_at(xf: Transform3D, m: Mode) -> void:
	mode = m
	fixed = xf
	v = 0.0
	a = 0.0
	user.pos = xf.origin
	user.forward = -xf.basis.z
	user.vel = Vector3.ZERO
	user.signal_side = 0


func rear_x() -> float:
	return x - length
