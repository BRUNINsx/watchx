class_name SimVehicle
extends RigidBody3D
## CONTRATO do veículo dirigível. O corpo real fica em src/vehicles (agente de
## física). Quem usa o veículo (aulas, exame, HUD, câmera, som) só conhece isto.
## Frente = -Z. Origem no chão, no centro entre os eixos.

@warning_ignore_start("unused_signal")
signal engine_changed(on: bool)
signal stalled()                                   ## Morreu por erro de embreagem.
signal gear_changed(gear: int)
signal gear_grind()                                ## Tentou engatar sem embreagem.
signal crashed(kind: StringName, speed: float, other: Node)   ## car|moto|ped|prop|world
signal fell()                                      ## Moto caiu ou veículo capotou.
@warning_ignore_restore("unused_signal")

var spec: Dictionary = {}          ## Entrada de data/vehicles.json.
var kind := &"car"                 ## car | moto | truck | bus | articulated
var transmission := &"manual"      ## manual | auto | cvt | ev | semi
var energy := &"flex"              ## gasolina | flex | diesel | hibrido | eletrico
var input := VehicleInput.new()

# Estado que o motorista prepara antes de sair
var seat_adjusted := false
var mirrors_adjusted := false
var belt := false                  ## Cinto (carro) afivelado.
var helmet := false                ## Só moto.
var visor_closed := false          ## Só moto.
var stand_down := false            ## Só moto: cavalete lateral abaixado.
var door_open := false

# Comandos de painel
var blinker := 0                   ## -1 esquerda, 1 direita.
var hazard := false
var headlight := 0                 ## 0 apagado, 1 baixo, 2 alto.
var wiper := 0                     ## 0 parado, 1 lento, 2 rápido.
var horn := false
var handbrake := 1.0               ## 0..1

# Leituras
var engine_on := false
var rpm := 0.0
var gear := 0                      ## -1 ré, 0 neutro, 1.. frente.
var selector := &"P"               ## P | R | N | D (automático, CVT, elétrico).
var speed_kmh := 0.0               ## Sempre positivo.
var forward_speed := 0.0           ## m/s, negativo em ré.
var steer_angle := 0.0             ## rad na roda.
var energy_level := 1.0            ## Tanque ou bateria, 0..1.
var regen := 0.0                   ## 0..1: quanto está regenerando agora.
var wheels_on_ground := 0
var surfaces: Array[StringName] = []   ## Piso sob cada roda: asphalt|sidewalk|grass|dirt|paint...
var tire_slip := 0.0               ## 0 = aderido, 1 = pneu patinando ou arrastando.
var engine_load := 0.0             ## 0..1: quanto o motor está fazendo de força (som).
var foot_down := false             ## Só moto: pé do piloto no chão.
var fallen := false                ## Moto no chão ou veículo capotado, até o próximo `place`.
var trailer_body: RigidBody3D      ## Só articulado: corpo do reboque.
var hitch_angle := 0.0             ## Só articulado: dobra na quinta roda (rad, + = traseira para a direita).


static func create(vehicle_id: String) -> SimVehicle:
	var v: SimVehicle = load("res://src/vehicles/vehicle_factory.gd").build(vehicle_id)
	return v


func is_moto() -> bool:
	return kind == &"moto"


func has_clutch() -> bool:
	return transmission == &"manual"


## Troca marcha com a mão ou o pé: manual e semiautomática (sem manete).
func shifts_by_hand() -> bool:
	return transmission in [&"manual", &"semi"]


## Tem alavanca P-R-N-D.
func has_selector() -> bool:
	return kind != &"moto" and transmission in [&"auto", &"cvt", &"ev"]


func gear_count() -> int:
	return int((spec.get("physics", {}).get("gears", []) as Array).size())


## Comprimento, largura e altura (m).
func size() -> Vector3:
	var s: Array = spec.get("size", [1.7, 1.5, 4.0])
	return Vector3(s[0], s[1], s[2])


func front_point() -> Vector3:
	return global_transform * Vector3(0, 0, -size().z * 0.5)


func rear_point() -> Vector3:
	return global_transform * Vector3(0, 0, size().z * 0.5)


## Cantos no chão: frente-esquerda, frente-direita, trás-esquerda, trás-direita.
func corners() -> PackedVector3Array:
	var h := size() * 0.5
	var xf := global_transform
	return PackedVector3Array([xf * Vector3(-h.x, 0, -h.z), xf * Vector3(h.x, 0, -h.z), xf * Vector3(-h.x, 0, h.z), xf * Vector3(h.x, 0, h.z)])


# --- Ações (o agente de física sobrescreve) ---------------------------------------

func start_engine() -> bool:
	return false


func stop_engine() -> void:
	pass


## Pede a marcha (manual e moto). Devolve false se arranhou.
func shift_to(_g: int) -> bool:
	return false


func shift_up() -> bool:
	return shift_to(gear + 1)


func shift_down() -> bool:
	return shift_to(gear - 1)


## Alavanca do automático. Só sai de P com o freio pisado.
func set_selector(_s: StringName) -> bool:
	return false


## Recoloca o veículo parado e de pé em `xf` (no chão). Manual volta em neutro.
func place(xf: Transform3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = xf
	reset_physics_interpolation()


## Bate com `parts`: cabin (interior visível em 1ª pessoa), eye (Marker do olho),
## wheel (volante ou guidão), needle_speed, needle_rpm, mirror_l/c/r (malhas do
## espelho), cam_rear. null se o modelo não tiver a peça.
func part(_part_name: StringName) -> Node3D:
	return null
