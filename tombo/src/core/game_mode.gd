class_name GameMode
extends Node
## Regras de uma partida. A classe base é o passeio livre: cria o jogador e o
## veículo dele nos pontos de partida do mapa. Carreira e Sandbox estendem.

var game: Gameplay


## Chamado uma vez, com mapa, câmera e HUD prontos.
func begin() -> void:
	var id := String(Game.session.vehicle)
	if not id.is_empty():
		game.spawn_player_vehicle(id, game.map.get_spawn(&"vehicle"))
	game.spawn_player(game.map.get_spawn(&"player"))


func restart() -> void:
	game.map.reset()
	begin()


## Painel próprio do modo (ferramentas do Sandbox, objetivos da fase). O HUD cria
## uma camada de tela cheia e o coloca nela. null = nenhum.
func make_hud_panel() -> Control:
	return null
