class_name Layers
## Quem colide com quem. Os números são os bits das camadas de física do projeto.

const WORLD := 1            ## Rua, guia, prédio, poste: tudo que não se move.
const PROPS := 2            ## Cone e barreira soltos.
const VEHICLES := 4
const CHARACTER := 8        ## Pedestre em pé.
const RAGDOLL := 16         ## Pedestre caído.
const TRIGGER := 64

const SOLID := 7                 ## Mundo, objetos e veículos: o que uma câmera ou sensor enxerga.
const MASK_PROP := 23            ## O mesmo, mais o pedestre caído.
const MASK_VEHICLE := MASK_PROP
const MASK_RAGDOLL := MASK_PROP
