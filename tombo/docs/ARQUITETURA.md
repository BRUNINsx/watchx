# TOMBO: arquitetura e contratos

Jogo 3D mobile (Android, paisagem) de ragdoll, destruição, veículos, parkour e sandbox.
Identidade: o **Instituto TOMBO** testa quedas e batidas com voluntários. Tom cartunesco e
brasileiro, sem sangue. Marca visual: alvo de crash-test, faixa de alerta, letra de placa.

## Por que Godot 4.8 e não Unity

O pedido prioriza Unity "salvo justificativa técnica sólida". A justificativa:

1. Unity exige ativar uma licença ligada a uma conta pessoal, e o ambiente onde o jogo é
   construído não tem essa conta. Nada poderia ser compilado nem testado, o que quebra a
   regra 9 ("não declare concluído sem testes").
2. Godot 4.8 exporta APK por linha de comando e roda a física sem tela, então cada sistema
   tem teste automático.
3. Física Jolt embutida (a mesma família usada em Horizon Forbidden West), com juntas,
   corpos contínuos e consultas de forma.
4. Licença MIT, sem royalties. APK vazio de ~26 MB.

Linguagem: GDScript tipado. C# no Android ainda é experimental no Godot.

## Rodar

```bash
godot --headless --path . --import      # uma vez, ou depois de mudar assets
tests/run.sh [filtro]                   # testes headless
tools/shot.sh --free=vila_tombo --at=1,3 --out=/tmp/x   # captura (ver tools/shot.gd)
godot --headless --path . --export-debug Android build/tombo.apk
```

## Pastas e donos

| Pasta | Sistema |
|---|---|
| `src/core/` | Eventos, catálogo, save, configurações, perfil, entrada, qualidade, fluxo |
| `src/character/` | Movimento, parkour, animação, ragdoll, emotes, câmera |
| `src/npc/` | Cabeça dos bonecos: percepção, sentimentos, falas, briga, socorro |
| `src/vehicles/` | Física veicular, dano, peças |
| `src/world/` | Mapas, objetos, destruição, interações |
| `src/sandbox/` | Physics Gun, ferramentas, construção, salvamento de cenas |
| `src/career/` | Pontuação, economia, fases, objetivos |
| `src/ui/` | Menu, garagem, loja, HUD, controles de toque |
| `src/audio/`, `src/fx/` | Som e partículas |
| `data/*.json` | Conteúdo (veículos, objetos, fases, emotes...). Conteúdo novo não mexe em código |
| `art_src/` | Scripts Blender que geram os modelos (ignorado pelo Godot) |

Scripts pequenos, uma responsabilidade. Acima de ~300 linhas, dividir.

## Autoloads

`Events` (sinais), `Catalog` (data/*.json), `Save` (arquivos), `Settings` (preferências),
`Profile` (progresso e dinheiro), `Controls` (entrada), `Quality` (gráficos e orçamento),
`Sfx` (som), `Fx` (partículas), `Game` (fluxo). Leia o arquivo: a API é curta e comentada.

## Contratos entre sistemas

- **Batida**: quem detecta emite `Events.impact.emit(Impact.make(...))` com `material`,
  `tag`, `source`, `other`. Som, partículas, câmera e pontuação só escutam. Emita no máximo
  um por corpo a cada ~0,08 s e só acima de ~1,5 m/s.
- **Dano por energia**: `Prop.take_hit(energia_J, pos, dir)`. `energia = 0.5 * massa_red * v²`.
- **Corpos dinâmicos** têm `teleport(xf)`, `serialize() -> Dictionary` (só tipos JSON),
  `apply_state(dict)` e `reset_physics_interpolation()` depois de mover na marra.
- **Interação**: `Interactable` (Area3D). O Actor acha o mais próximo e chama `interact(actor)`.
- **Entrada**: ler `Input` por ação e `Controls.move_vector()/steer()/consume_look()`.
  Botão de toque chama `Input.action_press/release`. Nunca ler tecla direto.
- **Interface**: cores, fontes e botões só por `UiKit`.
- **Partida**: `Game.gameplay` (`Gameplay`) cria e remove atores; regras ficam em `GameMode`.
- **Mapa**: raiz `GameMap`, pontos `Marker3D` nos grupos `spawn_player`, `spawn_vehicle`,
  `spawn_<nome>`. Precisa de WorldEnvironment e sol; chamar `Quality.setup_sun(sol, env)`.

- **Som e efeitos por gancho**: `Vehicle._ready` chama `Sfx.attach_vehicle(self)`. `Fx.burst(kind, pos, normal,
  intensity)` com kind: `dust, smoke, sparks, glass, wood, concrete, dirt, metal, confetti, stars`.
- **Entrar no veículo**: `Interactable` do carro chama `actor.enter_vehicle(self)`. O Actor se encaixa em
  `seat_node()`, chama `vehicle.set_driver(self)` e, se for o jogador, `Game.gameplay.set_control_target(vehicle)`.
  Batida forte sem cinto: o Vehicle chama `driver.exit_vehicle(velocidade_de_arremesso)`.
- **Aparência** (`look`): `skin, hair, hair_color, hat, face, top, top_color, bottom, bottom_color, shoes,
  shoes_color, height (0.9..1.1), build (0.9..1.15)`. Peças são ids de `cosmetics`; cores são "#rrggbb".
- **Painel do modo**: `GameMode.make_hud_panel()` devolve o Control que o HUD encaixa (Sandbox usa).
- **Zonas de fase**: `ZoneTrigger` com `zone_id`; objetos-alvo são `Prop` no grupo `alvo_<nome>`.
- **Melhorias**: `setup = {"upgrades": {slot: tier}, "paint": {...}}`, tier 1..n (0 = original). Slots: `motor,
  turbo, pneus, suspensao, freios, parachoque, aerofolio, blindagem, gaiola`. Chaves de `mods` (multiplicam):
  `engine_torque, grip, suspension_stiffness, brake_force, armor, mass, downforce`.

### Desempenho

- **Medir**: `tools/perf.sh render [--presets=low,medium] [--only=praca,pilha]` conta desenhos, triângulos e
  sombra por ponto do mapa; `tools/perf.sh cpu` dá o tempo da thread principal. `RENDER=gl_compatibility` troca o motor.
- **Presets** (`Quality.PRESETS`) fixam linhas desenhadas, não escala: o mesmo preset pesa igual em 720p e 1440p.
  "auto" passa por `DeviceProfile` (nome da GPU e memória); `DynamicResolution` desce só se a GPU for o gargalo.
- **Um desenho por objeto**: não há agrupamento automático no 3D nem no `_draw` da interface. Medidor novo
  desenha com `ShapeBatch`; objeto do mapa usa o material do mundo.
- **Sombra**: `Prop` só projeta perto (`Quality.shadow_range`); o personagem projeta uma malha única (`ShadowBody`).
- **Efeito ou shader novo** que não aparece no primeiro quadro: incluir em `WarmUp`, senão engasga ao surgir.

### Personagem (`src/character/`)

`Actor` só guarda o estado (`mode`) e passa o passo de física ao módulo da vez:

| Estado | Módulo | Sai para |
|---|---|---|
| CONTROLLED, EMOTE, STAGGER | `Locomotion` + `ActorHands` + `ActorInteraction` | parkour, ragdoll, assento |
| PARKOUR | `Parkour` escolhe; `ClimbPath` (salto por cima, subida), `LedgeHang`, `WallRun`, `LadderClimb` executam | controle, ragdoll |
| RAGDOLL | `Ragdoll` (16 corpos, 15 juntas 6DOF com motor); `RagdollReflex` escolhe pose e força; `RagdollBalance` tenta ficar em pé | `Recovery` (levanta, ou segue em pé se equilibrou) |
| RECOVERING | `Recovery` cruza a pose física com o clipe de levantar | controle |
| SEATED | `ActorInteraction` (banco ou veículo) | controle, ragdoll |

- `ActorIntent` é a única entrada: jogador, NPC e teste preenchem os mesmos campos.
- `ParkourSensor` mede (altura, espessura, espaço em cima e do outro lado); quem decide é o `Parkour`;
  quem se adapta à medida é o movimento. Pontos ficam no espaço do corpo tocado: vale em carro andando.
- Pose final, em ordem: `ActorAnimator` (AnimationTree) → `BodyModifier` (IK de pés e mãos, balanço de
  golpe, inclinação) → `RagdollModifier` (lê a pose como alvo dos músculos e escreve a física).
- Modelo: `art_src/humano/baixar.sh` traz o acervo CC0, `gerar.py` veste no esqueleto UAL2 e escreve
  `voluntario.glb` + `tex/`, `acessorios.py` ajusta as peças antigas, `montar_materiais.gd` cria `mat/`.
  Cada superfície do GLB leva o nome do material; a cor entra por instância (`humano.gdshaderinc`).
- `HitSensor`: o carro não enxerga a cápsula; o Actor vê o corpo rápido e vira ragdoll antes do contato.
- Conferir: `tests/run.sh "character|parkour"` mede; `tools/action_sheet.gd` mostra quadro a quadro.

### Locais da Vila Tombo usados pelas fases

| Fase | Spawn (grupo) | Zonas / alvos |
|---|---|---|
| `primeiro_tombo` | `spawn_ladeira_topo` (veículo) | pilha de caixas no fim da ladeira |
| `escadaria` | `spawn_escadaria_topo` (personagem) | escadaria longa; zona `escadaria_fim` |
| `boliche` | `spawn_boliche` (veículo) | 10 pinos gigantes no grupo `alvo_boliche` |
| `telhados` | `spawn_telhados` (personagem) | zonas `telhados_1`..`telhados_6`, `telhados_fim` |
| `grande_salto` | `spawn_mega_rampa` (veículo) | rampa com vão; zona `salto_pouso` |
| `demolicao` | `spawn_demolicao` (veículo) | pátio com 20+ destrutíveis no grupo `alvo_demolicao` |
| `martelos` | `spawn_martelos` (personagem) | corredor com martelos móveis; zona `martelos_fim` |
| `engavetamento` | `spawn_avenida` (veículo) | reta com carros parados (`Marker3D` `spawn_transito`, 6+) |

## Convenções físicas

Metros, quilos, segundos. Frente = **-Z**, cima = +Y. Gravidade 9,8. 60 passos por segundo com
interpolação ligada: física e movimento em `_physics_process`; em `_process` só visual, lendo
`get_global_transform_interpolated()`. Camadas em `Layers`:

| Camada | Está | Enxerga |
|---|---|---|
| WORLD | chão, prédios | |
| PROPS | caixas, peças | mundo, props, veículos, ragdoll |
| VEHICLES | carros | mundo, props, veículos, ragdoll |
| CHARACTER | cápsula | mundo, props, veículos (o carro NÃO enxerga a cápsula: o Actor detecta a aproximação e vira ragdoll antes) |
| RAGDOLL | ossos | mundo, props, veículos, ragdoll |
| DEBRIS | cacos | só mundo |

`collision_layer`/`mask` sempre por essas constantes. Corpo rápido e pequeno usa `continuous_cd`.

## Dados (campos por tabela)

- `vehicles`: `id, name, category, price, mass, model, desc, stats{speed,accel,grip,armor}` (0..1, para a
  loja) + parâmetros físicos do Vehicle System.
- `upgrades`: `id, slot, name, desc, tiers:[{price, label, mods:{param: multiplicador}}]`.
- `props`: `id, name, category, mass, health, material, model, ...`. Categorias: construcao, rampas,
  obstaculos, destrutiveis, decoracao, mecanismos.
- `maps`: `id, name, scene, price, desc, thumb`.
- `levels`: `id, name, map, price, vehicle, spawn, desc, objectives[], stars[3], reward`.
- `emotes`: `id, name, kind: danca|gesto|pose|reacao, clip, loop, icon`.
- `cosmetics`: `id, slot, name, price, ...`.
- `sounds`: `id, files[], volume, pitch_var, bus`.

## Arte

CC0 ou feita aqui. Modelos saem de scripts em `art_src/` com
`/opt/blender-venv/bin/python -I art_src/x.py` (módulo `bpy` 5.3) para `.glb`. Texturas CC0 do Poly
Haven (`dl.polyhaven.org`) a 1k no máximo. Registrar fonte e licença em `docs/CREDITOS.md`.
Orçamento: personagem até 18 mil triângulos, veículo até 22 mil, objeto comum até 1,5 mil.
Poucos materiais por objeto; repetido vai em MultiMesh ou malha única.
