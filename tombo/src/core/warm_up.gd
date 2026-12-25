class_name WarmUp
extends RefCounted
## Primeira vez que um efeito aparece, o aparelho compila shader e cria emissor:
## engasgo bem na hora da batida. Aqui tudo aparece uma vez atrás da tela de
## carregamento. Uma vez por preset (o formato de desenho muda com ele).

const FRAMES := 3
## Materiais que não estão na tela quando a partida abre.
const SHADERS: Array[String] = [
	"res://src/vehicles/vehicle_body.gdshader",
	"res://src/vehicles/vehicle_glass.gdshader",
	"res://src/sandbox/fx/outline.gdshader",
	"res://src/sandbox/fx/curve_tube.gdshader",
]

static var _done := ""


## Chamar com a partida pronta e a tela coberta.
static func run(game: Gameplay) -> void:
	var cam := game.get_viewport().get_camera_3d()
	if cam == null or _done == Quality.preset:
		return
	_done = Quality.preset
	var at := cam.global_position - cam.global_basis.z * 3.0
	for kind: StringName in FxLibrary.KINDS:
		Fx.burst(kind, at)
	var stage := Node3D.new()
	game.add_child(stage)
	stage.global_position = at
	for kind: StringName in FxLibrary.STREAMS:
		Fx.attach(kind, stage)
	for path in SHADERS:
		var mat := ShaderMaterial.new()
		mat.shader = load(path)
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		box.scale = Vector3.ONE * 0.2
		box.material_override = mat
		stage.add_child(box)
	for i in FRAMES:
		await game.get_tree().process_frame
	if is_instance_valid(stage):
		stage.queue_free()
	Fx.clear()
