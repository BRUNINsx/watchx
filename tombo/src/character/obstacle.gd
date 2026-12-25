class_name Obstacle
extends RefCounted
## O que o sensor achou na frente: medidas de um obstáculo e onde pôr as mãos.
## Pontos guardados no espaço do corpo tocado, para valer em carro em movimento.

var body: Node3D
var height := 0.0             # topo em relação aos pés (m)
var depth := INF              # espessura no sentido do movimento (INF = não acaba logo)
var can_crouch := false       # cabe agachado em cima
var can_stand := false
var drop := 0.0               # queda depois do obstáculo (m), se for fino
var can_pass := false         # caminho livre por cima e do outro lado

var _edge: Vector3
var _normal: Vector3


func place(b: Node3D, edge: Vector3, normal: Vector3) -> void:
	body = b
	_edge = b.global_transform.affine_inverse() * edge
	_normal = b.global_basis.inverse() * normal


func alive() -> bool:
	return is_instance_valid(body) and body.is_inside_tree()


## Ponto da borda, na face voltada para o personagem.
func edge() -> Vector3:
	return body.global_transform * _edge


## Normal horizontal da face (aponta para o personagem).
func normal() -> Vector3:
	var n := body.global_basis * _normal
	return Vector3(n.x, 0.0, n.z).normalized()


func velocity() -> Vector3:
	return (body as RigidBody3D).linear_velocity if body is RigidBody3D else Vector3.ZERO
