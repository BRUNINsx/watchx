class_name SurfaceFx
extends RefCounted
## O que cada chão solta e guarda. `tone`: cor da marca no skid.gdshader
## (0 borracha, 1 areia, 2 neve, 3 terra). `print`: força da pegada e do sulco.
## `dust`: quanta poeira levanta; `bits`: torrões, lascas de grama ou flocos.

const TABLE := {
	"asphalt": {"tone": 0, "print": 0.0, "dust": 0.22, "bits": 0.0, "tint": Color(0.80, 0.78, 0.74, 0.7)},
	"dirt": {"tone": 3, "print": 0.34, "dust": 1.0, "bits": 0.5, "tint": Color(1.08, 0.84, 0.62), "bit": Color(0.42, 0.28, 0.18)},
	"sand": {"tone": 1, "print": 0.55, "dust": 0.85, "bits": 0.7, "tint": Color(1.2, 1.04, 0.80), "bit": Color(0.86, 0.72, 0.50)},
	"snow": {"tone": 2, "print": 0.62, "dust": 0.7, "bits": 1.0, "tint": Color(1.3, 1.32, 1.35), "bit": Color(0.96, 0.98, 1.0)},
	"grass": {"tone": 3, "print": 0.12, "dust": 0.25, "bits": 0.8, "tint": Color(0.72, 0.70, 0.50), "bit": Color(0.32, 0.50, 0.18)},
	"ice": {"tone": 2, "print": 0.0, "dust": 0.25, "bits": 0.4, "tint": Color(0.92, 0.97, 1.0), "bit": Color(0.85, 0.94, 1.0)},
	"water": {"tone": 0, "print": 0.0, "dust": 0.0, "bits": 0.0, "tint": Color(0.85, 0.93, 0.97), "splash": 1.0},
}


static func of(surface: String) -> Dictionary:
	return TABLE.get(surface, TABLE["asphalt"])
