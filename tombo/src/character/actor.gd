class_name Actor
extends CharacterBody3D
## Personagem completo (fundação: só a interface).

signal mode_changed(mode: Mode)

enum Mode { CONTROLLED, EMOTE, PARKOUR, STAGGER, RAGDOLL, RECOVERING, SEATED }

var is_player := false
var mode: Mode = Mode.CONTROLLED
var vehicle: Vehicle


static func create() -> Actor:
	return Actor.new()


func teleport(xf: Transform3D) -> void:
	global_transform = xf


func apply_look(_look: Dictionary) -> void:
	pass


## Ponto que a câmera segue (quadril do ragdoll ou peito do personagem).
func focus_point() -> Vector3:
	return global_position + Vector3.UP * 1.2


func focus_velocity() -> Vector3:
	return velocity


func go_ragdoll(_velocity_add := Vector3.ZERO, _at := Vector3.INF, _min_time := 1.0) -> void:
	pass


func recover() -> void:
	pass


func play_emote(_id: String) -> void:
	pass


func stop_emote() -> void:
	pass


func enter_vehicle(_v: Vehicle, _seat := 0) -> void:
	pass


## `launch` != ZERO arremessa o ocupante como ragdoll com essa velocidade.
func exit_vehicle(_launch := Vector3.ZERO) -> void:
	pass


func sit_at(_xf: Transform3D) -> void:
	pass


func serialize() -> Dictionary:
	return {}


func apply_state(_state: Dictionary) -> void:
	pass
