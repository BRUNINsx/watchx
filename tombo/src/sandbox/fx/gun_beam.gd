class_name GunBeam
extends Node3D
## Feixe da Mão física: sai da mão na direção da mira e curva até o objeto. A
## curva mostra a inércia de quem está sendo puxado.

var _tube: CurveTube
var _gun: PhysicsGun
var _game: Gameplay


func setup(gun: PhysicsGun, game: Gameplay) -> void:
	_gun = gun
	_game = game
	_tube = CurveTube.create(UiKit.CYAN, 0.032, 1.6)
	_tube.visible = false
	add_child(_tube)


func _process(_delta: float) -> void:
	var on := _gun.is_holding()
	_tube.visible = on
	if not on:
		return
	var cam := _game.camera.camera.global_transform
	var from := _hand(cam)
	var to := _gun.grab_point_interpolated()
	var reach := from.distance_to(to)
	_tube.set_curve(from, from + -cam.basis.z * reach * 0.6, to)


## Mão direita do personagem; voando, um ponto embaixo da tela.
func _hand(cam: Transform3D) -> Vector3:
	var who := _game.control_target
	if is_instance_valid(who) and who is Actor:
		if who.has_method("hand_position"):
			return who.call("hand_position")
		return (who as Actor).get_global_transform_interpolated() * Vector3(0.32, 1.15, -0.35)
	return cam * Vector3(0.35, -0.3, -0.8)
