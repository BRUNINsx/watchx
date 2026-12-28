class_name MapRegions
extends Node3D
## Prédios e peças de rua por região: carrega em segundo plano o que está perto da
## câmera e solta o que ficou longe. O chão e a colisão são de WorldMap e não saem.

const ENTRA := 430.0                 ## m do centro da região
const SAI := 560.0
const ESPERA := 0.5

var _mapa: WorldMap
var _pasta := ""
var _lista: Array = []               ## [arquivo, x, z]
var _nos := {}                       ## arquivo -> Node3D carregado
var _pedidos := {}                   ## arquivo -> true enquanto carrega
var _falta := 0.0


func setup(mapa: WorldMap, regioes: Array, foco: Vector3) -> void:
	_mapa = mapa
	_pasta = WorldMap.DIR + mapa.map_id + "/"
	_lista = regioes
	for r: Array in regioes:
		if _longe(r, foco) < ENTRA:
			_poe(r[0], load(_pasta + r[0]))
	set_process(not regioes.is_empty())


func loaded() -> int:
	return _nos.size()


func _longe(r: Array, p: Vector3) -> float:
	return Vector2(float(r[1]) - p.x, float(r[2]) - p.z).length()


func _poe(arq: String, cena: PackedScene) -> void:
	var n := cena.instantiate() as Node3D
	_nos[arq] = n
	_mapa.vestir(n, self)


func _process(delta: float) -> void:
	_falta -= delta
	if _falta > 0.0:
		return
	_falta = ESPERA if _pedidos.is_empty() else 0.1
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for arq: String in _pedidos.keys():
		if ResourceLoader.load_threaded_get_status(_pasta + arq) == ResourceLoader.THREAD_LOAD_LOADED:
			_pedidos.erase(arq)
			_poe(arq, ResourceLoader.load_threaded_get(_pasta + arq))
			return                                 # uma por vez: instanciar custa quadro
	for r: Array in _lista:
		var d := _longe(r, cam.global_position)
		var arq: String = r[0]
		if d < ENTRA and not _nos.has(arq) and not _pedidos.has(arq):
			_pedidos[arq] = true
			ResourceLoader.load_threaded_request(_pasta + arq)
		elif d > SAI and _nos.has(arq):
			(_nos[arq] as Node).queue_free()
			_nos.erase(arq)
