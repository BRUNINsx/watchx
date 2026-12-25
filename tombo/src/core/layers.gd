class_name Layers
## Camadas de física. Um corpo ESTÁ em `collision_layer` e ENXERGA `collision_mask`.

const WORLD := 1 << 0      ## Geometria estática do mapa.
const PROPS := 1 << 1      ## Objetos dinâmicos (caixas, barris, peças de construção).
const VEHICLES := 1 << 2
const CHARACTER := 1 << 3  ## Cápsula do personagem controlado.
const RAGDOLL := 1 << 4    ## Ossos físicos.
const DEBRIS := 1 << 5     ## Fragmentos e peças pequenas: só batem no mundo.
const TRIGGER := 1 << 6    ## Áreas de objetivo, zonas.
const INTERACT := 1 << 7   ## Áreas de interação (portas, cadeiras, veículos).

const SOLID := WORLD | PROPS | VEHICLES

## Máscaras prontas.
const MASK_PROP := WORLD | PROPS | VEHICLES | RAGDOLL
const MASK_VEHICLE := WORLD | PROPS | VEHICLES | RAGDOLL
const MASK_CHARACTER := WORLD | PROPS | VEHICLES
const MASK_RAGDOLL := WORLD | PROPS | VEHICLES | RAGDOLL
const MASK_DEBRIS := WORLD
