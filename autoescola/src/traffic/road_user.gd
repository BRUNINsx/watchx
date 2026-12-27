class_name RoadUser
extends RefCounted
## O que os outros sistemas enxergam de quem usa a via: carro, moto, ônibus,
## bicicleta ou pedestre. Quem cria o usuário atualiza os campos a cada passo.

var kind := &"car"          ## car | moto | bus | truck | bike | ped
var node: Node3D
var is_player := false
var emergency := false      ## Sirene ligada.
var pos := Vector3.ZERO     ## Centro, no chão.
var vel := Vector3.ZERO
var forward := Vector3.FORWARD
var half_len := 2.0
var half_width := 0.85
# Veículos
var lane := -1
var s := 0.0
var signal_side := 0        ## -1 seta esquerda, 1 direita, 0 nenhuma.
var parked := false
# Pedestres
var crosswalk := -1         ## Faixa em que atravessa ou espera.
var crossing := false       ## Está na pista.
var waiting := false        ## Parado no meio-fio querendo atravessar.


func speed() -> float:
	return vel.length()
