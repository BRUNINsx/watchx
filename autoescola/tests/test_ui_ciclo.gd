extends TestBase
## Do cadastro à categoria E, só tocando no que a tela mostra. Ver ciclo_run.gd.


func t_comeca_por_b() -> bool:
	return await load("res://tests/ciclo_run.gd").new().setup(self).carreira("B")


func t_comeca_por_a() -> bool:
	return await load("res://tests/ciclo_run.gd").new().setup(self).carreira("A")
