class_name SandboxJson
extends RefCounted
## Conversão entre tipos do Godot e o que cabe em JSON. A leitura nunca confia no
## arquivo: valor torto vira o padrão em vez de travar o carregamento.


static func from_vec(v: Vector3) -> Array:
	return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]


static func to_vec(value: Variant, fallback := Vector3.ZERO) -> Vector3:
	if not _numbers(value, 3):
		return fallback
	return Vector3(value[0], value[1], value[2])


static func from_xf(xf: Transform3D) -> Array:
	return from_vec(xf.basis.x) + from_vec(xf.basis.y) + from_vec(xf.basis.z) + from_vec(xf.origin)


static func to_xf(value: Variant, fallback := Transform3D.IDENTITY) -> Transform3D:
	if not _numbers(value, 12):
		return fallback
	var basis := Basis(Vector3(value[0], value[1], value[2]), Vector3(value[3], value[4], value[5]),
			Vector3(value[6], value[7], value[8]))
	# Base degenerada ou espelhada derruba o motor de física.
	if basis.determinant() < 0.0001:
		return Transform3D(Basis.IDENTITY, Vector3(value[9], value[10], value[11]))
	return Transform3D(basis.orthonormalized(), Vector3(value[9], value[10], value[11]))


static func dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func list(value: Variant) -> Array:
	return value if value is Array else []


static func num(value: Variant, fallback := 0.0) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback


static func flag(value: Variant, fallback := false) -> bool:
	return value if value is bool else fallback


static func text(value: Variant, fallback := "") -> String:
	return value if value is String else fallback


static func _numbers(value: Variant, count: int) -> bool:
	if value is not Array or (value as Array).size() != count:
		return false
	for n: Variant in value:
		if not (n is float or n is int) or not is_finite(float(n)) or absf(float(n)) > 100000.0:
			return false
	return true
