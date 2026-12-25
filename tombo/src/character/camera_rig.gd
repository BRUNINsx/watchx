class_name CameraRig
extends Node3D
## Câmera de terceira pessoa (fundação; o Character System completa).

var camera: Camera3D
var target: Node3D
## O Sandbox liga para voar com a câmera sem personagem.
var free_fly := false


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 65.0
	camera.position = Vector3(0, 4, 9)
	camera.rotation_degrees.x = -12.0
	add_child(camera)
	camera.make_current()


func set_target(t: Node3D) -> void:
	target = t


func next_view() -> void:
	pass


func _process(_delta: float) -> void:
	Controls.consume_look()
	if is_instance_valid(target):
		global_position = target.global_position
