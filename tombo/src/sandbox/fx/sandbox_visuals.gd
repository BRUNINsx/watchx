class_name SandboxVisuals
extends RefCounted
## Medidas e cópias só visuais de objetos (prévia fantasma e miniatura).


## Caixa do objeto no espaço dele. Usa a malha; sem malha, a forma de colisão.
static func local_aabb(e: Node3D) -> AABB:
	if e is Actor:
		return AABB(Vector3(-0.3, 0.0, -0.3), Vector3(0.6, 1.8, 0.6))
	var inv := e.global_transform.affine_inverse()
	var box := AABB()
	var found := false
	for n: Node in e.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not (g is MeshInstance3D or g is MultiMeshInstance3D or g is CSGShape3D) or not g.visible:
			continue
		var b := inv * g.global_transform * g.get_aabb()
		box = box.merge(b) if found else b
		found = true
	if found:
		return box
	for n: Node in e.find_children("*", "CollisionShape3D", true, false):
		var c := n as CollisionShape3D
		if c.shape == null or c.get_parent() is Area3D:
			continue
		var b := inv * c.global_transform * c.shape.get_debug_mesh().get_aabb()
		box = box.merge(b) if found else b
		found = true
	return box if found else AABB(Vector3.ONE * -0.25, Vector3.ONE * 0.5)


static func world_aabb(e: Node3D) -> AABB:
	if SandboxItem.is_ragdoll(e):
		return AABB((e as Actor).focus_point() - Vector3.ONE * 0.6, Vector3.ONE * 1.2)
	return e.global_transform * local_aabb(e)


## Cópia só com malhas, sem script, corpo físico nem som.
static func snapshot(e: Node3D) -> Node3D:
	var out := Node3D.new()
	var inv := e.global_transform.affine_inverse()
	for n: Node in e.find_children("*", "GeometryInstance3D", true, false):
		var src := n as GeometryInstance3D
		if not src.is_visible_in_tree():
			continue
		var copy: GeometryInstance3D = null
		if src is MeshInstance3D and (src as MeshInstance3D).mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = (src as MeshInstance3D).mesh
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, (src as MeshInstance3D).get_active_material(i))
			copy = mi
		elif src is MultiMeshInstance3D and (src as MultiMeshInstance3D).multimesh:
			var mm := MultiMeshInstance3D.new()
			mm.multimesh = (src as MultiMeshInstance3D).multimesh
			copy = mm
		if copy:
			copy.material_override = src.material_override
			copy.transform = inv * src.global_transform
			out.add_child(copy)
	return out


static func set_material(root: Node3D, mat: Material) -> void:
	for n: Node in root.get_children():
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).material_override = mat
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Base "em pé" sobre uma superfície: `up` vira o eixo Y, e `yaw` gira em volta dele.
static func standing_basis(up: Vector3, forward: Vector3, yaw: float) -> Basis:
	var side := forward.cross(up)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	side = side.normalized()
	var fwd := up.cross(side).normalized()
	return Basis(up, yaw) * Basis(side, up, -fwd)
