class_name Prop
extends RigidBody3D
## Objeto dinâmico do mundo. Origem = centro da base. Toma dano por energia (J),
## quebra em cacos, avisa a batida por `Events.impact` e volta ao estado inicial.

signal broken(prop: Prop)
## Pancada acima do mínimo do objeto (a porta usa para arrombar).
signal damaged(energy: float, pos: Vector3, dir: Vector3)

const MIN_IMPACT_SPEED := 1.5
const IMPACT_COOLDOWN_MS := 80
const SCALE_MIN := 0.25
const SCALE_MAX := 4.0

## Corpos acordados agora (id de instância -> Prop). O mapa usa para o orçamento.
static var awake: Dictionary = {}
## Todos os que estão na árvore (o mapa ajusta as sombras aos poucos).
static var live: Array[Prop] = []

var prop_id := ""
var def: Dictionary = {}
## 0..1. O quanto falta para quebrar; objeto sem "health" nos dados nunca perde.
var health := 1.0
var scale_factor := 1.0
var is_broken := false
## Peça do mapa: ao quebrar só some, para `restore()` trazer de volta.
var keep_on_break := false
## Nó visual (escala junto com `set_scale_factor`).
var visual: Node3D
## Parte móvel dos objetos da categoria "mecanismos"; null nos demais.
var mechanism: PropMechanism

var _base_mass := 1.0
var _initial: Dictionary = {}
var _rest_up := Vector3.UP
var _next_report := 0
var _hit_until := 0
var _hit_energy := 0.0
var _was_asleep := false
var _casts := true
var _meshes: Array[MeshInstance3D] = []
var _extent := 0.0


func setup(id: String) -> void:
	prop_id = id
	name = id
	def = Catalog.get_def("props", id)
	_base_mass = maxf(float(def.get("mass", 10.0)), 0.1)
	mass = _base_mass
	collision_layer = Layers.PROPS
	collision_mask = Layers.MASK_PROP
	max_contacts_reported = 4
	can_sleep = true
	PropFactory.dress(self)


func _ready() -> void:
	sleeping_state_changed.connect(_track_awake)
	_track_awake()
	live.append(self)


func _exit_tree() -> void:
	awake.erase(get_instance_id())
	live.erase(self)


## Longe da câmera a sombra vira custo sem ninguém ver.
func update_shadow(eye: Vector3) -> void:
	if _meshes.is_empty():
		for node: Node in find_children("*", "MeshInstance3D", true, false):
			_meshes.append(node as MeshInstance3D)
			_extent = maxf(_extent, (node as MeshInstance3D).get_aabb().get_longest_axis_size())
	var reach := Quality.shadow_range(_extent * scale_factor)
	# Quem já projeta só perde um pouco além do limite: não pisca na divisa.
	if _casts:
		reach *= 1.1
	var on := global_position.distance_squared_to(eye) < reach * reach
	if on == _casts:
		return
	_casts = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _meshes:
		if is_instance_valid(m):
			m.cast_shadow = mode


func _track_awake() -> void:
	_was_asleep = sleeping
	if sleeping or freeze or is_broken:
		awake.erase(get_instance_id())
	else:
		awake[get_instance_id()] = self


# --- Movimento e estado --------------------------------------------------------

func teleport(xf: Transform3D) -> void:
	global_transform = xf.orthonormalized()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	if mechanism:
		mechanism.settle()
	reset_physics_interpolation()


## Guarda o estado atual como o inicial (o mapa chama ao montar).
func remember() -> void:
	_initial = serialize()
	_rest_up = global_basis.y


func restore() -> void:
	if _initial.is_empty():
		return
	_set_broken(false)
	apply_state(_initial)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if mechanism:
		mechanism.reset()


## Caiu? Vale para pinos, postes e placas: inclinou mais de 45° ou quebrou.
func is_toppled() -> bool:
	return is_broken or global_basis.y.dot(_rest_up) < 0.707


func set_scale_factor(s: float) -> void:
	s = clampf(s, SCALE_MIN, SCALE_MAX)
	if is_equal_approx(s, scale_factor):
		return
	scale_factor = s
	mass = _base_mass * s * s * s
	if visual:
		visual.scale = Vector3.ONE * s
	PropFactory.apply_shapes(self)
	if mechanism:
		mechanism.scale = Vector3.ONE * s
		mechanism.settle()
	sleeping = false


func serialize() -> Dictionary:
	var xf := global_transform if is_inside_tree() else transform
	var q := xf.basis.orthonormalized().get_rotation_quaternion()
	var out := {
		"id": prop_id, "pos": [xf.origin.x, xf.origin.y, xf.origin.z], "rot": [q.x, q.y, q.z, q.w],
		"scale": scale_factor, "health": health, "frozen": freeze,
	}
	if mechanism:
		out["mech"] = mechanism.serialize()
	return out


func apply_state(state: Dictionary) -> void:
	set_scale_factor(float(state.get("scale", 1.0)))
	health = clampf(float(state.get("health", 1.0)), 0.0, 1.0)
	freeze = bool(state.get("frozen", false))
	var p: Array = state.get("pos", [0, 0, 0])
	var r: Array = state.get("rot", [0, 0, 0, 1])
	var q := Quaternion(r[0], r[1], r[2], r[3]).normalized()
	var xf := Transform3D(Basis(q), Vector3(p[0], p[1], p[2]))
	if is_inside_tree():
		teleport(xf)
	else:
		transform = xf
	if mechanism and state.has("mech"):
		mechanism.apply_state(state.mech)
	_track_awake()


# --- Dano ------------------------------------------------------------------------

## Energia para quebrar, em joules, já com a escala. 0 = indestrutível.
func toughness() -> float:
	return float(def.get("health", 0.0)) * scale_factor * scale_factor


## `energy` em joules na região do golpe. Veículo e objeto podem relatar a mesma
## batida: dentro de 80 ms só conta o que passar da maior já recebida.
func take_hit(energy: float, pos: Vector3, dir: Vector3) -> void:
	if is_broken:
		return
	var now := Time.get_ticks_msec()
	var extra := energy
	if now < _hit_until:
		extra = maxf(energy - _hit_energy, 0.0)
		_hit_energy = maxf(_hit_energy, energy)
	else:
		_hit_until = now + IMPACT_COOLDOWN_MS
		_hit_energy = energy
	var tough := toughness()
	if tough <= 0.0 or extra <= 0.0 or energy < tough * float(def.get("min_hit", 0.2)):
		return
	damaged.emit(energy, pos, dir)
	health -= extra / tough
	if health <= 0.0:
		break_apart(pos, dir, energy)


## Quebra já, com cacos. `energy` só dá força aos cacos.
func break_apart(pos := Vector3.INF, dir := Vector3.UP, energy := 0.0) -> void:
	if is_broken:
		return
	is_broken = true
	health = 0.0
	# Pode vir de dentro do passo de física, onde não se mexe em corpos.
	_finish_break.call_deferred(global_position if pos == Vector3.INF else pos, dir, energy)


func _finish_break(pos: Vector3, dir: Vector3, energy: float) -> void:
	if not is_inside_tree():
		return
	var speed := sqrt(2.0 * maxf(energy, 1.0) / mass)
	var info := Impact.make(Impact.Kind.PROP_BREAK, pos, speed, mass * speed, self)
	info.material = StringName(def.get("material", "concrete"))
	if info.material == &"glass":
		info.kind = Impact.Kind.GLASS
	info.tag = StringName(prop_id)
	info.normal = -dir
	Events.impact.emit(info)
	DebrisPool.of(self).shatter(self, dir * clampf(speed * 0.35, 0.5, 9.0))
	if def.has("explosion"):
		Explosion.blast(self, global_position + global_basis.y * 0.45, float(def.explosion), self)
	_set_broken(true)
	broken.emit(self)
	if not keep_on_break:
		queue_free()


func _set_broken(value: bool) -> void:
	is_broken = value
	visible = not value
	freeze = value
	collision_layer = 0 if value else Layers.PROPS
	collision_mask = 0 if value else Layers.MASK_PROP
	for child: Node in get_children():
		if child is Interactable:
			(child as Interactable).enabled = not value
	if mechanism:
		mechanism.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	_track_awake()


# --- Contatos --------------------------------------------------------------------

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _was_asleep:
		_was_asleep = false
		_on_woken(state)
	var worst := MIN_IMPACT_SPEED
	var at := -1
	for i in state.get_contact_count():
		var rel := state.get_contact_local_velocity_at_position(i) - state.get_contact_collider_velocity_at_position(i)
		var speed := absf(rel.dot(state.get_contact_local_normal(i)))
		if speed > worst:
			worst = speed
			at = i
	if at >= 0:
		var pos := state.get_contact_local_position(at)
		_on_contact(worst, pos, state.get_contact_local_normal(at), state.get_contact_collider_object(at))


## A física não relata o contato que acorda o corpo. A velocidade que ele ganhou
## diz quanta energia levou (o outro lado costuma ser mais pesado, daí o 1.5).
func _on_woken(state: PhysicsDirectBodyState3D) -> void:
	var gained := state.linear_velocity.length()
	if gained > 0.6:
		var dir := state.linear_velocity / gained
		take_hit.call_deferred(0.75 * mass * gained * gained, state.transform * state.center_of_mass_local, dir)


func _on_contact(speed: float, pos: Vector3, normal: Vector3, collider: Object) -> void:
	if is_broken:
		return
	var other := collider as PhysicsBody3D
	var other_mass := INF
	if other is RigidBody3D and not (other as RigidBody3D).freeze:
		other_mass = (other as RigidBody3D).mass
	elif other is PhysicalBone3D:
		other_mass = (other as PhysicalBone3D).mass * 4.0  # o resto do corpo empurra junto
	var reduced := mass if other_mass == INF else mass * other_mass / (mass + other_mass)
	var energy := 0.5 * reduced * speed * speed
	take_hit.call_deferred(energy, pos, normal)
	var other_prop := other as Prop
	# O outro pode estar dormindo ou congelado e não perceber: quem bate avisa.
	if other_prop:
		other_prop.take_hit.call_deferred(energy, pos, -normal)
	var now := Time.get_ticks_msec()
	if now < _next_report or (other_prop and other_prop.mass > mass):
		return  # entre dois objetos, só o mais pesado relata
	_next_report = now + IMPACT_COOLDOWN_MS
	var info := Impact.make(Impact.Kind.PROP, pos, speed, reduced * speed, self, other)
	info.normal = normal
	info.material = StringName(def.get("material", "concrete"))
	info.tag = StringName(prop_id)
	Events.impact.emit.call_deferred(info)
