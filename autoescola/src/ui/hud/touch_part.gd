class_name TouchPart
extends Control
## Um controle de toque. Só desenha e traduz; quem distribui os dedos é o TouchDeck.
## Redesenha apenas quando o que mostra muda.

var id := &""
var session: Session
var held := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Posições já no espaço da peça.
func began(_at: Vector2) -> void:
	pass


func moved(_at: Vector2) -> void:
	pass


func ended() -> void:
	pass


## A cada quadro, com o estado do veículo.
func sync(_v: SimVehicle, _delta: float) -> void:
	pass


func hits(at: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(at)


func hold(on: bool) -> void:
	if held != on:
		held = on
		queue_redraw()


## Chapa de fundo comum às peças: placa noturna com filete.
func plate(rect: Rect2, fill := Ui.NIGHT, ink := Ui.WHITE) -> void:
	draw_style_box(SignBox.make(Color(fill, 0.42) if fill == Ui.NIGHT else fill, Color(ink, 0.7), 10, 3, 2.0), rect)


func picture(name_of: String, center: Vector2, side: float, ink: Color) -> void:
	draw_texture_rect(Ui.picture_of(name_of), Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, ink)


func word(text: String, center: Vector2, px: int, ink: Color, weight := 900) -> void:
	var f := Ui.font(weight)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(f, center + Vector2(-w.x * 0.5, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
