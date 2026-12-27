class_name ScreenFrame
extends Control
## Área útil da tela: encolhe pelas bordas para fugir do recorte da câmera e dos
## cantos arredondados. Tudo que é tocável mora dentro dela.

var gutter := Vector2(24, 8)       ## Respiro mínimo (horizontal, vertical).


static func make(space := Vector2(24, 8)) -> ScreenFrame:
	var f := ScreenFrame.new()
	f.gutter = space
	f.anchor_right = 1.0
	f.anchor_bottom = 1.0
	f.mouse_filter = MOUSE_FILTER_IGNORE
	return f


func _ready() -> void:
	settle()
	get_window().size_changed.connect(settle)
	# Aparelho virado de cabeça para baixo volta com o recorte do outro lado.
	get_window().focus_entered.connect(settle)


func settle() -> void:
	var cut := Vector4.ZERO
	if OS.get_name() in ["Android", "iOS"]:
		cut = cutout(DisplayServer.get_display_safe_area(), get_window().size, get_viewport_rect().size)
	offset_left = maxf(cut.x, gutter.x)
	offset_top = maxf(cut.y, gutter.y)
	offset_right = -maxf(cut.z, gutter.x)
	offset_bottom = -maxf(cut.w, gutter.y)


## Quanto o recorte come de cada borda (esquerda, cima, direita, baixo), em px da interface.
static func cutout(safe: Rect2i, window: Vector2i, canvas: Vector2) -> Vector4:
	if safe.size.x <= 0 or safe.size.y <= 0 or window.x <= 0 or window.y <= 0:
		return Vector4.ZERO
	var k := canvas / Vector2(window)
	return Vector4(maxf(safe.position.x, 0) * k.x, maxf(safe.position.y, 0) * k.y,
		maxf(window.x - safe.end.x, 0) * k.x, maxf(window.y - safe.end.y, 0) * k.y)
