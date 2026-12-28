class_name SignalHeads
extends MultiMeshInstance3D
## Lentes de todos os semáforos num desenho só. A cor de cada lente muda quando a
## malha avisa; o ciclo é do trânsito.

const RAIO := 0.105
const PASSO := 0.29                  ## Distância entre lentes; igual à caixa do gerador (rua3d.py).
const APAGADA := 0.05
const CORES := {&"red": Color(1.0, 0.09, 0.05), &"yellow": Color(1.0, 0.62, 0.05), &"green": Color(0.05, 1.0, 0.45)}

var _net: RoadNet
var _por_grupo := {}                 ## grupo -> [[índice, cor], ...]


func setup(net: RoadNet) -> void:
	_net = net
	var lentes: Array = []
	for l in net.lights:
		for h: Dictionary in l.get("heads", []):
			var base := Transform3D(Basis(Vector3.UP, float(h.yaw)), RoadNet.v3(h.pos))
			var cores: Array = [&"red", &"yellow", &"green"] if h.kind == "car" else [&"red", &"green"]
			for k in cores.size():
				var y := (float(cores.size() - 1) * 0.5 - k) * PASSO
				var lista: Array = _por_grupo.get_or_add(StringName(h.group), [])
				lista.append([lentes.size(), cores[k], h.kind == "ped"])
				lentes.append(base * Transform3D(Basis(), Vector3(0, y, -0.125)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _disco()
	mm.instance_count = lentes.size()
	for i in lentes.size():
		mm.set_instance_transform(i, lentes[i])
	multimesh = mm
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	material_override = mat
	for g: StringName in _por_grupo:
		_pinta(g, net.light(g))
	net.light_changed.connect(_pinta)


func _pinta(grupo: StringName, estado: StringName) -> void:
	for l: Array in _por_grupo.get(grupo, []):
		var cor: Color = CORES[l[1]]
		# Pedestre não tem amarelo: no fim do verde já é vermelho.
		var acesa: bool = l[1] == estado or (l[2] and estado == &"yellow" and l[1] == &"red")
		multimesh.set_instance_color(l[0], cor * 1.7 if acesa else cor * APAGADA)


func _disco() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		for p: Vector3 in [Vector3.ZERO, Vector3(cos(a), sin(a), 0), Vector3(cos(b), sin(b), 0)]:
			st.set_normal(Vector3.FORWARD)
			st.set_color(Color.WHITE)
			st.add_vertex(p * RAIO)
	return st.commit()
