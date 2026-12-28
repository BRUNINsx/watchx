class_name Layers
## Quem colide com quem. Os números são os bits das camadas de física do projeto.

const WORLD := 1            ## Rua, guia, prédio, poste: tudo que não se move.
const PROPS := 2            ## Cone e barreira soltos.
const VEHICLES := 4
const CHARACTER := 8        ## Pedestre em pé.
const RAGDOLL := 16         ## Pedestre caído.
const TRIGGER := 64

## Camadas VISUAIS. As câmeras comuns veem só os bits 0 a 19; daqui para cima, só quem
## pede. Os espelhos pedem, e o que é visto por um destes bits não entra no mapa de
## sombra deles (Quality.setup_sun).
const VIEW_WORLD := 1 << 9        ## O cenário: as luzes de poste pulam ele.
const VIEW_OWN := 1 << 10        ## O veículo do jogador, inteiro.
const VIEW_OWN_LITE := 1 << 21   ## O mesmo, em malha leve: o que os espelhos de fora mostram.
const VIEW_MIRROR := 1 << 22     ## Cenário visto pelos espelhos sem sombra própria.
const VIEW_COMMON := 0xFFFFF

const SOLID := 7                 ## Mundo, objetos e veículos: o que uma câmera ou sensor enxerga.
const MASK_PROP := 23            ## O mesmo, mais o pedestre caído.
const MASK_VEHICLE := MASK_PROP
const MASK_RAGDOLL := MASK_PROP
