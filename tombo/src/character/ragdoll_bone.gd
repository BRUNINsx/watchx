class_name RagdollBone
extends RigidBody3D
## Um osso físico. Mede o tranco que leva (variação de velocidade fora a
## gravidade) e avisa o Ragdoll.

var part: Dictionary
var bone_idx := -1
var region: StringName
var ragdoll: Node
var touching := false

var _prev_v := Vector3.ZERO
var _fresh := true


func _init() -> void:
	max_contacts_reported = 3
	can_sleep = true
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
