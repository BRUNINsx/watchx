extends TestBase
## Controles de toque. Casos em tests/ui/scroll_cases.gd.


func t_touch() -> bool:
	return await (load("res://tests/ui/scroll_cases.gd") as GDScript).new().run(self)
