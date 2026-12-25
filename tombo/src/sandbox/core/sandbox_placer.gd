class_name SandboxPlacer
extends RefCounted
## Conta de onde um objeto encosta numa superfície: usada ao criar e ao mover.

const GRIDS := [0.0, 0.25, 0.5, 1.0]
const TURN_STEP := 45.0

var align := true          ## deitar na inclinação da superfície
var grid := 0.0            ## metros; 0 = livre
var yaw := 0.0             ## radianos, em volta do eixo da superfície
var tilt := 0.0            ## radianos, tombando para a frente
var lift := 0.0            ## metros acima da superfície


## Encosta a caixa `box` (espaço do objeto) no ponto `at` da superfície.
func place(box: AABB, at: Vector3, normal: Vector3, forward: Vector3) -> Transform3D:
	var up := normal if align else Vector3.UP
	var basis := SandboxVisuals.standing_basis(up, forward, yaw) * Basis(Vector3.RIGHT, tilt)
	if grid > 0.0 and normal.y > 0.7:
		at = Vector3(snappedf(at.x, grid), at.y, snappedf(at.z, grid))
	# Canto da caixa mais fundo na direção da superfície.
	var half := box.size * 0.5
	var depth := (basis * box.get_center()).dot(normal)
	depth -= absf(basis.x.dot(normal)) * half.x + absf(basis.y.dot(normal)) * half.y + absf(basis.z.dot(normal)) * half.z
	return Transform3D(basis, at + normal * (lift - depth + 0.01))


func next_grid() -> void:
	grid = GRIDS[(GRIDS.find(grid) + 1) % GRIDS.size()]


func grid_label() -> String:
	return "Grade livre" if grid == 0.0 else "Grade %s m" % str(grid).replace(".", ",")


func turn(steps := 1) -> void:
	yaw = wrapf(yaw + deg_to_rad(TURN_STEP) * steps, 0.0, TAU)


func reset() -> void:
	yaw = 0.0
	tilt = 0.0
	lift = 0.0
