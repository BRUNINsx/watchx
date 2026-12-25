class_name BodyDoll
extends Control
## Boneco de ensaio visto de costas, como a câmera vê o voluntário (esquerda =
## esquerda). Cada região vai de papel a amarelo e vermelho; fratura ganha um X.

const W := 84.0
const H := 148.0
## região -> [forma, pontos, espessura]; cápsulas de a até b.
const PARTS := {
	"cabeca": [Vector2(42, 15), Vector2(42, 17), 22.0],
	"pescoco": [Vector2(42, 29), Vector2(42, 33), 8.0],
	"coluna": [Vector2(42, 46), Vector2(42, 60), 25.0],
	"quadril": [Vector2(37, 78), Vector2(47, 78), 15.0],
	"bracos_e": [Vector2(24, 42), Vector2(17, 57), 10.0], "bracos_d": [Vector2(60, 42), Vector2(67, 57), 10.0],
	"antebracos_e": [Vector2(15, 65), Vector2(11, 79), 8.5], "antebracos_d": [Vector2(69, 65), Vector2(73, 79), 8.5],
	"maos_e": [Vector2(9, 88), Vector2(8, 91), 8.0], "maos_d": [Vector2(75, 88), Vector2(76, 91), 8.0],
	"coxas_e": [Vector2(34, 92), Vector2(31, 107), 12.0], "coxas_d": [Vector2(50, 92), Vector2(53, 107), 12.0],
	"pernas_e": [Vector2(30, 118), Vector2(28, 131), 9.5], "pernas_d": [Vector2(54, 118), Vector2(56, 131), 9.5],
	"pes_e": [Vector2(27, 142), Vector2(22, 143), 7.5], "pes_d": [Vector2(57, 142), Vector2(62, 143), 7.5],
}

var values: Dictionary = {}      # região -> 0..1
var fractured: Dictionary = {}

var _flash: Dictionary = {}      # região -> 1..0


func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _ready() -> void:
	Events.body_damaged.connect(damage)


## Aceita "braco_e" e "bracos_e"; região vazia = corpo curado.
func damage(region: StringName, amount: float, broke: bool) -> void:
	if region == &"":
		reset()
		return
	var key := normalize(region)
	if not PARTS.has(key):
		return
	values[key] = clampf(amount, 0.0, 1.0)
	if broke:
		fractured[key] = true
	_flash[key] = 1.0
	set_process(true)
	queue_redraw()


func reset() -> void:
	values.clear()
	fractured.clear()
	_flash.clear()
	queue_redraw()


## Valor atual do Actor: sinais não se repetem para quem chega depois.
func load_from(actor: Node3D) -> void:
	var state: Variant = actor.get("damage")
	reset()
	if state == null or not state.get("values") is Dictionary:
		return
	for region: StringName in state.values:
		var key := normalize(region)
		values[key] = float(state.values[region])
		if values[key] >= 1.0:
			fractured[key] = true
	queue_redraw()


static func normalize(region: StringName) -> String:
	var s := String(region)
	var side := ""
	if s.ends_with("_e") or s.ends_with("_d"):
		side = s.right(2)
		s = s.left(-2)
	if not side.is_empty() and not s.ends_with("s"):
		s += "s"
	if s == "mãos" or s == "maoss":
		s = "maos"
	return s + side


static func color_for(v: float) -> Color:
	if v <= 0.02:
		return Color(UiKit.PAPER, 0.92)
	if v < 0.45:
		return UiKit.PAPER.lerp(UiKit.YELLOW, clampf(v / 0.3, 0.35, 1.0))
	return UiKit.YELLOW.lerp(UiKit.RED, clampf((v - 0.45) / 0.45, 0.0, 1.0))


func _process(delta: float) -> void:
	for key: String in _flash.keys():
		_flash[key] -= delta * 3.0
		if _flash[key] <= 0.0:
			_flash.erase(key)
	if _flash.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for key: String in PARTS:
		var p: Array = PARTS[key]
		_capsule(p[0], p[1], p[2] + 6.0, Color(UiKit.INK, 0.78))
	for key: String in PARTS:
		var p: Array = PARTS[key]
		var f: float = _flash.get(key, 0.0)
		_capsule(p[0], p[1], p[2] + f * 7.0, color_for(values.get(key, 0.0)).lerp(Color.WHITE, f * 0.6))
	for key: String in fractured:
		var c: Vector2 = ((PARTS[key][0] as Vector2) + (PARTS[key][1] as Vector2)) * 0.5
		for s: float in [-1.0, 1.0]:
			draw_line(c + Vector2(-5, -5 * s), c + Vector2(5, 5 * s), UiKit.INK, 3.0, true)


func _capsule(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	draw_line(a, b, c, w, true)
	draw_circle(a, w * 0.5, c, true, -1.0, true)
	draw_circle(b, w * 0.5, c, true, -1.0, true)
