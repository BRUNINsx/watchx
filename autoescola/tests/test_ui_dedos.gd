extends TestBase
## Toque múltiplo pelo caminho do aparelho, com o toque longo do Android: nenhum
## pedal pode ficar pisado depois que o dedo sai.


func _dedos() -> Variant:
	await process_frame
	return load("res://tests/dedos_run.gd").new().setup(self)


func t_pedais() -> bool:
	var r: Variant = await _dedos()
	for v: Array in [["hatch_manual", "B"], ["sedan_auto", "B"], ["eletrico", "B"], ["moto_street", "A"], ["scooter", "A"], ["caminhao_toco", "C"], ["onibus_urbano", "D"], ["carreta", "E"]]:
		await r.fuzz(v[0], v[1], 40)
	return true
