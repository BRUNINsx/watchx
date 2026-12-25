class_name Impact
extends RefCounted
## Relato único de uma colisão relevante. Áudio, partículas, pontuação e tremor
## de câmera leem o mesmo objeto; quem detecta a batida só emite `Events.impact`.

enum Kind { VEHICLE, BODY, PROP, PROP_BREAK, GLASS, PART_LOST, LANDING }

var kind: Kind
var position: Vector3
var normal := Vector3.UP
## Velocidade relativa na direção do contato (m/s).
var speed := 0.0
## Impulso em N·s.
var impulse := 0.0
## 0..1, já normalizado para efeitos (som, partículas, tremor).
var intensity := 0.0
## Material dominante: metal, wood, concrete, glass, flesh, plastic, rubber, dirt.
var material: StringName = &"concrete"
## Quem causou / sofreu (Vehicle, Actor, Prop ou null).
var source: Node3D
var other: Node3D
## Extra por tipo: BODY -> região do corpo; PROP_BREAK -> id do objeto; PART_LOST -> peça.
var tag: StringName = &""


static func make(k: Kind, pos: Vector3, spd: float, imp: float, src: Node3D = null, oth: Node3D = null) -> Impact:
	var i := Impact.new()
	i.kind = k
	i.position = pos
	i.speed = spd
	i.impulse = imp
	i.source = src
	i.other = oth
	i.intensity = clampf(spd / 25.0, 0.0, 1.0)
	return i
