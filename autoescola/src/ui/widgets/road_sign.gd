class_name RoadSign
extends Control
## Placa de trânsito pelo código do CONTRAN ("R-1", "A-14"). O desenho vem de
## assets/ui/signs; texto e número ("PARE", 40) são escritos com a letra das placas.

const PATH := "res://assets/ui/signs/%s.svg"
const NAMES := {"R-1": "Parada obrigatória", "R-2": "Dê a preferência", "R-3": "Sentido proibido", "R-4a": "Proibido virar à esquerda",
	"R-4b": "Proibido virar à direita", "R-5a": "Proibido retornar à esquerda", "R-6a": "Proibido estacionar", "R-6b": "Estacionamento regulamentado",
	"R-6c": "Proibido parar e estacionar", "R-7": "Proibido ultrapassar", "R-9": "Proibido trânsito de caminhões", "R-15": "Altura máxima permitida",
	"R-16": "Largura máxima permitida", "R-19": "Velocidade máxima permitida", "R-20": "Proibido acionar buzina", "R-24a": "Sentido de circulação da via",
	"R-24b": "Passagem obrigatória", "R-25a": "Vire à esquerda", "R-25b": "Vire à direita", "R-25c": "Siga em frente ou à direita",
	"R-25d": "Siga em frente ou à esquerda", "R-26": "Siga em frente", "R-28": "Duplo sentido de circulação", "R-33": "Sentido de circulação na rotatória",
	"A-1a": "Curva acentuada à esquerda", "A-1b": "Curva acentuada à direita", "A-2a": "Curva à esquerda", "A-2b": "Curva à direita",
	"A-6": "Cruzamento de vias", "A-7a": "Via lateral à esquerda", "A-7b": "Via lateral à direita", "A-8": "Interseção em T", "A-12": "Interseção em círculo",
	"A-14": "Semáforo à frente", "A-15": "Parada obrigatória à frente", "A-17": "Pista irregular", "A-18": "Saliência ou lombada", "A-20a": "Declive acentuado",
	"A-20b": "Aclive acentuado", "A-21a": "Estreitamento de pista ao centro", "A-22": "Ponte estreita", "A-24": "Obras", "A-25": "Mão dupla adiante",
	"A-28": "Pista escorregadia", "A-32a": "Trânsito de pedestres", "A-32b": "Passagem sinalizada de pedestres", "A-33a": "Área escolar",
	"A-33b": "Passagem sinalizada de escolares", "A-30a": "Trânsito de ciclistas", "A-35": "Animais", "A-39": "Passagem de nível sem barreira"}

var code := "": set = set_code
var value := "": set = set_value
var _tex: Texture2D


static func make(sign_code: String, side := 160.0, sign_value := "") -> RoadSign:
	var s := RoadSign.new()
	s.custom_minimum_size = Vector2(side, side)
	s.size = s.custom_minimum_size
	s.mouse_filter = MOUSE_FILTER_IGNORE
	s.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.value = sign_value
	s.code = sign_code
	return s


static func exists(sign_code: String) -> bool:
	return ResourceLoader.exists(PATH % sign_code)


static func title_of(sign_code: String) -> String:
	return NAMES.get(sign_code, sign_code)


func set_code(c: String) -> void:
	if c == code:
		return
	code = c
	_tex = load(PATH % c) if exists(c) else null
	accessibility_name = title_of(c)
	queue_redraw()


func set_value(v: String) -> void:
	if v != value:
		value = v
		queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	var k := minf(size.x, size.y)
	var at := (size - Vector2(k, k)) * 0.5
	draw_texture_rect(_tex, Rect2(at, Vector2(k, k)), false)
	match code:
		"R-1":
			_write("PARE", at, k, 0.32, 900, Ui.WHITE)
		"R-19":
			_write(value if not value.is_empty() else "60", at, k, 0.46 if value.length() < 3 else 0.36, 900, Ui.BLACK)
			_write("km/h", at + Vector2(0, k * 0.23), k, 0.13, 700, Ui.BLACK)


func _write(text: String, at: Vector2, k: float, part: float, weight: int, color: Color) -> void:
	var f := Ui.font(weight)
	var px := maxi(int(k * part), 6)
	draw_string(f, at + Vector2(0, k * 0.5 + px * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, k, px, color)
