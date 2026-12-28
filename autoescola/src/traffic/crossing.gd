class_name Crossing
extends RefCounted
## Passagem de um carro por um cruzamento: por onde entra, que caminhos usa lá
## dentro e se já tem a vez. Quem tem a vez é dono do caminho até sair dele.

enum Rank { MAJOR, MINOR, LIGHT, EQUAL }

var car: TrafficCar
var junction := -1
var lanes := PackedInt32Array()     ## Caminhos dentro do cruzamento, em ordem.
var lane_x := PackedFloat32Array()  ## Começo de cada um na rota do carro.
var line_x := 0.0                   ## Linha de retenção na rota.
var exit_x := 0.0
var exit_lane := -1
var from := -1                      ## Faixa de chegada.
var control := &""                  ## stop | yield | light | none | "" (via preferencial)
var group := &""
var rank := Rank.MAJOR
var turn := &"straight"
var dir_in := Vector3.FORWARD
var granted := false
var arrived := -1.0                 ## Quando parou na linha.
var shy := 0.0                      ## Para antes da linha: um veículo longo vai virar ali.
var stopped := false                ## Já fez a parada total do Pare.
var wait := 0.0                     ## Segundos parado na linha.


## Começo do caminho `lane` na rota, ou NAN.
func x_of(lane: int) -> float:
	for i in lanes.size():
		if lanes[i] == lane:
			return lane_x[i]
	return NAN


func turn_order() -> int:
	return {&"straight": 0, &"right": 1, &"left": 2, &"uturn": 3}.get(turn, 0)


## Pela regra, este cede a vez ao outro? (arts. 29, III; 38 e 215 do CTB)
func yields_to(o: Crossing) -> bool:
	if rank == Rank.MINOR and o.rank == Rank.MAJOR:
		return true
	if rank == Rank.MAJOR and o.rank == Rank.MINOR:
		return false
	var facing := dir_in.dot(o.dir_in)
	if rank == Rank.EQUAL and o.rank == Rank.EQUAL and absf(facing) < 0.7:
		# Sem sinalização: a vez é de quem vem pela direita.
		return o.dir_in.dot(dir_in.cross(Vector3.UP)) < 0.0
	if turn_order() != o.turn_order():
		return turn_order() > o.turn_order()
	return o.arrived >= 0.0 and (arrived < 0.0 or o.arrived < arrived)
