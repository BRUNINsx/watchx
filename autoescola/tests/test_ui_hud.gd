extends TestBase
## HUD com dedos de verdade: controles por veículo, eixos, alavanca, cabine, diálogo,
## pausa, prova oficial e editor de botões.


func _ui(what: StringName) -> bool:
	return await load("res://tests/ui_run.gd").new().setup(self).call(what)


func t_por_veiculo() -> bool:
	return await _ui(&"hud_por_veiculo")


func t_dedos() -> bool:
	return await _ui(&"hud_dedos")


func t_prova_oficial() -> bool:
	return await _ui(&"hud_prova_oficial")


func t_editor() -> bool:
	return await _ui(&"editor_de_botoes")
