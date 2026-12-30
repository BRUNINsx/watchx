class_name Locomotion
extends RefCounted
## Movimento no chão e no ar: aceleração, curvas, posturas, pulo, deslize,
## rolamento, degraus, pousos e trombadas.

enum Stance { STAND, CROUCH, PRONE, SLIDE, ROLL }

const SPEED_SLOW := 1.3
const SPEED_RUN := 5.4
const SPEED_SPRINT := 9.0            # 32 km/h
const SPEED_CROUCH := 1.7
const SPEED_CARRY := 2.1             # com alguém no colo
const SPEED_PRONE := 0.8
const ACCEL := 22.0
const BRAKE := 26.0
const BRAKE_FAST := 19.0           # freada de quem vinha correndo: escorrega um pouco
const AIR_ACCEL := 7.0
const GRAVITY_UP := 15.5
const GRAVITY_DOWN := 20.0
const JUMP_SPEED := 6.1            # ~1,2 m de altura
const COYOTE := 0.12
const STEP_HEIGHT := 0.38
const CROUCH_HEIGHT := 1.15
const LOW_HEIGHT := 0.75
const TERMINAL := 45.0
# Velocidade de queda ao tocar o chão (m/s).
const LAND_SOFT := 7.5             # até ~1,4 m extra de altura: nem sente
const LAND_HARD := 11.5            # acima: só rolando
const LAND_ROLL_MAX := 16.5        # acima: nem rolando
const LAND_AUTO_ROLL := 13.5       # até aqui quem vem correndo rola sozinho
const WALL_STAGGER := 4.4
const WALL_CRASH := 6.4
const TRACTION := {"ice": 0.12, "snow": 0.55, "sand": 0.7, "grass": 0.9, "dirt": 0.85}

var a: Actor
var stance: Stance = Stance.STAND
var surface := "concrete"
## Ligado por ferramenta na mão ou objeto carregado: o corpo encara `aim_yaw`
## e anda de lado e de costas.
var aiming := false
var aim_yaw := 0.0
var air_time := 0.0
var flip := FlipTrick.new()
var style: GaitStyle

var _stance_time := 0.0
var _coyote := 0.0
var _crouch_hold := 0.0
var _roll_armed := 0.0
var _fall_speed := 0.0
var _stagger_left := 0.0
var _traction := 1.0
var _step_smooth := 0.0
var _foot_dist := 0.0
var _surface_tick := 0
var _jump_origin := Vector3.ZERO
var _slide_dir := Vector3.FORWARD
var _blocked := false
var _skidding := false
var _turning := false
var _last_speed := 0.0


func _init(actor: Actor) -> void:
	a = actor
	style = GaitStyle.new(actor)


func reset() -> void:
	stance = Stance.STAND
	air_time = 0.0
	_jump_origin = a.global_position
	_stagger_left = 0.0
	_step_smooth = 0.0
	flip.cancel(a)
	style.reset()
	a.body_mod.reset()


func speed() -> float:
	return Vector2(a.velocity.x, a.velocity.z).length()


func grounded() -> bool:
	return a.is_on_floor()


func step(delta: float) -> void:
	var on_floor := a.is_on_floor()
	_stance_time += delta
	_coyote = COYOTE if on_floor else _coyote - delta
	_roll_armed -= delta
	_read_stance_input(delta, on_floor)
	if a.mode == Actor.Mode.EMOTE and (a.intent.move.length() > 0.2 or a.intent.wants_jump() or stance != Stance.STAND):
		a.emotes.cancel()
	if a.parkour.try_start():
		return
	_move_horizontal(delta, on_floor)
	if a.intent.wants_jump() and _coyote > 0.0 and _can_jump():
		_jump()
		on_floor = false
	if not on_floor:
		_fall(delta)
	var before := a.velocity
	var from := a.global_position
	if on_floor:
		_step_up(delta, _blocked)
	a.move_and_slide()
	# Quina que a cápsula lê como rampa também trava: se não andou, tenta subir.
	var want := Vector2(before.x, before.z).length() * delta
	_blocked = on_floor and want > 0.02 and Vector2(a.global_position.x - from.x, a.global_position.z - from.z).length() < want * 0.6
	if _hit_walls(before):
		return
	if a.is_on_floor():
		if air_time > 0.05 and _land(-before.y):
			return
		air_time = 0.0
		_jump_origin = a.global_position      # voo se mede do último chão
		_sample_surface(delta)
	_face(delta)
	style.step(delta)
	_animate(delta)
	a.body_mod.sample_feet(a.is_on_floor() and speed() < 3.2 and stance in [Stance.STAND, Stance.CROUCH])


# --- Posturas -----------------------------------------------------------------

func _read_stance_input(delta: float, on_floor: bool) -> void:
	var intent := a.intent
	_crouch_hold = _crouch_hold + delta if intent.crouch_held else 0.0
	if intent.crouch_pressed:
		if not on_floor:
			_roll_armed = 0.45
		elif stance == Stance.STAND:
			if speed() > 6.4:
				_start_slide()
			elif speed() > 3.0:
				start_roll()
			else:
				intent.stop_sprint(a.is_player)
				_set_stance(Stance.CROUCH)
		elif stance in [Stance.CROUCH, Stance.PRONE]:
			_stand_up()
	if intent.prone_pressed or (_crouch_hold > 0.55 and stance == Stance.CROUCH and _stance_time > 0.5 and speed() < 0.5):
		if on_floor and stance in [Stance.STAND, Stance.CROUCH]:
			intent.stop_sprint(a.is_player)
			_set_stance(Stance.PRONE)
	if intent.sprint and intent.move.length() > 0.5 and stance == Stance.CROUCH:
		_stand_up()
	match stance:
		Stance.SLIDE:
			var enough := _stance_time > 0.45 and not intent.crouch_held
			if speed() < 2.2 or enough or not on_floor:
				_end_low_move()
		Stance.ROLL:
			if _stance_time > 0.72:
				_end_low_move()


func _set_stance(s: Stance) -> void:
	stance = s
	_stance_time = 0.0
	a.set_capsule_height({Stance.STAND: Actor.HEIGHT, Stance.CROUCH: CROUCH_HEIGHT}.get(s, LOW_HEIGHT))


func force_crouch() -> void:
	_set_stance(Stance.CROUCH)


func has_headroom(height: float) -> bool:
	var need := height - a.capsule_height()
	return need <= 0.0 or not a.test_move(a.global_transform, Vector3.UP * need)


func _stand_up() -> void:
	if has_headroom(Actor.HEIGHT):
		_set_stance(Stance.STAND)
	elif has_headroom(CROUCH_HEIGHT):
		_set_stance(Stance.CROUCH)


func _start_slide() -> void:
	_slide_dir = Vector3(a.velocity.x, 0, a.velocity.z).normalized()
	var boost := minf(speed() + 1.4, 10.8)
	a.velocity.x = _slide_dir.x * boost
	a.velocity.z = _slide_dir.z * boost
	_set_stance(Stance.SLIDE)
	a.animator.play_action(&"Slide_Loop", 0.16)
	Fx.burst(&"dust", a.global_position, Vector3.UP, 0.35)
	Sfx.play_3d("deslize", a.global_position)
	Events.stunt.emit(a, &"slide", speed())


func start_roll() -> void:
	var dir := a.intent.move if a.intent.move.length() > 0.2 else a.forward()
	if speed() > 4.5 and dir.dot(a.velocity) < 0.0:
		dir = a.velocity                       # ninguém rola contra o próprio embalo
	_slide_dir = Vector3(dir.x, 0, dir.z).normalized()
	var v := clampf(speed(), 4.4, 6.5)
	a.velocity.x = _slide_dir.x * v
	a.velocity.z = _slide_dir.z * v
	_set_stance(Stance.ROLL)
	a.animator.play_action(&"Roll", 0.08, 1.35, 0.12)
	Sfx.play_3d("rolamento", a.global_position)
	Events.stunt.emit(a, &"roll", _fall_speed)


func _end_low_move() -> void:
	if has_headroom(Actor.HEIGHT):
		_set_stance(Stance.STAND)
	else:
		_set_stance(Stance.CROUCH if has_headroom(CROUCH_HEIGHT) else Stance.PRONE)


## Desequilíbrio: segue de pé, mas quase sem controle por um instante. Um
## segundo golpe durante o desequilíbrio derruba.
func stagger(dv: Vector3, time := 0.6) -> void:
	if _stagger_left > 0.0:
		a.go_ragdoll(dv * 0.6)
		return
	_stagger_left = time
	a.emotes.cancel()
	a.set_mode(Actor.Mode.STAGGER)
	if speed() > 2.0 and stance == Stance.STAND:
		style.stumble()
	a.animator.play_upper(&"Hit_Head" if dv.dot(a.forward()) > 0.0 else &"Hit_Chest")
	a.body_mod.kick(dv, Vector3.INF)


# --- Chão -----------------------------------------------------------------------

func _target_speed() -> float:
	var push := a.intent.move.length()
	if push < 0.08:
		return 0.0
	match stance:
		Stance.CROUCH:
			return SPEED_CROUCH * push * a.damage.leg_factor()
		Stance.PRONE:
			return SPEED_PRONE * push
	if a.hands.is_pushing():
		return 1.6 * push
	if a.carry.is_active():
		return SPEED_CARRY * push
	if a.intent.walk or push < 0.5:
		return maxf(SPEED_SLOW * push * 1.6, 0.6)
	if a.intent.sprint and not aiming and not a.hands.is_busy():
		return SPEED_SPRINT * a.damage.leg_factor()
	return SPEED_RUN * push * a.damage.leg_factor()


func _move_horizontal(delta: float, on_floor: bool) -> void:
	var h := Vector3(a.velocity.x, 0.0, a.velocity.z)
	if _stagger_left > 0.0:
		_stagger_left -= delta
		h = h.move_toward(a.intent.move * 1.5, 5.0 * delta)
		if _stagger_left <= 0.0 and a.mode == Actor.Mode.STAGGER:
			a.set_mode(Actor.Mode.CONTROLLED)
	elif stance == Stance.SLIDE:
		# Ladeira abaixo acelera; no plano o atrito vence.
		var slope := a.get_floor_normal() if on_floor else Vector3.UP
		var along := Vector3(slope.x, 0.0, slope.z)
		h += along * 16.0 * delta
		h = h.move_toward(Vector3.ZERO, 3.6 * delta)
		h = h.limit_length(13.0).rotated(Vector3.UP, clampf(_signed_angle(h, a.intent.move), -0.9, 0.9) * delta * 1.5)
	elif stance == Stance.ROLL:
		if on_floor and _ledge_ahead(0.35 + h.length_squared() / 60.0):
			h = h.move_toward(Vector3.ZERO, 34.0 * delta)     # rolar não joga ninguém do telhado
		else:
			h = h.move_toward(_slide_dir * 4.2, 3.0 * delta)
	elif on_floor:
		var want := a.intent.move.normalized() * _target_speed()
		var rate := ACCEL
		if want.length() < h.length() - 0.2:
			rate = BRAKE_FAST if h.length() > SPEED_RUN + 0.4 else BRAKE
		elif h.length() > SPEED_RUN:
			# A arrancada é forte; os últimos metros por segundo custam a chegar.
			rate = lerpf(ACCEL, 6.0, (h.length() - SPEED_RUN) / (SPEED_SPRINT - SPEED_RUN))
		rate *= _traction
		_skid(want.length() < 0.5 and h.length() > SPEED_RUN + 1.0)
		# Meia-volta correndo: planta o pé, derrapa e sai para o outro lado.
		if h.length() > 3.4 and want.length() > 3.0 and h.normalized().dot(want.normalized()) < -0.6:
			rate *= 1.5
			if not _turning:
				_turning = true
				style.turn_back()
				Fx.burst(&"dust", a.global_position, Vector3.UP, 0.25)
		elif want.length() < 0.5 or (h.length() > 1.0 and h.dot(want) > 0.0):
			_turning = false
		# Corrida rápida não dobra a esquina no ato: faz arco.
		if h.length() > 5.0 and want.length() > 0.1:
			rate *= 0.75
		h = h.move_toward(want, rate * delta)
	else:
		var want := a.intent.move * maxf(h.length(), 3.2)
		h = h.move_toward(want, AIR_ACCEL * delta) if a.intent.move.length() > 0.1 else h.move_toward(Vector3.ZERO, 0.6 * delta)
	a.velocity.x = h.x
	a.velocity.z = h.z


## Queda de mais de 1,5 m logo adiante, no sentido do rolamento.
func _ledge_ahead(reach: float) -> bool:
	var p := a.global_position + _slide_dir * (Actor.RADIUS + reach) + Vector3.UP * 0.3
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 1.8, Layers.SOLID, [a.get_rid()])
	return a.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Freada forte: o corpo joga o peso para trás e o pé levanta poeira.
func _skid(on: bool) -> void:
	if on and not _skidding:
		style.skid()
		Fx.burst(&"dust", a.global_position + a.forward() * 0.3, Vector3.UP, 0.3)
		Sfx.play_3d("deslize", a.global_position, 0.4)
	_skidding = on


func _can_jump() -> bool:
	return _stagger_left <= 0.0 and stance != Stance.PRONE and not a.hands.is_pushing() \
		and (stance == Stance.STAND or has_headroom(Actor.HEIGHT))


func _jump() -> void:
	a.intent.consume_jump()
	_coyote = 0.0
	if a.mode == Actor.Mode.EMOTE:
		a.emotes.cancel()
	var from_slide := stance == Stance.SLIDE
	if stance != Stance.STAND:
		_set_stance(Stance.STAND)
	a.velocity.y = JUMP_SPEED
	# Salto longo: a corrida vira distância.
	if speed() > 6.0:
		var dir := Vector3(a.velocity.x, 0, a.velocity.z).normalized()
		a.velocity += dir * (0.9 if from_slide else 0.4)
	leave_ground()
	Sfx.play_3d("pulo", a.global_position)


## Marca o começo de um voo (pulo, salto da parede, soltar da borda).
func leave_ground() -> void:
	air_time = 0.06
	_jump_origin = a.global_position
	_fall_speed = 0.0


func _fall(delta: float) -> void:
	air_time += delta
	var g := GRAVITY_UP if a.velocity.y > 0.0 and a.intent.jump_held else GRAVITY_DOWN
	a.velocity.y = maxf(a.velocity.y - g * delta, -TERMINAL)
	if a.intent.parkour_pressed and air_time > 0.1:
		flip.start(a)
	flip.step(a, delta)


## Devolve true se o pouso virou outra coisa (ragdoll).
func _land(fall_speed: float) -> bool:
	_fall_speed = fall_speed
	var flight := Vector2(a.global_position.x - _jump_origin.x, a.global_position.z - _jump_origin.z).length()
	var failed_flip := flip.finish(a)
	for i in a.get_slide_collision_count():
		var floor_body := a.get_slide_collision(i).get_collider() as Node
		if floor_body and floor_body.is_in_group(&"macio"):
			return false
	var hit := Impact.make(Impact.Kind.LANDING, a.global_position, fall_speed, fall_speed * 75.0, a)
	hit.material = StringName(surface)
	if fall_speed > 3.0:
		Events.impact.emit(hit)
	var h := Vector3(a.velocity.x, 0.0, a.velocity.z)
	if failed_flip and fall_speed > 2.0:
		a.velocity = h + Vector3.DOWN * fall_speed * 0.6
		a.go_ragdoll(h * 0.15 + a.forward() * 1.0)
		return true
	var rolls := _roll_armed > 0.0 or (a.intent.crouch_held and fall_speed > LAND_SOFT)
	# Com o analógico empurrado (até para trás, freando) o embalo vira rolamento mesmo sem apertar nada.
	if fall_speed > LAND_SOFT + 1.5 and fall_speed < LAND_AUTO_ROLL and h.length() > 4.5 and a.intent.move.length() > 0.3:
		rolls = true
	if fall_speed > (LAND_ROLL_MAX if rolls else LAND_HARD):
		a.velocity = h + Vector3.DOWN * fall_speed
		a.go_ragdoll(Vector3.ZERO, a.global_position + a.forward() * -0.3)
		return true
	if flight > 4.0:
		Events.stunt.emit(a, &"longjump", flight)
	if rolls and stance == Stance.STAND:
		start_roll()
	elif fall_speed > LAND_SOFT:
		a.velocity.x *= 0.25
		a.velocity.z *= 0.25
		style.land(fall_speed, false)
		_stance_time = 0.0
		_stagger_left = 0.35
		a.body_mod.dip(0.32)
	else:
		style.land(fall_speed, speed() > 1.0)
		a.body_mod.dip(clampf(fall_speed * 0.022, 0.0, 0.16))
	return false


## Degrau até STEP_HEIGHT: sobe o corpo e deixa o modelo alcançar suavemente.
func _step_up(delta: float, force: bool) -> void:
	var h := Vector3(a.velocity.x, 0.0, a.velocity.z)
	if h.length() < 0.3:
		return
	var motion := h.normalized() * maxf(h.length() * delta, 0.06)
	var hit := KinematicCollision3D.new()
	if not force and (not a.test_move(a.global_transform, motion, hit) or hit.get_normal().y > 0.65):
		return
	var up := a.global_transform.translated(Vector3.UP * STEP_HEIGHT)
	if a.test_move(a.global_transform, Vector3.UP * STEP_HEIGHT):
		return
	# Longe o bastante para o fundo redondo da cápsula assentar no degrau, não na quina.
	var ahead := h.normalized() * maxf(h.length() * delta, 0.2)
	if a.test_move(up, ahead):
		return
	if not a.test_move(up.translated(ahead), Vector3.DOWN * STEP_HEIGHT, hit) or hit.get_normal().y < 0.65:
		return
	var rise := STEP_HEIGHT - hit.get_travel().length()
	if rise > 0.02:
		a.global_position.y += rise + 0.004
		_step_smooth = clampf(_step_smooth + rise, 0.0, 0.5)


## Trombada na parede e empurrão em objetos. Devolve true se caiu.
func _hit_walls(before: Vector3) -> bool:
	var h := Vector3(before.x, 0.0, before.z)
	for i in a.get_slide_collision_count():
		var col := a.get_slide_collision(i)
		var n := col.get_normal()
		if n.y > 0.6:
			continue
		var into := -h.dot(Vector3(n.x, 0, n.z).normalized())
		var body := col.get_collider() as RigidBody3D
		if body and body == a.hands.body:
			continue
		if body and not body.freeze:
			var dir := Vector3(-n.x, 0.1, -n.z).normalized()
			var push := minf(maxf(into, 0.6) * body.mass, 130.0)
			body.apply_impulse(dir * push * 0.6, col.get_position() - body.global_position)
			if body.mass < 60.0:
				continue
		if into > WALL_CRASH and stance != Stance.SLIDE:
			var bounce := Vector3(n.x, 0, n.z).normalized() * into * 0.35 + Vector3.UP * 1.2
			a.velocity = Vector3(a.velocity.x, before.y, a.velocity.z)
			a.go_ragdoll(bounce, a.global_position + Vector3.UP * 0.5)
			var hit := Impact.make(Impact.Kind.BODY, col.get_position(), into, into * 75.0, a, col.get_collider() as Node3D)
			hit.tag = &"cabeca"
			Events.impact.emit(hit)
			return true
		if into > WALL_STAGGER and a.is_on_floor() and _stagger_left <= 0.0:
			a.velocity += n * into * 0.3
			stagger(n * into * 0.4, 0.45)
	return false


func _sample_surface(delta: float) -> void:
	_surface_tick -= 1
	if _surface_tick <= 0:
		_surface_tick = 8
		var from := a.global_position + Vector3.UP * 0.2
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.7, Layers.SOLID, [a.get_rid()])
		var r := a.get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty():
			surface = String((r.collider as Node).get_meta("surface", "concrete"))
			_traction = TRACTION.get(surface, 1.0)
	_foot_dist += speed() * delta
	var stride := 0.72 if speed() < 3.0 else (1.8 if speed() < 7.0 else 2.35)       # metade do ciclo da animação
	if _foot_dist > stride and stance != Stance.SLIDE and stance != Stance.ROLL:
		_foot_dist = 0.0
		var loud := clampf(speed() / SPEED_SPRINT, 0.15, 1.0) * (0.4 if stance == Stance.CROUCH else 1.0)
		Sfx.play_3d("passo_" + surface, a.global_position, loud)
	# Escorregão: curva brusca correndo no gelo.
	if _traction < 0.3 and speed() > 5.0 and a.intent.move.length() > 0.5 and a.intent.move.normalized().dot(a.velocity.normalized()) < 0.3:
		a.go_ragdoll(Vector3.UP * 1.5)


# --- Aparência ------------------------------------------------------------------

func _face(delta: float) -> void:
	var target := a.rotation.y
	var rate := 12.0
	if aiming:
		target = aim_yaw
		rate = 16.0
	elif stance in [Stance.SLIDE, Stance.ROLL]:
		if speed() > 0.5:
			target = atan2(-a.velocity.x, -a.velocity.z)
	elif a.is_on_floor():
		if _turning and a.intent.move.length() > 0.3:
			target = atan2(-a.intent.move.x, -a.intent.move.z)     # gira enquanto derrapa
			rate = 11.0
		elif a.intent.move.length() > 0.08 and speed() > 0.15:
			target = atan2(-a.velocity.x, -a.velocity.z)
			rate = lerpf(14.0, 8.0, speed() / SPEED_SPRINT)
	elif a.intent.move.length() > 0.3 and speed() > 1.0:
		target = atan2(-a.intent.move.x, -a.intent.move.z)
		rate = 3.0
	var diff := wrapf(target - a.rotation.y, -PI, PI)
	a.rotation.y += diff * minf(rate * delta, 1.0)
	var now := speed()
	a.body_mod.lean_turn(diff, now, (now - _last_speed) / maxf(delta, 0.001))
	_last_speed = now


func _animate(delta: float) -> void:
	_step_smooth = move_toward(_step_smooth, 0.0, maxf(_step_smooth * 11.0, 0.4) * delta)
	if not flip.active():
		a.model.position.y = -_step_smooth
	var anim := a.animator
	a.body_mod.flail = smoothstep(0.9, 1.6, air_time) if air_time > 0.0 else 0.0
	if a.mode == Actor.Mode.EMOTE:
		return
	if not a.is_on_floor():
		if air_time > 0.12 or a.velocity.y > 1.0:
			anim.set_state("air", 0.14)
			anim.set_air_tuck(1.0 if flip.active() else clampf(speed() / 14.0, 0.0, 0.5))
		return
	match stance:
		Stance.STAND:
			if not style.playing():
				anim.set_state("stand", 0.2)
		Stance.CROUCH:
			anim.set_state("crouch", 0.22)
		Stance.PRONE:
			var crawl := &"Prone_Crawl_Loop" if speed() > 0.1 else &"Prone_Idle_Loop"
			if anim.current_action() != crawl:
				anim.play_action(crawl, 0.25)
		_:
			return
	var v := a.velocity - a.get_platform_velocity()
	var flat := Vector3(v.x, 0.0, v.z)
	var ground_speed := flat.length()
	a.body_mod.warp_to(0.0)
	if aiming and ground_speed > 0.2:
		# Anda de lado: o quadril aponta para o movimento, o tronco para a mira.
		var ang := _signed_angle(a.forward(), flat)
		if absf(ang) > 1.92:
			ang = wrapf(ang + PI, -PI, PI)
			ground_speed = -ground_speed
		a.body_mod.warp_to(ang)
	anim.set_ground_speed(ground_speed, stance != Stance.STAND)


static func _signed_angle(from: Vector3, to: Vector3) -> float:
	if from.length_squared() < 0.0001 or to.length_squared() < 0.0001:
		return 0.0
	return from.signed_angle_to(to, Vector3.UP)
