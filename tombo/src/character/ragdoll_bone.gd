class_name RagdollBone
extends RigidBody3D
## Um osso físico. Mede o tranco que leva (variação de velocidade fora a
## gravidade) e avisa o Ragdoll.

## Corpo prensado entre o carro e a parede: as juntas acumulam erro e devolvem
## centenas de m/s. Nada no jogo joga gente mais rápido que isto.
const MAX_SPEED := 42.0
const MAX_SPIN := 40.0

var part: Dictionary
var bone_idx := -1
## Onde o osso estava quando a junta foi montada.
var bind := Transform3D.IDENTITY
var region: StringName
var ragdoll: Node
var touching := false

var _prev_v := Vector3.ZERO
var _fresh := true


func _init() -> void:
	max_contacts_reported = 3
	can_sleep = true
	# Mão e pé andam 0,4 m por passo num arremesso: sem isto atravessam cerca e tapume,
	# e a junta esticada devolve uma explosão.
	continuous_cd = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	var mat := PhysicsMaterial.new()
	mat.friction = 0.75
	mat.bounce = 0.08
	physics_material_override = mat
	angular_damp = 0.6
	linear_damp = 0.03


func wake(v: Vector3) -> void:
	_prev_v = v
	_fresh = true


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if state.linear_velocity.length_squared() > MAX_SPEED * MAX_SPEED:
		state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED)
	if state.angular_velocity.length_squared() > MAX_SPIN * MAX_SPIN:
		state.angular_velocity = state.angular_velocity.limit_length(MAX_SPIN)
	var v := state.linear_velocity
	var count := state.get_contact_count()
	touching = count > 0
	if touching and not _fresh:
		var dv := (v - _prev_v) - state.total_gravity * state.step
		var hard := dv.length()
		if hard > 1.6:
			var other := state.get_contact_collider_object(0)
			if not (other is RagdollBone and (other as RagdollBone).ragdoll == ragdoll):
				ragdoll.call("on_bone_hit", self, dv, state.get_contact_collider_position(0),
					state.get_contact_local_normal(0), other)
	_fresh = false
	_prev_v = v
