class_name VehicleCrash
extends RefCounted
## Lê os contatos do passo e transforma em golpes medidos (`Hit`). O corpo do
## carro é rígido para o motor de física; a zona de deformação é feita aqui:
## parte do impulso volta e o carro continua avançando enquanto a lataria encolhe.

const MIN_SPEED := 1.5
const COOLDOWN := 0.08
const CRUMPLE_SPEED := 4.0          ## Abaixo disto a lataria não cede.
const RETAIN := 0.52                ## Fração do impulso devolvida a cada passo.
const SCRAPE_SPEED := 5.0

class Hit extends RefCounted:
	var position := Vector3.ZERO    ## Mundo.
	var normal := Vector3.UP        ## Mundo, empurrando o carro.
	var local := Vector3.ZERO
	var local_dir := Vector3.UP
	var extent := 0.0               ## Tamanho da área de contato (m).
	var speed := 0.0                ## Fechamento na normal (m/s).
	var severity := 0.0             ## Variação de velocidade do próprio carro (m/s).
	var full := 0.0                 ## Idem, da batida inteira (antes de descontar a sanfona).
	var impulse := 0.0
	var energy := 0.0
	var travel := 0.0               ## Quanto a lataria cedeu neste passo (m).
	var before := Vector3.ZERO      ## Velocidade do carro antes da batida.
	var other: Node3D
	var fresh := true               ## false = continuação do mesmo golpe.

var vehicle: Vehicle
var pending: Array[Hit] = []
var scrape_point := Vector3.ZERO
var scrape_speed := 0.0

var _time := 0.0
var _last := {}                     ## id do outro corpo -> [último contato, maior velocidade]


func _init(v: Vehicle) -> void:
	vehicle = v


func reset() -> void:
	pending.clear()
	_last.clear()


func process(state: PhysicsDirectBodyState3D) -> void:
	_time += state.step
	scrape_speed = 0.0
	var count := state.get_contact_count()
	if count == 0:
		return
	# Um golpe por corpo: média dos pontos do mesmo colisor.
	var ids: Array[int] = []
	for i in count:
		var id := state.get_contact_collider_id(i)
		if id not in ids:
			ids.append(id)
	for id in ids:
		_contact(state, id, count)


func _contact(state: PhysicsDirectBodyState3D, id: int, count: int) -> void:
	var sum := Vector3.ZERO
	var n := Vector3.ZERO
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var c := 0
	var other_vel := Vector3.ZERO
	var reported := 0.0
	var obj: Object = null
	for i in count:
		if state.get_contact_collider_id(i) != id:
			continue
		var pt := state.get_contact_local_position(i)
		sum += pt
		n += state.get_contact_local_normal(i)
		lo = lo.min(pt)
		hi = hi.max(pt)
		c += 1
		other_vel += state.get_contact_collider_velocity_at_position(i)
		reported += state.get_contact_impulse(i).length()
		obj = state.get_contact_collider_object(i)
	if n.length_squared() < 0.001 or obj is not Node3D:
		return
	n = n.normalized()
	var p := sum / c
	other_vel /= c
	var body := obj as RigidBody3D
	var inv_other := 0.0
	if obj is Vehicle:
		other_vel = (obj as Vehicle).pre_velocity_at(p)
	if body and not body.freeze:
		inv_other = 1.0 / body.mass
	elif not body:
		other_vel = Vector3.ZERO
	var before := vehicle.pre_velocity_at(p)
	var rel := before - other_vel
	var arm := (p - state.transform * state.center_of_mass_local).cross(n)
	var inv_eff := state.inverse_mass + arm.dot(state.inverse_inertia_tensor * arm)
	var closing := -rel.dot(n)
	# Objeto leve já saiu voando quando lemos a velocidade dele; o impulso conta a verdade.
	if inv_other > state.inverse_mass:
		closing = maxf(closing, reported * (inv_eff + inv_other))
	var slide := (rel + n * closing).length()
	if closing < MIN_SPEED:
		if slide > SCRAPE_SPEED and slide > scrape_speed and inv_other == 0.0:
			scrape_speed = slide
			scrape_point = p
		return
	var hit := Hit.new()
	hit.position = p
	hit.normal = n
	hit.speed = closing
	hit.impulse = closing / (inv_eff + inv_other)
	hit.severity = hit.impulse * state.inverse_mass
	hit.full = hit.severity
	hit.energy = 0.5 * closing * closing / (state.inverse_mass + inv_other)
	hit.extent = (hi - lo).length() * 0.5
	hit.before = vehicle.pre_velocity
	hit.other = obj as Node3D
	var inv := state.transform.affine_inverse()
	hit.local = inv * p
	hit.local_dir = (inv.basis * n).normalized()
	var last: Array = _last.get(id, [-1.0, 0.0])
	hit.fresh = _time - last[0] > COOLDOWN or closing > last[1] * 1.3
	_last[id] = [_time, closing if hit.fresh else last[1]]
	_crumple(state, hit, inv_other)
	pending.append(hit)
	if _last.size() > 24:
		_last.clear()


## Devolve parte do impulso, na medida do que a lataria ainda tem para ceder.
func _crumple(state: PhysicsDirectBodyState3D, hit: Hit, inv_other: float) -> void:
	if hit.severity < CRUMPLE_SPEED or inv_other > state.inverse_mass * 2.5:
		return
	var room := vehicle.damage.dents.room(hit.local, hit.local_dir)
	if room <= 0.02:
		return
	var keep := RETAIN * clampf(room / 0.12, 0.0, 1.0)
	keep = minf(keep, room / (hit.speed * state.step + 0.001))
	hit.travel = hit.speed * keep * state.step
	hit.severity *= 1.0 - keep
	state.apply_impulse(-hit.normal * hit.impulse * keep, hit.position - state.transform.origin)
