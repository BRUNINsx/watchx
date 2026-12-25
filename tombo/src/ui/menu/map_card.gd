class_name MapCard
extends RefCounted
## Linha de mapa com a miniatura (quando o mapa tem) e a descrição.


static func make(def: Dictionary) -> RowButton:
	var row := RowButton.make(def.get("name", def.id), def.get("desc", ""), "", 96)
	var thumb := thumbnail(def, Vector2(112, 72))
	row._row.add_child(thumb)
	row._row.move_child(thumb, 0)
	row._row.offset_left = 12
	return row


## Foto do mapa, ou o pictograma sobre chapa quando não houver foto.
static func thumbnail(def: Dictionary, size: Vector2) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = size
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 1.0, 0))
	var path := String(def.get("thumb", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var t := TextureRect.new()
		t.texture = load(path)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(t)
	else:
		frame.add_child(UiKit.icon("mapa", size.y * 0.55, UiKit.YELLOW))
	return frame
