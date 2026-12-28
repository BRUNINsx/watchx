extends TestBase
## Automático pelo toque: engatar, segurar no freio, acelerar, soltar e parar.


func t_automatico() -> bool:
	await process_frame
	var r: Variant = load("res://tests/dedos_run.gd").new().setup(self)
	for v: Array in [["sedan_auto", "B"], ["eletrico", "B"], ["suv_hibrido", "B"], ["onibus_urbano", "D"]]:
		await r.automatic(v[0], v[1])
	return true
