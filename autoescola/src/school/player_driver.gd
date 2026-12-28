class_name PlayerDriver
extends Node
## Leva os comandos do jogador ao veículo e cuida do que o motorista faz com o
## corpo: olhar, ajustar banco, pôr o cinto. Um robô pode assumir com `pilot`.

signal prep_done(id: StringName)

const LOOK_MEMORY := 6.0            ## Olhar para o lado vale por este tempo (s).
const LOOK_START := 20.0           ## Para sair do lugar: tempo de olhar, soltar o freio e arrancar.
const FOOT_OFF := 0.08             ## Pedal abaixo disto está solto.
const PREP := {
	&"porta": "Fechar a porta", &"banco": "Ajustar o banco", &"retrovisores": "Ajustar os retrovisores",
	&"cinto": "Colocar o cinto", &"capacete": "Colocar o capacete", &"viseira": "Fechar a viseira",
	&"cavalete": "Recolher o cavalete",
}
const CLUTCH_HELP_SHIFT := 0.28

var session: Session
var vehicle: SimVehicle
var user := RoadUser.new()
## Quando preenchido, dirige no lugar do jogador: `pilot.drive(vehicle, delta)`.
var pilot: RefCounted
var controls_locked := false        ## Caixa de diálogo aberta.
var clutch_help := false
var looked := {&"left": -INF, &"right": -INF, &"back": -INF}
var _clock := 0.0
var _turned := 0.0
var _shift_t := 0.0
var _shift_to := 0


func setup(s: Session, v: SimVehicle) -> void:
	session = s
	vehicle = v
	process_physics_priority = -10
	clutch_help = Settings.get_value("game/clutch_help") and s.config.kind != "exame" and v.has_clutch()
	user.kind = v.kind if v.kind != &"articulated" else &"truck"
	user.node = v
	user.is_player = true
	user.half_len = v.size().z * 0.5
	user.half_width = v.size().x * 0.5
	s.users.add(user)
	_update_user()


func _physics_process(delta: float) -> void:
	_clock += delta
	if pilot:
		pilot.drive(vehicle, delta)
	elif controls_locked:
		_hold_still()
	else:
		_read_controls(delta)
	_cancel_blinker(delta)
	_update_user()


func _hold_still() -> void:
	var i := vehicle.input
	i.throttle = 0.0
	i.front_brake = 0.0
	i.steer = 0.0
	# Segura no freio, com a embreagem no fundo para o motor não morrer.
	i.brake = 1.0
	i.clutch = 1.0


func _read_controls(delta: float) -> void:
	var i := vehicle.input
	i.steer = Controls.steer()
	i.throttle = Controls.pedal(&"throttle")
	i.brake = Controls.pedal(&"brake")
	i.front_brake = Controls.pedal(&"front_brake")
	# Pedais juntos no automático: o freio vence, como nos carros atuais.
	if vehicle.has_selector() and i.brake > 0.15:
		i.throttle = 0.0
	i.lean = Controls.lean()
	i.clutch = _help_clutch(delta) if clutch_help else Controls.pedal(&"clutch")
	var hands_off := session.cabin != null and session.cabin.by_keys
	if hands_off:                   # As setas do teclado estão escolhendo peças, não dirigindo.
		i.steer = 0.0
		i.throttle = 0.0
	vehicle.horn = Input.is_action_pressed("horn") or session.cabin != null and session.cabin.holding("buzina")
	if Input.is_action_pressed("look_left"):
		note_look(&"left")
	if Input.is_action_pressed("look_right"):
		note_look(&"right")
	if Input.is_action_pressed("look_back"):
		note_look(&"back")


func _unhandled_input(event: InputEvent) -> void:
	if pilot or controls_locked or not event.is_pressed() or event.is_echo():
		return
	if session.cabin and session.cabin.by_keys:
		return                      # Espaço e A apertam o botão em foco e também chegam aqui.
	for a: StringName in [&"gear_up", &"gear_down", &"blinker_left", &"blinker_right", &"hazard", &"lights", &"wipers", &"engine", &"handbrake"]:
		if event.is_action_pressed(a):
			do_action(a)


## Botões do painel: o HUD também chama direto.
func do_action(a: StringName) -> void:
	var v := vehicle
	match a:
		&"gear_up":
			_shift(1)
		&"gear_down":
			_shift(-1)
		&"blinker_left":
			v.blinker = 0 if v.blinker == -1 else -1
			_turned = 0.0
		&"blinker_right":
			v.blinker = 0 if v.blinker == 1 else 1
			_turned = 0.0
		&"hazard":
			v.hazard = not v.hazard
		&"lights":
			v.headlight = (v.headlight + 1) % 3
		&"wipers":
			v.wiper = (v.wiper + 1) % 3
		&"engine":
			if v.engine_on:
				v.stop_engine()
			else:
				v.start_engine()
		&"handbrake":
			v.handbrake = 0.0 if v.handbrake > 0.5 else 1.0


func _shift(dir: int) -> void:
	if vehicle.shifts_by_hand():
		ask_gear(clampi(vehicle.gear + dir, 0 if vehicle.is_moto() else -1, vehicle.gear_count()))


## Pede uma marcha: tecla, alavanca do HUD e painel da cabine passam por aqui. Com
## a ajuda ligada, quem pisa na embreagem é o jogo. Devolve false se não entrou.
func ask_gear(to: int) -> bool:
	if to == vehicle.gear:
		return true
	if clutch_help and vehicle.has_clutch():
		_shift_to = to
		_shift_t = CLUTCH_HELP_SHIFT
		return true
	if vehicle.shift_to(to):
		return true
	Events.toast.emit("Pise na embreagem até o fim para trocar a marcha." if vehicle.has_clutch() else "Reduza antes de trocar.")
	Controls.vibrate(40)
	return false


## Alavanca do automático. Com o acelerador pisado ela não engata D nem R: o carro
## sairia em disparada assim que o freio aliviasse.
func ask_selector(to: StringName) -> bool:
	if to in [&"D", &"R"] and to != vehicle.selector and Controls.pedal(&"throttle") > FOOT_OFF:
		Events.toast.emit("Tire o pé do acelerador antes de engatar.")
		Controls.vibrate(40)
		return false
	if vehicle.set_selector(to):
		return true
	Events.toast.emit("Ligue o motor e pise no freio para mover a alavanca.")
	return false


## Embreagem automática de treino: aperta para trocar e quando o giro cai.
func _help_clutch(delta: float) -> float:
	if _shift_t > 0.0:
		_shift_t -= delta
		if _shift_t <= CLUTCH_HELP_SHIFT * 0.5 and vehicle.gear != _shift_to:
			vehicle.shift_to(_shift_to)
		return 1.0
	if vehicle.gear == 0 or not vehicle.engine_on:
		return 1.0
	var idle := float(vehicle.spec.get("physics", {}).get("idle_rpm", 850))
	var bite := clampf((vehicle.rpm - idle * 1.05) / (idle * 1.1), 0.0, 1.0)
	return 1.0 - bite


# --- Preparação -------------------------------------------------------------------

## [{id, label, done}] do que falta ou já foi ajustado neste veículo.
func prep_list() -> Array[Dictionary]:
	var v := vehicle
	var out: Array[Dictionary] = []
	var ids: Array[StringName] = [&"porta", &"banco", &"retrovisores", &"cinto"]
	if v.is_moto():
		ids = [&"retrovisores", &"capacete", &"viseira", &"cavalete"]
	for id in ids:
		out.append({"id": id, "label": PREP[id], "done": prep_ok(id)})
	if v.kind == &"bus" and v.speed_kmh < 0.5:
		out.append({"id": &"portas", "label": "Fechar as portas" if v.door_open else "Abrir as portas", "done": not v.door_open})
	return out


func prep_ok(id: StringName) -> bool:
	var v := vehicle
	match id:
		&"porta": return not v.door_open
		&"banco": return v.seat_adjusted
		&"retrovisores": return v.mirrors_adjusted
		&"cinto": return v.belt
		&"capacete": return v.helmet
		&"viseira": return v.visor_closed
		&"cavalete": return not v.stand_down
	return session.cabin == null or session.cabin.is_done(String(id))


## Conclui um item sem o gesto. Só para robôs e demonstração: o jogador usa a cabine.
func do_prep(id: StringName) -> void:
	if id == &"portas":
		vehicle.door_open = not vehicle.door_open and vehicle.speed_kmh < 0.5
	else:
		session.cabin.auto(id)
	prep_done.emit(id)


func prepare_all() -> void:
	for p in prep_list():
		if not p.done:
			do_prep(p.id)


# --- Atenção ----------------------------------------------------------------------

## A câmera e os botões de olhar avisam aqui: left | right | back.
func note_look(side: StringName) -> void:
	looked[side] = _clock


func looked_recently(side: StringName, window := LOOK_MEMORY) -> bool:
	return _clock - float(looked[side]) <= window


# --- Seta e registro na via -------------------------------------------------------

## Como no carro de verdade, a seta desarma quando o volante volta.
func _cancel_blinker(delta: float) -> void:
	var v := vehicle
	if v.blinker == 0 or v.is_moto():
		return
	var yaw := -v.angular_velocity.y * delta
	_turned += yaw
	if absf(_turned) > 0.9 and signf(_turned) == v.blinker and absf(v.input.steer) < 0.12:
		v.blinker = 0
		_turned = 0.0


func _update_user() -> void:
	var v := vehicle
	user.pos = v.global_position
	user.vel = v.linear_velocity
	user.forward = -v.global_basis.z
	user.signal_side = 0 if v.hazard else v.blinker
	user.parked = not v.engine_on and v.speed_kmh < 0.5
