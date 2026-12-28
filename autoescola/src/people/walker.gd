class_name Walker
extends RefCounted
## Estado de um pedestre. Quem decide é o `WalkerMind`.

enum State { WALK, WAIT, CROSS, CHAT, ROAM, DOWN, RISE, SIT }

var user := RoadUser.new()
var human: Human
var state := State.WALK
var pos := Vector3.ZERO
var facing := Vector3.FORWARD
var pace := 1.3                     ## Passo normal (m/s).
var v := 0.0
var from := -1                      ## Nó de onde vem.
var to := -1                        ## Nó para onde vai.
var edge := -1
var offset := 0.0                   ## Lado preferido na calçada (m, + = direita).
var goal := Vector3.ZERO
var leader: Walker                  ## Anda ao lado deste.
var on_duty := false                ## Agente de trânsito: não sai do posto.
var guest := false                  ## Criado por spawn_at: anda por perto e não é reaproveitado.
var home := Vector3.ZERO
var pinned := false                 ## Posto por make_wait_at: espera o jogador chegar.
var wait := 0.0
var pause := 0.0                    ## Parado por um motivo passageiro.
var blocked := 0.0
var hurry := false
var scare := 0.0
var think := 0.0
var side_push := 0.0
var room := Vector2(0, 1)           ## Desvio e ritmo por causa de quem está perto.
var look_around := true
var curb_a := Vector3.ZERO          ## Trecho de pista da travessia em curso.
var curb_b := Vector3.ZERO
var fall: PersonFall
var fall_time := 0.0
var fall_speed := 0.0
var rise_from := Transform3D.IDENTITY


func _init() -> void:
	user.kind = &"ped"
	user.half_len = 0.25
	user.half_width = 0.25


func set_flags(crossing: bool, waiting: bool, crosswalk: int) -> void:
	user.crossing = crossing
	user.waiting = waiting
	user.crosswalk = crosswalk if crossing or waiting else -1


func on_feet() -> bool:
	return state not in [State.DOWN, State.RISE, State.SIT]
