extends "res://tests/ui/ui_cases.gd"
## Rolagem com o dedo: a lista anda, não clica sem querer, tem embalo e aceita toque.


func _swipe(at: Vector2, step: Vector2, count := 8) -> void:
	await touch(0, at, true)
	for i in count:
		await drag(0, at, at + step)
		at += step
	await touch(0, at, false)


func _list(sideways: bool, rows := 20) -> Dictionary:
	var s := TouchScroll.make(sideways)
	s.position = Vector2(40, 40)
	s.size = Vector2(400, 90) if sideways else Vector2(400, 400)
	root.add_child(s)
	var box := UiKit.box(not sideways, 4)
	s.add_child(box)
	var hits := []
	for i in rows:
		var b := UiKit.button("Item %d" % i, "", Vector2(150, 72))
		b.pressed.connect(func() -> void: hits.append(i))
		box.add_child(b)
	await frames(3)
	return {"s": s, "box": box, "hits": hits}


func t_list_follows_finger() -> bool:
	for sideways: bool in [false, true]:
		var l: Dictionary = await _list(sideways)
		var s: TouchScroll = l.s
		var tag := "faixa" if sideways else "lista"
		var step := Vector2(-15, 0) if sideways else Vector2(0, -15)
		var at := Vector2(300, 80) if sideways else Vector2(120, 300)
		await _swipe(at, step)
		var gone := s.scroll_horizontal if sideways else s.scroll_vertical
		check(gone >= 105 and l.hits.is_empty(), "%s: anda com o dedo (%d px) sem clicar %s" % [tag, gone, l.hits])
		s._speed = 0.0
		gone = s.scroll_horizontal if sideways else s.scroll_vertical
		await _swipe(at, Vector2(0, 6) if sideways else Vector2(15, 0))
		var still := s.scroll_horizontal if sideways else s.scroll_vertical
		check(still == gone, "%s: arrasto atravessado não rola" % tag)
		s.set_process(false)
		s._speed = 0.0
		l.hits.clear()
		await tap(_visible_button(s, l.box))
		check(l.hits.size() == 1, "%s: toque simples ainda escolhe" % tag)
		s.queue_free()
		await frames(1)
	return true


func _visible_button(s: Control, box: Control) -> Control:
	for b: Control in box.get_children():
		if s.get_global_rect().encloses(b.get_global_rect()):
			return b
	return null


func t_glide_and_catch() -> bool:
	var l: Dictionary = await _list(false, 60)
	var s: TouchScroll = l.s
	await _swipe(Vector2(120, 380), Vector2(0, -25))
	var at_release := s.scroll_vertical
	s._speed = 2000.0
	s._last_us = Time.get_ticks_usec()
	s.set_process(true)
	for i in 6:
		OS.delay_msec(16)
		await frames(1)
	check(s.scroll_vertical > at_release + 60, "embalo continua depois de soltar (%d -> %d)" % [at_release, s.scroll_vertical])
	await touch(0, Vector2(120, 200), true)
	var held := s.scroll_vertical
	await touch(0, Vector2(120, 200), false)
	await frames(4)
	check(s.scroll_vertical == held and l.hits.is_empty(), "tocar segura a lista e não escolhe nada")
	await _swipe(Vector2(120, 100), Vector2(0, 40), 200)
	check(s.scroll_vertical == 0, "para no começo")
	s.queue_free()
	return true


## Todas as telas do menu: rola se sobra conteúdo e nunca clica arrastando.
func t_every_menu_screen_scrolls() -> bool:
	tree.change_scene_to_file("res://src/ui/menu/main_menu.tscn")
	await frames(30)
	var menu: Variant = tree.current_scene
	var long := 0
	for id: String in menu.SCREENS.keys():
		menu.open(id)
		await frames(45)
		var screen: Node = menu.screen
		for n: Node in screen.find_children("*", "ScrollContainer", true, false):
			var s := n as TouchScroll
			check(s != null, "%s: a lista é TouchScroll" % id)
			if s == null or not s.is_visible_in_tree():
				continue
			var over := (s.get_child(0) as Control).size.y - s.size.y
			await _swipe(s.get_global_rect().get_center(), Vector2(0, -15))
			await frames(45)
			check(menu.screen == screen and is_instance_valid(s), "%s: arrastar não aperta nada" % id)
			if not is_instance_valid(s):
				break
			if over > 10.0:
				long += 1
				check(s.scroll_vertical >= minf(over, 100.0) - 6.0, "%s: rola (%d de %d)" % [id, s.scroll_vertical, over])
	check(long >= 3, "há listas compridas para provar (%d)" % long)
	return true
