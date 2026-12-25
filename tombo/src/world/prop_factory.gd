class_name PropFactory
extends RefCounted
## Cria objetos a partir de data/props.json (fundação).


static func create(id: String) -> Prop:
	if not Catalog.has("props", id):
		push_error("PropFactory: objeto desconhecido '%s'" % id)
		return null
	var p := Prop.new()
	p.setup(id)
	return p
