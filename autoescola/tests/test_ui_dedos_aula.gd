extends TestBase
## A primeira aula do carro e a da moto, conduzidas só pelos controles da tela.


func t_primeira_aula() -> bool:
	await process_frame
	var r: Variant = load("res://tests/dedos_run.gd").new().setup(self)
	for v: Array in [["hatch_manual", "B", "b_preparar"], ["sedan_auto", "B", "b_preparar"], ["moto_street", "A", "a_equipar"]]:
		await r.first_lesson(v[0], v[1], v[2])
	return true
