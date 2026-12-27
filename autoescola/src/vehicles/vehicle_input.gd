class_name VehicleInput
extends RefCounted
## Comandos do motorista para um passo de física. Jogador, instrutor, robô de
## teste e trânsito preenchem os mesmos campos.

var steer := 0.0            ## -1 esquerda .. 1 direita (posição do volante ou guidão).
var throttle := 0.0
var brake := 0.0            ## Pedal de freio; na moto, freio traseiro.
var front_brake := 0.0      ## Só moto: manete do freio dianteiro.
var clutch := 0.0           ## 1 = pedal no fundo (ou manete apertado).
var lean := 0.0             ## Só moto: corpo do piloto, -1..1.
