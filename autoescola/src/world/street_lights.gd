class_name StreetLights
extends Node3D
## Luz dos postes sobre veículos e pessoas. O chão e os prédios já recebem a mancha
## pelo material; aqui poucas luzes reais acompanham os postes mais próximos.

const QUANTAS := 4
const ALCANCE := 15.0
const ESPERA := 0.4

var _pos := PackedVector3Array()
var _luzes: Array[OmniLight3D] = []
var _falta := 0.0


func setup(postes: Array) -> void:
	for p: Array in postes:
		_pos.append(Vector3(p[0], p[1], p[2]))
	for i in QUANTAS:
		var o := OmniLight3D.new()
		o.omni_range = ALCANCE
		o.omni_attenuation = 1.2
		o.light_color = Color(1.0, 0.86, 0.66)
		o.light_energy = 1.6
		o.light_specular = 0.6
		# Só o que não é cenário: ver WorldMap.CAMADA.
		o.light_cull_mask = ~WorldMap.CAMADA
		o.visible = false
		add_child(o)
		_luzes.append(o)
	Climate.changed.connect(_muda)
	_muda()


func _muda() -> void:
	var on := Climate.is_night() and not _pos.is_empty()
	set_process(on)
	for o in _luzes:
		o.visible = on
	_falta = 0.0


func _process(delta: float) -> void:
	_falta -= delta
	if _falta > 0.0:
		return
	_falta = ESPERA
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var foco := cam.global_position - cam.global_basis.z * 6.0
	var perto: Array = []
	for i in _pos.size():
		var d := _pos[i].distance_squared_to(foco)
		if d < 3600.0:
			perto.append([d, i])
	perto.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in QUANTAS:
		_luzes[k].visible = k < perto.size()
		if k < perto.size():
			_luzes[k].position = _pos[perto[k][1]]
