class_name PainSpot
extends RefCounted
## Onde pôr as mãos quando uma região dói. Serve para o ragdoll (corpos físicos)
## e para o personagem em pé (pose animada).

const BONES := {
	"cabeca": "Head", "pescoco": "Head", "coluna": "spine_03", "quadril": "pelvis", "bracos": "upperarm",
	"antebracos": "lowerarm", "maos": "hand", "coxas": "thigh", "pernas": "calf", "pes": "calf",
}


## `frame`: Callable(osso) -> Transform3D cuja base já desconta o descanso (X = esquerda,
## Y = cima, Z = frente do corpo). `both`: usa as duas mãos quando dá.
static func hands(region: StringName, frame: Callable, both: bool) -> Dictionary:
	var name := String(region)
	var kind := name.trim_suffix("_e").trim_suffix("_d")
	var side := "l" if name.ends_with("_e") else "r"
	var bone: String = BONES.get(kind, "spine_03")
	match kind:
		"cabeca", "pescoco":
			var h: Transform3D = frame.call(bone)
			var out := {"r": h * Vector3(-0.12, 0.13, 0.05)}
			if both:
				out["l"] = h * Vector3(0.12, 0.13, 0.05)
			return out
		"coluna", "quadril":
			var t: Transform3D = frame.call(bone)
			var low := 0.0 if kind == "coluna" else 0.08
			var out := {"r": t * Vector3(0.05, low, 0.19)}
			if both:
				out["l"] = t * Vector3(-0.02, low - 0.09, 0.2)
			return out
		"bracos", "antebracos", "maos":
			var arm: Transform3D = frame.call(bone + "_" + side)
			var tip: Transform3D = frame.call({"upperarm": "lowerarm", "lowerarm": "hand", "hand": "hand"}[bone] + "_" + side)
			return {("r" if side == "l" else "l"): arm.origin.lerp(tip.origin, 0.6) + tip.basis.z.normalized() * 0.04}
	var top: Transform3D = frame.call(bone + "_" + side)
	var end: Transform3D = frame.call(("calf_" if bone == "thigh" else "foot_") + side)
	var at := top.origin.lerp(end.origin, 0.55 if bone == "thigh" else 0.2) + top.basis.z.normalized() * 0.1
	var out := {side: at + top.basis.x.normalized() * (0.07 if side == "l" else -0.07)}
	if both:
		out["r" if side == "l" else "l"] = at - top.basis.x.normalized() * (0.07 if side == "l" else -0.07)
	return out


static func is_leg(region: StringName) -> bool:
	return String(region).get_slice("_", 0) in ["coxas", "pernas", "pes"]
