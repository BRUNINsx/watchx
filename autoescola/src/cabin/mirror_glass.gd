class_name MirrorGlass
extends MeshInstance3D
## Espelho com reflexo de verdade: uma câmera no lugar do olho refletido enxerga
## através da moldura. Girar o espelho ou mexer no banco muda a imagem, como no
## carro. Quem decide a hora de redesenhar é a Cabin.

const CONVEX := 1.55               ## Os externos são convexos: mostram mais, menor.
const FAR := 160.0

var id := ""
var view := SubViewport.new()
var cam := Camera3D.new()
var _size := Vector2(0.2, 0.1)
var _shader: ShaderMaterial
var _drawn := false


func setup(face_id: String, size: Vector2, round_m: float, main: Viewport) -> void:
	id = face_id
	name = "Glass_" + id
	_size = size
	mesh = _rounded(size, minf(round_m, minf(size.x, size.y) * 0.49))
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	_shader = ShaderMaterial.new()
	_shader.shader = preload("res://src/cabin/mirror_glass.gdshader")
	material_override = _shader
	view.world_3d = main.find_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size = 0
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.handle_input_locally = false
	view.gui_disable_input = true
	add_child(view)
	cam.far = FAR
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(cam)
	set_pixels(256)
	_shader.set_shader_parameter("view", view.get_texture())


func set_pixels(wide: int) -> void:
	view.size = Vector2i(wide, maxi(int(wide * _size.y / _size.x), 32))


## O que este espelho enxerga. `full` = tudo como na vista (ajuste do espelho e níveis
## altos); senão o de fora vê o próprio veículo em malha leve e a rua sem sombra.
func set_sight(full: bool) -> void:
	var common := Layers.VIEW_COMMON
	if not full:
		common = (common & ~Layers.VIEW_WORLD) | Layers.VIEW_MIRROR
		if id != "c":
			common = (common & ~Layers.VIEW_OWN) | Layers.VIEW_OWN_LITE
	cam.cull_mask = common


## `eye` no mundo. Desenha um quadro do reflexo.
func refresh(eye: Vector3) -> void:
	var f := global_transform.orthonormalized()
	var to_eye := eye - f.origin
	if id != "c":
		to_eye /= CONVEX
	var depth := to_eye.dot(f.basis.z)
	if depth < 0.03:
		return                     # O olho está atrás da face: não há o que ver.
	var ghost := f.origin + to_eye - 2.0 * depth * f.basis.z
	cam.global_transform = Transform3D(Basis(-f.basis.x, f.basis.y, -f.basis.z), ghost)
	var mid := cam.global_transform.affine_inverse() * f.origin
	cam.set_frustum(_size.y, Vector2(mid.x, mid.y), depth, FAR)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not _drawn:
		_drawn = true
		_shader.set_shader_parameter("live", 1.0)


func set_wet(amount: float) -> void:
	_shader.set_shader_parameter("wet", amount if id != "c" else 0.0)


func set_glow(amount: float) -> void:
	_shader.set_shader_parameter("glow", amount)


## Retângulo de cantos redondos virado para +Z. O U corre ao contrário do X: é o que
## troca direita e esquerda, como em todo espelho.
static func _rounded(size: Vector2, r: float) -> ArrayMesh:
	var ring := PackedVector2Array()
	var half := size * 0.5
	for corner in 4:
		var c := Vector2(half.x - r, half.y - r) * Vector2([1, -1, -1, 1][corner], [1, 1, -1, -1][corner])
		for k in 7:
			ring.append(c + Vector2.from_angle(PI * 0.5 * (corner + k / 6.0)) * r)
	var verts := PackedVector3Array([Vector3.ZERO])
	var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
	var normals := PackedVector3Array([Vector3.BACK])
	var index := PackedInt32Array()
	for i in ring.size():
		verts.append(Vector3(ring[i].x, ring[i].y, 0))
		uvs.append(Vector2(0.5 - ring[i].x / size.x, 0.5 - ring[i].y / size.y))
		normals.append(Vector3.BACK)
		index.append_array([0, 1 + (i + 1) % ring.size(), 1 + i])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
