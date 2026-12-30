extends Node
## Barramento de sinais. Sistemas conversam por aqui, nunca por caminho de nó.

@warning_ignore_start("unused_signal")

## Toda colisão relevante do jogo.
signal impact(info: Impact)

## Dinheiro mudou (valor final e diferença).
signal money_changed(total: int, delta: int)
## Pontuação da tentativa atual.
signal score_changed(score: int, multiplier: float)
## Linha de pontuação para o HUD ("Capotagem", 500).
signal score_event(label: String, points: int)
## Objetivos da fase: lista de {label, progress: 0..1, done, optional}.
signal objectives_changed(list: Array)
signal level_finished(result: Dictionary)

## O jogador passou a controlar outro alvo: Actor ou Vehicle.
signal control_target_changed(target: Node3D)
## Dano no corpo do jogador (região, 0..1 da região, fraturou?).
signal body_damaged(region: StringName, amount: float, fractured: bool)
signal vehicle_damaged(vehicle: Node3D, health: float)

## Manobra do personagem: flip, vault, climb, hang, wallrun, walljump, roll, slide, longjump.
## `value`: altura (m), distância (m) ou número de giros, conforme a manobra.
signal stunt(actor: Node3D, id: StringName, value: float)

## Alguém mexeu com um personagem: shove (empurrão), punch (soco), shot (tiro), kill (morreu), grab e release (Mão física).
signal provoked(victim: Node3D, by: Node3D, how: StringName)
## Alguém atirou: de onde e para onde foi a bala.
signal gunshot(by: Node3D, from: Vector3, to: Vector3)
signal horn(from: Node3D)
## Fala de um personagem, em balão, por `seconds`.
signal said(who: Node3D, text: String, seconds: float)

## Texto de ação contextual ("Entrar", "Sentar"); vazio esconde o botão.
signal interact_prompt(text: String)
## Mensagem curta na tela.
signal toast(text: String)
## Pedido de tremor de câmera (0..1).
signal camera_shake(amount: float)

@warning_ignore_restore("unused_signal")
