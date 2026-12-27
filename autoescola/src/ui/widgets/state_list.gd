class_name StateList
## Pergunta o estado do processo numa placa com todos os DETRANs.


static func choose(host: Node, current: String) -> String:
	var p := Placard.make("Estado do seu processo", "", [[current, "Voltar", ""]], 0, 960.0)
	p.on_back = current
	var grid := Choice.make(Law.states().map(func(s: Dictionary) -> Array: return [s.id, s.name]), current, 3)
	grid.changed.connect(p.answer)
	Page.roll(p.extra).add_child(grid)
	p.extra.custom_minimum_size.y = 390
	p.show_on(host)
	return await p.answered
