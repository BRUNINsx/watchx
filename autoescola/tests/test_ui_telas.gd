extends TestBase
## Cada tela do menu abre com aluno novo e aluno adiantado, todo botão visível faz
## algo, e o caminho cadastro -> matrícula -> aula -> relatório chega ao fim.


func _ui(what: StringName) -> bool:
	return await load("res://tests/ui_run.gd").new().setup(self).call(what)


func t_telas_aluno_novo() -> bool:
	return await _ui(&"telas_aluno_novo")


func t_telas_aluno_adiantado() -> bool:
	return await _ui(&"telas_aluno_adiantado")


func t_fluxo_ate_o_relatorio() -> bool:
	return await _ui(&"fluxo_ate_o_relatorio")
