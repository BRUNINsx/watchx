class_name Layers
## Camadas de física. Um corpo ESTÁ em `collision_layer` e ENXERGA `collision_mask`.

const WORLD := 1 << 0      ## Chão, prédios, postes.
const PROPS := 1 << 1      ## Cones, balizas e outros objetos soltos.
const VEHICLES := 1 << 2
const CHARACTER := 1 << 3  ## Cápsula do pedestre.
const RAGDOLL := 1 << 4
const TRIGGER := 1 << 6

const SOLID := WORLD | PROPS | VEHICLES
const MASK_PROP := WORLD | PROPS | VEHICLES | RAGDOLL
const MASK_VEHICLE := WORLD | PROPS | VEHICLES | RAGDOLL
const MASK_RAGDOLL := WORLD | PROPS | VEHICLES | RAGDOLL
