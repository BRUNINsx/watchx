class_name RagdollProfile
extends RefCounted
## Corpo físico: 16 peças, massas de um adulto de 75 kg e limites de junta.
## Tudo no espaço de descanso do esqueleto (pose T, frente +Z, esquerda +X).

## osso, osso pai físico, região, massa, forma [tipo, ...], junta {eixos, limites, torque}
## Eixo X da junta é o principal (dobra); limites em graus [min, max].
## Dobrar positivo em +X leva um membro que aponta para baixo para TRÁS.
const PARTS := [
	{"bone": "pelvis", "parent": "", "region": "quadril", "mass": 11.0, "shape": ["capsule_x", Vector3(0, 0.97, -0.01), 0.105, 0.33]},
	{"bone": "spine_01", "parent": "pelvis", "region": "coluna", "mass": 9.0, "shape": ["capsule_x", Vector3(0, 1.14, 0.0), 0.1, 0.3],
		"x": [-25, 45], "y": [-25, 25], "z": [-22, 22], "torque": 260.0},
	{"bone": "spine_03", "parent": "spine_01", "region": "coluna", "mass": 17.0, "shape": ["capsule_x", Vector3(0, 1.36, 0.0), 0.13, 0.37],
		"x": [-25, 50], "y": [-25, 25], "z": [-20, 20], "torque": 240.0},
	{"bone": "Head", "parent": "spine_03", "region": "cabeca", "mass": 5.0, "shape": ["capsule_y", Vector3(0, 1.70, 0.02), 0.11, 0.27],
		"x": [-45, 45], "y": [-55, 55], "z": [-35, 35], "torque": 45.0},
	{"bone": "upperarm", "parent": "spine_03", "region": "bracos", "mass": 2.6, "shape": ["limb", "lowerarm", 0.05], "axis": "bone",
		"x": [-70, 70], "y": [-125, 45], "z": [-95, 80], "torque": 75.0},
	{"bone": "lowerarm", "parent": "upperarm", "region": "antebracos", "mass": 1.8, "shape": ["limb", "hand", 0.042], "axis": "elbow",
		"x": [-4, 145], "y": [-60, 60], "z": [-6, 6], "torque": 45.0},
	{"bone": "hand", "parent": "lowerarm", "region": "maos", "mass": 0.8, "shape": ["tip", 0.17, 0.042],
		"x": [-55, 55], "y": [-30, 30], "z": [-55, 55], "torque": 10.0},
	{"bone": "thigh", "parent": "pelvis", "region": "coxas", "mass": 8.5, "shape": ["limb", "calf", 0.078],
		"x": [-125, 25], "y": [-32, 32], "z": [-38, 38], "torque": 230.0},
	{"bone": "calf", "parent": "thigh", "region": "pernas", "mass": 4.0, "shape": ["limb", "foot", 0.055],
		"x": [-3, 140], "y": [-8, 8], "z": [-5, 5], "torque": 150.0},
	{"bone": "foot", "parent": "calf", "region": "pes", "mass": 1.4, "shape": ["box", Vector3(0, 0.045, 0.05), Vector3(0.09, 0.08, 0.25)],
		"x": [-35, 40], "y": [-12, 12], "z": [-18, 18], "torque": 45.0},
]


## Expande os pares em _l/_r e devolve na ordem pai -> filho.
static func parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in PARTS:
		var paired: bool = p.region in ["bracos", "antebracos", "maos", "coxas", "pernas", "pes"]
		if not paired:
			out.append(p)
			continue
		for side: String in ["l", "r"]:
			var q := p.duplicate(true)
			q.side = side
			q.bone = "%s_%s" % [p.bone, side]
			q.region = "%s_%s" % [p.region, "e" if side == "l" else "d"]
			if p.parent in ["upperarm", "lowerarm", "thigh", "calf"]:
				q.parent = "%s_%s" % [p.parent, side]
			if p.shape[0] == "limb":
				q.shape[1] = "%s_%s" % [p.shape[1], side]
			out.append(q)
	return out


## Base da junta (colunas X, Y, Z) no espaço de descanso.
static func joint_basis(part: Dictionary, bone_dir: Vector3) -> Basis:
	var left: bool = part.get("side", "l") == "l"
	match part.get("axis", ""):
		"bone":
			# Ombro: X ao longo do braço; Y para cima; limites do lado direito espelham.
			var x := bone_dir.normalized()
			var y := Vector3.UP if left else Vector3.DOWN
			return Basis(x, y, x.cross(y))
		"elbow":
			# Dobradiça vertical na pose T: dobrar leva o antebraço para a frente.
			var x := Vector3.DOWN if left else Vector3.UP
			var y := bone_dir.normalized()
			return Basis(x, y, x.cross(y))
	return Basis.IDENTITY
