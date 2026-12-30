class_name PistolFx
extends Node3D
## A pistola na mão de quem joga, com clarão e risco da bala. Não decide nada.

const MODEL := preload("res://assets/props/pistola.glb")
const FLASH := 0.05
const TRACER := 0.07
const KICK := 0.28             # quanto o cano sobe (rad)

var _game: Gameplay
var _gun: Node3D
var _skel: Skeleton3D
var _tracer := MeshInstance3D.new()
var _flash := OmniLight3D.new()
var _aim := Vector3.FORWARD
var _aiming := 0.0
var _age := 9.0


static func create(game: Gameplay) -> PistolFx:
	var fx := PistolFx.new()
	fx._game = game
	fx._gun = MODEL.instantiate()
	fx.add_child(fx._gun)
	var line := BoxMesh.new()
	line.size = Vector3(0.018, 0.018, 1.0)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.86, 0.45)
	line.material = glow
	fx._tracer.mesh = line
	fx._tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx._tracer.visible = false
	fx.add_child(fx._tracer)
	fx._flash.light_color = Color(1.0, 0.75, 0.4)
	fx._flash.omni_range = 6.0
	fx._flash.visible = false
	fx.add_child(fx._flash)
	fx.top_level = true
	return fx


## Mantém o cano nesta direção por um instante.
func aim(dir: Vector3) -> void:
	_aim = dir
	_aiming = 0.1


func fire(to: Vector3, from: Vector3) -> void:
	_age = 0.0
	var way := to - from
	if way.length() > 0.5:
		_tracer.global_transform = Transform3D(_facing(way).scaled_local(Vector3(1, 1, way.length())), (from + to) * 0.5)
	_flash.global_position = from
	Fx.burst(&"sparks", from, _aim, 0.35)


func _process(delta: float) -> void:
	_age += delta
	_aiming -= delta
	_tracer.visible = _age < TRACER
	_flash.visible = _age < FLASH
	var who := _game.control_target as Actor
	_gun.visible = who != null and who.mode == Actor.Mode.CONTROLLED
	var skel := who.skeleton if _gun.visible else null
	if skel == _skel:
		return
	if is_instance_valid(_skel):
		_skel.skeleton_updated.disconnect(_follow_hand)
	_skel = skel
	if _skel:
		_skel.skeleton_updated.connect(_follow_hand)


## Roda depois de a animação e as correções moverem o braço: a arma não atrasa.
func _follow_hand() -> void:
	var xf := _skel.get_global_transform_interpolated()
	var hand := xf * _skel.get_bone_global_pose(_skel.find_bone("hand_r")).origin
	var arm := xf * _skel.get_bone_global_pose(_skel.find_bone("lowerarm_r")).origin
	var along := (hand - arm).normalized()
	var grip := _facing(_aim if _aiming > 0.0 else along)
	grip = grip * Basis(Vector3.RIGHT, KICK * (1.0 - smoothstep(0.0, 0.16, _age)))
	_gun.global_transform = Transform3D(grip, hand + along * 0.075)


static func _facing(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.BACK)
