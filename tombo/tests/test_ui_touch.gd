extends TestBase
## Controles de toque. Casos em tests/ui/touch_cases.gd.


func t_touch() -> bool:
	return await (load("res://tests/ui/touch_cases.gd") as GDScript).new().run(self)
