extends SceneTree
## Folha de quadros de uma ação real do personagem (física + animação), numa
## sala de testes. Confere com os olhos o que o teste mede em números.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --fixed-fps 60 --audio-driver Dummy \
##     --script res://tools/action_sheet.gd -- --do=vault,climb,hang --out=/tmp/x.png [--every=6] [--cols=10]

const FWD := Vector3(0, 0, -1)

var gym: Node3D
var a: Variant
var cam: Camera3D
var view: SubViewport
var frames: Array[Image] = []
var CELL := Vector2i(192, 192)
var every := 6
var cols := 10
var side := Vector3(3.6, 1.3, -0.6)


func _initialize() -> void:
	var opt := {}
	for arg: String in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else ""
	every = int(opt.get("every", "6"))
	cols = int(opt.get("cols", "10"))
	CELL = Vector2i.ONE * int(opt.get("cell", "192"))
	view = SubViewport.new()
	view.size = CELL
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	# Só desenha o quadro que vai para a folha: o resto é simulação.
	root.disable_3d = true
	await process_frame
	view.world_3d = root.find_world_3d()
	var names := String(opt.do).split(",")
	var sheet := Image.create(cols * CELL.x, names.size() * CELL.y, false, Image.FORMAT_RGB8)
	for r in names.size():
		frames.clear()
		await _stage()
		await call("do_" + names[r])
		for c in mini(cols, frames.size()):
			sheet.blit_rect(frames[c], Rect2i(Vector2i.ZERO, CELL), Vector2i(c * CELL.x, r * CELL.y))
		gym.queue_free()
		cam.queue_free()
		await process_frame
	sheet.save_png(opt.out)
	quit()


func _stage() -> void:
	side = Vector3(3.6, 1.3, -0.6)
	gym = (load("res://tests/gym.gd") as GDScript).new()
	root.add_child(gym)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("56718f")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.35
	gym.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 60, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.7
	gym.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 45
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(cam)
	cam.make_current()
	a = gym.actor(Vector3(0, 0.02, 0))
	a.is_player = true      # liga o detalhe procedural (mãos, pés, balanço)
	await _wait(0.3)


func _wait(t: float) -> void:
	for i in int(t * 60):
		await physics_frame


func _film(count := 0) -> void:
	for n in (count if count > 0 else cols):
		var at: Vector3 = a.ragdoll.center() if a.mode == 4 else a.global_position + Vector3.UP * 0.9
		cam.global_position = at + side
		cam.look_at(at)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		frames.append(img)
		for i in every:
			await physics_frame


func _dash_to(z: float) -> void:
	a.intent.move = FWD
	a.intent.sprint = true
	while a.global_position.z > z:
		await physics_frame


func _jump() -> void:
	a.intent.jump_held = true
	a.intent.press_jump()


func do_walk() -> void:
	a.intent.move = FWD
	a.intent.walk = true
	await _wait(0.6)
	await _film()


func do_run() -> void:
	a.intent.move = FWD
	await _wait(0.6)
	await _film()


func do_sprint() -> void:
	await _dash_to(-3)
	await _film()


func do_stop() -> void:
	await _dash_to(-6)
	a.intent.move = Vector3.ZERO
	await _film()


func do_turn() -> void:
	await _dash_to(-6)
	a.intent.move = -FWD
	await _film()


func do_start() -> void:
	await _wait(0.5)
	a.intent.move = FWD
	a.intent.sprint = true
	await _film()


func do_drop() -> void:
	gym.block(Vector3(0, 1.0, 1.5), Vector3(4, 2.0, 4))
	a.teleport(Transform3D(Basis(), Vector3(0, 2.05, 0.0)))
	await _wait(0.4)
	a.intent.move = FWD * 0.5
	while a.is_on_floor():
		await physics_frame
	a.intent.move = Vector3.ZERO
	await _wait(0.45)
	await _film()


func do_idle() -> void:
	a.locomotion.style._idle = 0.1
	await _wait(0.4)
	await _film()


func do_panting() -> void:
	a.body_mod.effort = 1.0
	await _film()


func do_vault() -> void:
	gym.block(Vector3(0, 0.5, -6), Vector3(4, 1.0, 0.4))
	await _dash_to(-4.4)
	_jump()
	await _film()


func do_climb() -> void:
	gym.block(Vector3(0, 0.7, -8), Vector3(4, 1.4, 4))
	await _dash_to(-4.8)
	_jump()
	await _film()


func do_hang() -> void:
	gym.block(Vector3(0, 1.1, -3.4), Vector3(6, 2.2, 2))
	a.teleport(Transform3D(Basis(), Vector3(0, 0.02, -1.6)))
	a.intent.move = FWD
	_jump()
	await _film(3)
	a.intent.move = Vector3.RIGHT
	await _film(3)
	a.intent.move = FWD
	await _film(cols - 6)


func do_wallclimb() -> void:
	gym.block(Vector3(0, 1.6, -8), Vector3(4, 3.2, 4))
	await _dash_to(-4.8)
	_jump()
	await _film()


func do_wallrun() -> void:
	gym.block(Vector3(-0.95, 3, -10), Vector3(1, 6, 24))
	side = Vector3(2.6, 1.0, -3.2)
	await _dash_to(-3)
	_jump()
	a.intent.parkour_held = true
	await _film()


func do_slide() -> void:
	await _dash_to(-4)
	a.intent.crouch_pressed = true
	a.intent.crouch_held = true
	await _film()


func do_roll() -> void:
	a.intent.move = FWD
	await _wait(0.6)
	a.intent.crouch_pressed = true
	await _film()


func do_flip() -> void:
	await _dash_to(-3)
	_jump()
	await _wait(0.12)
	a.intent.parkour_pressed = true
	await _film()


func do_prone() -> void:
	a.intent.crouch_pressed = true
	await _wait(0.3)
	await _film(1)
	a.intent.prone_pressed = true
	await _film(3)
	a.intent.move = FWD
	await _film(cols - 4)


func do_wall_hit() -> void:
	gym.block(Vector3(0, 1.5, -8), Vector3(4, 3, 1))
	await _dash_to(-6.6)
	await _film()


func do_car() -> void:
	var car: RigidBody3D = gym.crate(Vector3(0, 0.75, 9), Vector3(1.8, 1.2, 4.0), 1100.0, 0.02)
	car.linear_velocity = Vector3(0, 0, -14)
	side = Vector3(5.5, 1.6, 0)
	while a.mode != 4 and car.global_position.z > -8.0:
		await physics_frame
	await _film()


## Carro explode entre outro carro e uma pessoa; câmera parada e longe.
func do_blast() -> void:
	var cars: Array = []
	for x: float in [0.0, 4.0]:
		var v: Variant = (load("res://src/vehicles/vehicle.gd") as GDScript).call("create", "compacto", {})
		gym.add_child(v)
		v.teleport(Transform3D(Basis(), Vector3(x, 0.3, -8)))
		cars.append(v)
	a.teleport(Transform3D(Basis(), Vector3(-4, 0.05, -7)))
	await _wait(0.6)
	cars[0].explode()
	for n in cols:
		cam.global_position = Vector3(3, 5, 16)
		cam.look_at(Vector3(3, 4, -8))
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		frames.append(img)
		for i in every:
			await physics_frame


func do_fall() -> void:
	gym.block(Vector3(0, 2.5, 0), Vector3(3, 5, 3))
	a.teleport(Transform3D(Basis(), Vector3(0, 5.02, 0.6)))
	a.intent.move = FWD
	await _wait(0.5)
	await _film()


func do_getup() -> void:
	a.go_ragdoll(Vector3(0, 1.5, 3))
	await _wait(2.2)
	await _film(1)
	a.recover()
	await _film(cols - 1)


func do_getup_front() -> void:
	a.go_ragdoll(Vector3(0, 1.5, -4), a.global_position + Vector3.UP * 1.6)
	await _wait(2.2)
	await _film(1)
	a.recover()
	await _film(cols - 1)


func do_carry() -> void:
	gym.crate(Vector3(0, 0.25, -0.75), Vector3(0.45, 0.45, 0.45), 8.0)
	await _wait(0.2)
	a.intent.grab_pressed = true
	await _film(3)
	a.intent.move = FWD
	await _film(4)
	a.intent.interact_pressed = true
	await _film(cols - 7)


func do_push() -> void:
	gym.crate(Vector3(0, 0.6, -1.2), Vector3(1.2, 1.2, 1.2), 120.0)
	await _wait(0.2)
	a.intent.grab_pressed = true
	await _wait(0.3)
	a.intent.move = FWD
	await _film()


func do_ladder() -> void:
	gym.block(Vector3(0, 2, -3), Vector3(4, 4, 3))
	var l: Node3D = (load("res://tests/fake_ladder.gd") as GDScript).new()
	gym.add_child(l)
	l.global_position = Vector3(0, 0, -1.4)
	a.teleport(Transform3D(Basis(), Vector3(0, 0.02, -1.0)))
	a.parkour.start_ladder(l)
	a.intent.move = FWD
	await _film()


func do_stagger() -> void:
	a.shove(Vector3(0, 0, 2.8))
	await _film()


func do_strafe() -> void:
	a.locomotion.aiming = true
	a.locomotion.aim_yaw = 0.0
	a.intent.move = Vector3(1, 0, -0.6).normalized()
	await _wait(0.5)
	await _film()


# --- Tombos: empurrão de frente, de costas e de lado; quedas de altura; dor ----------

func _pushed(dv: Vector3) -> void:
	side = Vector3(3.9, 0.7, 0.0) if absf(dv.x) < 0.5 else Vector3(0, 0.7, -3.9)
	a.go_ragdoll(dv, a.global_position + Vector3.UP * 1.3)
	await _film()


func do_push_soft() -> void:
	await _pushed(FWD * 2.2)


func do_push_back() -> void:
	await _pushed(FWD * -2.4)


func do_push_side() -> void:
	await _pushed(Vector3.RIGHT * 2.2)


func do_push_hard() -> void:
	await _pushed(FWD * 4.2)


func do_push_hard_back() -> void:
	await _pushed(FWD * -4.2)


func do_launched() -> void:
	side = Vector3(5.0, 0.8, 0.0)
	a.go_ragdoll(FWD * 5.0 + Vector3.UP * 8.0, a.global_position + Vector3.UP * 0.6)
	await _film()


## Tombo com dor, levantar e sair mancando.
func do_sore() -> void:
	side = Vector3(2.4, 0.7, -2.4)
	a.go_ragdoll(FWD * 3.0 + Vector3.UP * 3.5, a.global_position + Vector3.UP * 0.4)
	await _wait(1.5)
	a.ragdoll.reflex.hurt(&"pernas_e", 9.0)
	await _film(3)
	a.recover()
	await _wait(1.5)
	a.intent.move = FWD * 0.7
	await _film(cols - 3)


func do_sore_head() -> void:
	side = Vector3(1.6, 0.6, -2.6)
	a.go_ragdoll(FWD * -3.0 + Vector3.UP * 3.0, a.global_position + Vector3.UP * 1.6)
	await _wait(1.6)
	a.ragdoll.reflex.hurt(&"cabeca", 11.0)
	await _film(5)
	a.recover()
	await _wait(1.7)
	await _film(cols - 5)


## O jogador empurra alguém.
func do_shove() -> void:
	side = Vector3(4.2, 0.6, -0.4)
	var b: Variant = gym.actor(Vector3(0, 0.02, -1.0), PI)
	b.apply_look({"top": "camiseta", "top_color": "#e5402f", "hair": "cabelo_comprido"})
	await _wait(0.3)
	a.intent.grab_pressed = true
	await _film()
