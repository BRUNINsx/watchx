extends Node
## Barramento de sinais. Sistemas conversam por aqui, nunca por caminho de nó.

@warning_ignore_start("unused_signal")

## Infração registrada do veículo do jogador (dicionário do InfractionRecord).
signal infraction(record: Dictionary)
## Instrutor, examinador ou agente falou. `who`: instrutor | examinador | agente | sistema.
signal said(who: StringName, text: String)
## Batida do veículo do jogador. `kind`: car | ped | prop | world | moto; `speed` em m/s.
signal player_crashed(kind: StringName, speed: float, other: Node)
## Pedestre foi atingido (por qualquer veículo).
signal pedestrian_hit(ped: Node3D, vehicle: Node3D, speed: float)
## Radar fotografou um veículo.
signal speed_camera(vehicle: Node3D, kmh: float, limit: float)
signal session_started(session: Node)
signal session_finished(report: Dictionary)
## O progresso do aluno mudou.
signal student_changed()
## Aviso curto na tela.
signal toast(text: String)
signal camera_shake(amount: float)

@warning_ignore_restore("unused_signal")
