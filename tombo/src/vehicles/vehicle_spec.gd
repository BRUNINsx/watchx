class_name VehicleSpec
extends RefCounted
## Parâmetros físicos já com as melhorias aplicadas. Imutável depois de criado.
## Origem do veículo: no chão, no meio dos eixos. Frente = -Z.

const MOD_KEYS := ["engine_torque", "grip", "suspension_stiffness", "brake_force", "armor", "mass", "downforce"]

var mass := 1000.0
var size := Vector3(1.7, 1.5, 4.0)
var com := Vector3(0, 0.45, 0)
var axle_front := -1.2
var axle_rear := 1.2
var track := 1.45
var wheel_radius := 0.3
var wheel_width := 0.2
var dual_rear := false
var drive_front := 0.0            ## Fração do torque no eixo dianteiro.

var torque := 150.0               ## Pico, em N·m.
var redline := 6500.0
var gears := PackedFloat32Array([3.6, 2.0, 1.4, 1.0, 0.8])
var final_ratio := 4.0

var spring := PackedFloat32Array([30000.0, 30000.0])   ## Por roda: eixo dianteiro, traseiro.
var damper := PackedFloat32Array([2500.0, 2500.0])
var static_load := PackedFloat32Array([2500.0, 2500.0])
var antiroll := PackedFloat32Array([10000.0, 8000.0])
var travel := 0.13                ## Curso de compressão até o batente.
var droop := 0.1                  ## Curso de extensão.

var grip := PackedFloat32Array([1.0, 1.05])
var offroad := 0.0                ## 0..1: quanto recupera da perda de aderência na terra.
var brake_g := 1.0                ## Desaceleração pedida com o pedal no fundo, em g.
var max_steer := 0.6
var drag := 0.6                   ## Cd·A.
var downforce := 0.2
var tcs := 1.05                   ## Patinação permitida (1 = no limite do pneu).
var armor := 1.0


static func from(def: Dictionary, upgrades := {}, table: Array[Dictionary] = []) -> VehicleSpec:
	var s := VehicleSpec.new()
	var p: Dictionary = def.get("physics", {})
	var m := mods(upgrades, table)
	s.mass = float(def.get("mass", 1000.0)) * m.mass
	s.size = vec(p.get("size", [1.7, 1.5, 4.0]))
	s.com = vec(p.get("com", [0, 0.45, 0]))
	s.axle_front = p.get("axle_front", -1.2)
	s.axle_rear = p.get("axle_rear", 1.2)
	s.track = p.get("track", 1.45)
	s.wheel_radius = p.get("wheel_radius", 0.3)
	s.wheel_width = p.get("wheel_width", 0.2)
	s.dual_rear = p.get("dual_rear", false)
	s.drive_front = {"fwd": 1.0, "awd": 0.45}.get(p.get("drive", "rwd"), 0.0)
	s.torque = float(p.get("torque", 150.0)) * m.engine_torque
	s.redline = p.get("redline", 6500.0)
	if p.has("gears"):
		s.gears = PackedFloat32Array(p.gears)
	s.final_ratio = p.get("final", 4.0)
	s.travel = p.get("travel", 0.13)
	s.offroad = p.get("offroad", 0.0)
	s.brake_g = float(p.get("brake", 1.0)) * m.brake_force
	s.max_steer = deg_to_rad(p.get("max_steer", 35.0))
	s.drag = p.get("drag", 0.6)
	s.downforce = float(p.get("downforce", 0.2)) * m.downforce
	s.tcs = p.get("tcs", 1.05)
	s.armor = float(p.get("armor", 1.0)) * m.armor
	var g0: float = p.get("grip", 1.0)
	s.grip = PackedFloat32Array([g0 * m.grip, float(p.get("rear_grip", g0)) * m.grip])
	s._setup_suspension(p, m.suspension_stiffness)
	return s


func _setup_suspension(p: Dictionary, stiffness: float) -> void:
	# A mola sai da frequência natural desejada: assim o acerto vale para
	# qualquer massa, e o carro repousa exatamente com a origem no chão.
	var w2 := pow(TAU * float(p.get("freq", 1.7)), 2.0) * stiffness
	var zeta: float = p.get("damping", 0.42)
	var wheelbase := axle_rear - axle_front
	var front_share := (axle_rear - com.z) / wheelbase
	for axle in 2:
		var corner := mass * 0.5 * (front_share if axle == 0 else 1.0 - front_share)
		static_load[axle] = corner * 9.8
		spring[axle] = corner * w2
		damper[axle] = 2.0 * zeta * sqrt(corner * spring[axle])
		antiroll[axle] = spring[axle] * float(p.get("antiroll", 0.3)) * (1.0 if axle == 0 else 0.75)
	droop = 9.8 / w2


## Junta as melhorias instaladas num único dicionário de multiplicadores.
## `upgrades` = {slot: tier}; tier 0 é o original.
static func mods(upgrades: Dictionary, table: Array[Dictionary] = []) -> Dictionary:
	var out := {}
	for key: String in MOD_KEYS:
		out[key] = 1.0
	for entry: Dictionary in table:
		var tier := int(upgrades.get(entry.get("slot", ""), 0))
		var tiers: Array = entry.get("tiers", [])
		if tier <= 0 or tiers.is_empty():
			continue
		var tier_mods: Dictionary = tiers[mini(tier, tiers.size()) - 1].get("mods", {})
		for key: String in tier_mods:
			if out.has(key):
				out[key] *= float(tier_mods[key])
	return out


static func vec(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(float(a[0]), float(a[1]), float(a[2]))
