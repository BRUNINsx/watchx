# Arquitetura — Autoescola 3D

Godot 4.8, GDScript tipado, física Jolt, renderer `mobile`. Alvo: Android, horizontal,
60 FPS em aparelho intermediário. Frente de tudo = **-Z**, metros, km/h só na interface e na lei.

## Fluxo

`Game.start_session(cfg)` cria uma `Session` → `Session.build()` monta mapa, céu, veículo,
fiscalização, trânsito, pedestres, câmera, som, regra do modo e HUD → `mode.start()` →
`mode.finish(relatório)` → `Student.record_session` grava → menu abre o relatório
(`Game.last_report`).

Autoloads: `Events` (sinais globais), `Catalog` (data/*.json), `Save`, `Settings`, `Law`
(legislação), `Student` (progresso), `Controls` (toque + teclado + gamepad), `Quality`,
`Climate` (clima e hora), `Sfx`, `Voice`, `Game`.

Cada sistema da sessão é um Node com `setup(session: Session)`. Ele lê `session.net`,
`session.users`, `session.vehicle`, `session.config` e fala por `Events`. Caminhos fixos em
`Session.PARTS`. Se o arquivo não existir a sessão avisa e segue: dá para testar sozinho.

## Donos das pastas

| Área | Pastas |
|---|---|
| Direção (núcleo, lei, exame, aulas, câmera) | `src/core`, `src/law`, `src/exam`, `src/school`, `src/camera`, `src/world/road_*.gd`, `src/traffic/road_user*.gd`, `data/lei`, `data/lessons.json`, `data/theory.json`, `data/questions.json`, `docs` |
| Física de carro, moto e pesados | `src/vehicles/*.gd` (menos o visual), `data/vehicles.json` |
| Arte dos veículos | `art/vehicles`, `assets/vehicles`, `src/vehicles/visual` |
| Mundo | `art/world`, `assets/world`, `src/world` (menos `road_*.gd`), `data/maps`, `tools/world` |
| Trânsito e pedestres | `src/traffic` (menos `road_user*.gd`), `src/people`, `assets/people` |
| Interface | `src/ui`, `assets/ui`, `assets/fonts` |
| Clima e som | `src/env` (menos o estado em `climate.gd`), `src/audio`, `assets/audio`, `assets/sky`, `art/audio` |

Testes: `tests/test_<area>_*.gd`. Quem precisa mudar um contrato fala com a direção.

## Veículo

- `SimVehicle` (src/vehicles/sim_vehicle.gd) é o contrato. Origem no chão, entre os eixos.
- `vehicle_factory.gd`: `static build(id) -> SimVehicle` a partir de `data/vehicles.json`.
- `src/vehicles/visual/vehicle_visual.gd` (`class_name VehicleVisual extends Node3D`):
  - `static create(vehicle_id: String, detail: int) -> VehicleVisual` — detail 0 = jogador (com interior), 1 = trânsito perto, 2 = longe.
  - `meta: Dictionary` — medidas do modelo (abaixo), também em `static meta_of(vehicle_id)`.
  - `set_wheels(steer: float, spin: PackedFloat32Array, travel: PackedFloat32Array)`, na ordem de `meta.wheels`.
  - `set_lights(head: int, brake: bool, reverse: bool, blink: int, hazard: bool)` — pisca sozinho a 90 ciclos/min.
  - `set_steering_wheel(angle)`, `set_needles(kmh, rpm)`, `set_wiper(mode)`, `set_door(name, open 0..1)`, `set_lean(rad)` (moto), `set_look(look: Dictionary)` (cor, rodas, acessórios da garagem), `set_school(on)` (faixa amarela AUTOESCOLA), `trailer: Node3D` (conjunto articulado: visual do reboque separado).
  - `part(name) -> Node3D`: `cabin`, `eye`, `wheel`, `mirror_l`, `mirror_r`, `mirror_c`, `driver_seat`, `instructor_seat`, `needle_speed`, `needle_rpm`.
- `assets/vehicles/<model>.json` (gerado junto com o GLB): `{size:[L,A,C], wheels:[{name,pos:[x,y,z],radius,width,steer,drive,trailer?}], eye:[x,y,z], instructor_eye, seats:[[x,y,z]...], cg_hint:[x,y,z], hitch?:[x,y,z], trailer?:{size, wheels, kingpin}, doors:[...], tris:{0:n,1:n,2:n}}`. A física lê daqui as rodas; se faltar, usa `size`.
- `src/vehicles/vehicle_pilot.gd` (`class_name VehiclePilot`): pilota pelos PEDAIS (embreagem e marchas de verdade): `target_speed` (m/s), `target_point`, `reverse`, `drive(vehicle, delta)`. Usado pela demonstração do instrutor e pelos testes que fazem provas inteiras.

## Cabine em primeira pessoa — `src/cabin`

O jogador mexe nas peças com o dedo; nenhum botão "conclui" um ajuste.

- `Cabin` (`session.cabin`, filho do veículo): gestos, foco e animação das peças. `touch_began/moved/ended(pos, dedo)`,
  `ids()`, `items()` (lista de preparação com dica), `focus(id)`, `unfocus()`, `actions()`/`act(id, dt)` (ajuste fino),
  `hint()`, `hot`. `auto(id)` conclui sem gesto e só serve a robôs e testes.
- `CabinState`: banco (trilho, altura, encosto), altura da pessoa, ângulo de cada espelho. Calcula o olho, se o pé
  alcança o pedal e o que cada espelho mostra; daí saem `seat_adjusted` e `mirrors_adjusted`, que a fiscalização lê.
- `MirrorGlass`: reflexo real. Câmera no olho refletido, com recorte deslocado para a borda do vidro. Um espelho
  redesenha por quadro, conforme `Quality.mirror_count()`; o que está em foco redesenha sempre.
- `SeatBelt`: fita da coluna ao fecho, presa só no clique. `GearGate`: grade em H ou linha P-R-N-D.
- O vidro lê o bloco `cabin` do JSON do modelo: `mirrors{c,l,r:{pos,size,yaw,pitch,round}}, belt{top,anchor,buckle}, hip, pedals, seat_range`.
- No exame e na primeira aula o carro vem desajustado. Depois, cada modelo guarda o ajuste da pessoa (`cabine.json`).

## Malha viária — `data/maps/<id>.json`

Carregada por `RoadNet`. Coordenadas em metros, `[x, y, z]`; `yaw` em rad em torno de Y (0 = olhando para -Z).

```
{
 "lanes": [{"id":0,"road":"Rua das Acácias","pts":[[x,y,z],...],"width":3.3,"limit":40,
            "kind":"drive|bus|bike","left":-1,"right":-1,"opposite":3,
            "change_left":false,"change_right":false,"next":[5,6],"junction":-1,
            "turn":"straight|left|right|uturn","one_way":false,"overtake":false}],
```
`id` = posição na lista. `pts` no eixo da faixa, no sentido do trânsito (mão direita), passo ≤ 6 m em
reta e ≤ 1,5 m em curva. Conversões dentro do cruzamento são faixas com `junction` ≥ 0 e `turn`.
Conversão proibida por placa simplesmente não existe como faixa.
```
 "stops": [{"lane":0,"s":48.2,"control":"stop|yield|light|none","group":"A1","junction":0}],
```
Linha de retenção (posição do para-choque). `s` a partir do começo da faixa.
```
 "junctions": [{"id":0,"center":[x,y,z],"radius":12,"control":"light|stop|yield|none|roundabout"}],
 "lights": [{"junction":0,"offset":0,"phases":[{"groups":["A1"],"green":14,"yellow":3,"all_red":2}],
             "heads":[{"pos":[..],"yaw":..,"group":"A1","kind":"car|ped"}]}],
```
Grupo de pedestre `P...` entra na fase em que os carros daquela faixa estão no vermelho.
```
 "crosswalks": [{"a":[..],"b":[..],"width":4,"lanes":[[0,45.1],[3,12.0]],"group":"P1 ou vazio","school":false}],
 "walk": {"nodes":[[x,y,z]],"edges":[[0,1,"side"],[1,2,"cross",0]]},
```
`edges` na calçada (`side`) ou na faixa de pedestres (`cross`, índice em crosswalks).
```
 "parking": [{"id":"baliza_carro","pos":[..],"yaw":..,"len":5.9,"width":2.6,"kind":"parallel|perp|angle",
              "reserved":"","lane":12,"side":2.4,"curb":"right","free":true}],
```
`pos` = centro da vaga, `yaw` = para onde aponta a frente do veículo estacionado; `curb`: lado do meio-fio
(só paralela); `free` false = o mundo ou o trânsito põe um veículo parado ali.
```
 "zones": [{"kind":"school|hospital|yard|bus_stop|no_stopping|no_parking|driveway","rect":[x,z,w,d],"limit":30}],
 "signs": [{"code":"R-1","pos":[..],"yaw":..,"lane":0,"s":47.0,"value":null}],
 "spots": {"start":{"pos":[..],"yaw":..}, ...},
 "routes": [{"id":"b1","name":"Percurso 1","cats":["B","A"],"start":"exame_1","via":[faixas],"park":"vaga_e1","km":1.6}],
 "cameras": [{"lane":7,"s":80,"limit":60}],
 "courses": [{"id":"slalom","kind":"slalom","start":{"pos":[..],"yaw":..},
              "gates":[{"pos":[..],"yaw":..,"width":2.0}],"cones":[[x,y,z],...],
              "stop":{"pos":[..],"yaw":..,"len":3,"width":2} ou null}]
}
```
`gates`: portões cruzados em ordem no sentido do `yaw`. Os cones são criados pela aula (corpos soltos),
não pelo mapa; a pintura no chão é do mapa.

Superfícies: todo corpo estático do chão tem `set_meta("surface", &"asphalt|sidewalk|grass|dirt|cobble|bump")`.
Lombadas são relevo de verdade. Meio-fio de 15 cm com colisão (rampa curta, dá para subir e conta como infração).

### Lugares obrigatórios da `pista`
- spots: `start` (carro, via interna), `start_moto`, `start_pesado`, `recepcao`.
- parking: `baliza_carro` (paralela, 5,9 x 2,6 m), `perp_carro`, `perp_re`, `obliqua_carro`, `garagem` (perp com paredes, 6,0 x 3,0), `baliza_pesado` (18 x 3,8), `doca` (perp, 18 x 3,8, entrada de ré), `vaga_moto` (perp, 2,4 x 1,3).
- courses: `slalom` (moto, 5 cones a 3,5 m), `curvas` (sequência em S), `oito`, `prancha` (corredor reto de 0,6 m por 8 m pintado), `corredor` (reta estreita em baixa velocidade), `desvio`, `frenagem` (reta de 60 m com caixa de parada), `slalom_carro` (cones a 8 m), `ladeira` (sobe a rampa de 12%, caixa de parada no meio e portão no alto), `re_reta` (25 m de ré), `estreita` (passagem de 3,1 m para pesados), `curva_pesado` (curva de 90° ampla entre cones).
- Um circuito fechado de duas mãos com cruzamento de placa Pare, faixa de pedestres, uma rotatória pequena e um semáforo.

### Lugares obrigatórios da `cidade`
- spots: `start` (porta da autoescola), `exame_1..3`, `exame_pesado`, `exame_moto`.
- pelo menos 3 percursos para A/B/ACC (1,2 a 2 km), 2 para C/D e 1 para E, com `park` próprio do tamanho certo (veículo +50% de comprimento e largura). Cada um passa por ≥ 1 placa Pare e ≥ 1 faixa de pedestres e tem conversões para os dois lados; a parte difícil fica na segunda metade; sem via rápida, túnel, ponte, linha férrea ou rua sem saída (MBEDV).

## Trânsito e pedestres
- `TrafficSystem.setup(session)`: densidade em `config.traffic` (0..1); também controla os semáforos (`net.set_light`). API: `spawn_emergency()`, `clear_around(pos, raio)`, `count()`.
- `PeopleSystem.setup(session)`: densidade em `config.peds`. API: `make_wait_at(crosswalk_id)` (aula de preferência), `count()`. Cada um registra um `RoadUser`.
- `Human` (src/people/human.gd): `static create(look: Dictionary) -> Human`, `play(anim)`: `idle|walk|run|sit_drive|ride|talk`. Usado também por piloto da moto, instrutor e NPC.

## Modo e HUD
- `SessionMode.hud_state()` e o sinal `dialog(box)` estão descritos em `src/school/session_mode.gd`.
- Botões de preparação: `session.driver.prep_list()` / `do_prep(id)`. Painel: `driver.do_action(ação)`. Câmeras: `session.camera.set_view(id)`.
- No exame (`config.kind == "exame"`) o HUD não mostra dica, marcador no mundo, linha de percurso nem pontos durante a prova.

## Custo do quadro
`tools/perf.sh --map=cidade --at=start,exame_2` conta desenhos (alvo: 250 no preset médio, pico 400); `CPU=1` mede cada sistema.
Camadas visuais (`Layers.VIEW_*`): o espelho externo vê o próprio veículo em malha leve (`VIEW_OWN_LITE`) e a rua sem mapa de
sombra (`VIEW_MIRROR`); nenhuma câmera comum vê essas duas. Malha de pessoa criada dirigindo sai de um trabalhador (`Human.patient`).

## Relatório de sessão (dicionário salvo no histórico)
`{kind, cat, lesson, route, vehicle, map, state, climate, seconds, km, crashes, result, score (0..100),
points, max_points, infractions:[{id, art, gravity, weight, title, why, how, note, time}], comments:[texto], goals:[{text, ok}]}`

`result`: `concluida | incompleta` (aula), `aprovado | reprovado | nao_concluido | reagendado` (simulado/exame), `fim` (livre).
Exame teórico no histórico: `{kind:"teorico", cat, result, right, total, wrong:[ids]}`.
