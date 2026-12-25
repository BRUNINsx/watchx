extends Actor
## Personagem de teste: cinco ossos com juntas de pino, ligados só no ragdoll.

const BONES := {"Cabeca": [1.6, 5.0], "Peito": [1.25, 28.0], "Quadril": [0.9, 20.0], "Mao": [1.25, 1.0], "Perna": [0.4, 16.0]}

var emote := ""
var min_time := 0.0
var _capsule := CollisionShape3D.new()
var _bones: Array[RigidBody3D] = []


func _ready() -> void:
	collision_layer = Layers.CHARACTER
	collision_mask = Layers.MASK_CHARACTER
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	_capsule.shape = cap
	_capsule.position.y = 0.9
	add_child(_capsule)
	var mesh := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.8
	mesh.mesh = cm
	mesh.position.y = 0.9
	add_child(mesh)
	for n: String in BONES:
		var b := RigidBody3D.new()
		b.name = n
		b.mass = BONES[n][1]
		b.top_level = true
		var c := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.13
		c.shape = s
		b.add_child(c)
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0
		add_child(b)
		_bones.append(b)


func _physics_process(delta: float) -> void:
	if mode == Mode.RAGDOLL:
		min_time -= delta
		if min_time <= 0.0:
			recover()
	else:
		velocity += get_gravity() * delta
		move_and_slide()


func focus_point() -> Vector3:
	return _bones[2].global_position if mode == Mode.RAGDOLL else super.focus_point()


func go_ragdoll(dv := Vector3.ZERO, _at := Vector3.INF, time := 1.0) -> void:
	min_time = time
	if mode != Mode.RAGDOLL:
		mode = Mode.RAGDOLL
		_capsule.disabled = true
		for b: RigidBody3D in _bones:
			b.global_transform = global_transform.translated_local(Vector3(0.35 if b.name == "Mao" else 0.0, BONES[String(b.name)][0], 0))
			b.collision_layer = Layers.RAGDOLL
			b.collision_mask = Layers.MASK_RAGDOLL
			b.freeze = false
		for pair: Array in [[0, 1], [1, 2], [1, 3], [2, 4]]:
			var j := PinJoint3D.new()
			j.name = "Junta%d%d" % pair
			j.top_level = true
			add_child(j)
			j.global_position = (_bones[pair[0]].global_position + _bones[pair[1]].global_position) * 0.5
			j.node_a = _bones[pair[0]].get_path()
			j.node_b = _bones[pair[1]].get_path()
	for b: RigidBody3D in _bones:
		b.linear_velocity += dv


func recover() -> void:
	if mode != Mode.RAGDOLL:
		return
	for n: Node in find_children("Junta*", "Joint3D", false, false):
		n.free()
	global_position = Vector3(focus_point().x, maxf(focus_point().y - 0.9, 0.0), focus_point().z)
	for b: RigidBody3D in _bones:
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0
	_capsule.disabled = false
	mode = Mode.CONTROLLED


func play_emote(id: String) -> void:
	emote = id


func stop_emote() -> void:
	emote = ""


func enter_vehicle(v: Vehicle, _seat := 0) -> void:
	vehicle = v
	mode = Mode.SEATED
	v.set_driver(self)
	if is_player:
		Game.gameplay.set_control_target(v)


func exit_vehicle(_launch := Vector3.ZERO) -> void:
	var v := vehicle
	vehicle = null
	mode = Mode.CONTROLLED
	if v:
		v.set_driver(null)
		teleport(v.exit_transform())
	if is_player:
		Game.gameplay.set_control_target(self)
