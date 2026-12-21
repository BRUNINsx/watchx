# Luminote — Arquitetura e contratos

> Nome provisório: **Luminote** (luz + nota). Jogo de ritmo mobile, Android primeiro, horizontal.

## 1. Decisões de tecnologia

| Camada | Tecnologia | Por quê |
|---|---|---|
| Núcleo de jogabilidade (`game/src/core`) | TypeScript puro (sem DOM) | Testável em Node (Vitest), portátil para Android, Windows e web. |
| Áudio (`game/src/audio`) | Web Audio API | Relógio de amostras (`AudioContext.currentTime` + `getOutputTimestamp()`), decodificação nativa de OGG, latência compensada. |
| Renderização (`game/src/render`) | WebGL2 próprio (sem engine) | Cenários procedurais em shaders, notas e partículas instanciadas (poucas draw calls), resolução adaptativa. |
| Interface (`game/src/ui`) | DOM + CSS (sem framework) | Menus premium com tipografia e animações por GPU (transform/opacity). |
| App (`game/src/app`) | TypeScript | Roteador de telas, salvamento, configurações, catálogo, ritmo de quadros e diagnóstico. |
| Android (`android/`) | Kotlin, Activity única com WebView | Tela cheia imersiva, paisagem, taxa de atualização alta (`preferredDisplayModeId`), vibração, botão voltar, arquivos. |
| Windows (futuro) | Mesmo `game/` dentro de Electron ou Tauri | Só muda a casca (`Platform`); a jogabilidade não muda. |

O motor do WebView do Android é o Chromium, o mesmo dos testes automatizados (Playwright) deste repositório.

## 2. Estrutura de pastas e responsáveis

```
luminote/
  docs/                      documentação (todos)
  game/                      núcleo do jogo (Vite + TypeScript)
    src/core/                Agente 2 — tipos, chart, timing, pontuação, sessão (sem DOM)
    src/audio/               Agente 2 — AudioEngine, relógio, efeitos sonoros
    src/game/                Agente 2 — PlayController (liga áudio + sessão + entrada)
    src/render/              Agente 3 — WebGL2, cenários, playfield, partículas
    src/ui/                  Agente 3 — telas, componentes, CSS, transições
    src/app/                 Agente 4 — app, roteador, storage, settings, biblioteca, plataforma, perf, loop
    src/contracts.ts         CONTRATO entre módulos (alterar só com coordenação)
    src/core/types.ts        CONTRATO de dados (alterar só com coordenação)
    public/songs/            Agente 2 (músicas e charts) + Agente 3 (capas)
    public/fonts/            Agente 3
    tests/                   testes unitários (Vitest)
    e2e/                     testes de ponta a ponta (Playwright) — Agente 5
  android/                   Agente 4 — casca Android (Gradle próprio, independente do app WatchX)
  tools/musicgen/            Agente 2 — sintetizador e composições originais
  tools/charts/              Agente 2 — geração/validação de charts
```

Regras para todos:
- Não editar arquivos de outro responsável. Precisa de algo? Use o contrato ou deixe uma nota em `docs/NOTES.md`.
- Sem dependências de runtime externas (só devDependencies já instaladas: vite, typescript, vitest; Playwright está pré-instalado no container).
- TypeScript `strict`. Sem alocações no caminho quente (loop de quadro, entrada, sessão): use pools e objetos reutilizados.
- Textos da interface em português do Brasil, centralizados em `src/app/i18n.ts` (chaves), para tradução futura.

## 3. Sincronização (o coração do jogo)

- **Fonte de verdade do tempo:** o relógio de áudio (`SongClock.nowMs()`), nunca a contagem de quadros.
- `songMs = (ctx.currentTime_no_alto_falante − inícioAgendado) × 1000 + audioOffset`, com o instante no alto-falante obtido por `getOutputTimestamp()`, ou por `currentTime − outputLatency` quando ele não existe. Correção de deriva suave (sem saltos para trás).
- **Entrada:** cada toque usa `event.timeStamp` (domínio `performance.now`). Ele é convertido para `songMs` por `perfToSongMs()`. O julgamento não depende de quando o quadro é desenhado.
- **Velocidade de rolagem ≠ BPM.** A nota desce em `approachMs = 4000 × 0,1^((speed − 1) / 11)`: 4 000 ms na velocidade 1, ~1 140 ms na 7 (padrão) e 400 ms na 12. Revisado após a pesquisa (docs/RESEARCH.md). A velocidade 1–12 é do jogador; com a opção ativa, multiplica-se pelo `speedMultiplier` do chart. O BPM só alimenta efeitos visuais sincronizados (pulsos, luzes).
- **Calibração:** `audioOffsetMs` (julgamento) e `visualOffsetMs` (desenho), separados, ajustáveis numa tela de calibração.

### Janelas de julgamento (± ms)

| Perfect | Great | Good | Bad | Miss |
|---|---|---|---|---|
| 42 | 83 | 108 | 150 | além de +150 ms (tarde) ou sem toque |

- Toques mais de 150 ms adiantados são ignorados: não consomem a nota e não quebram combo.
- Cada toque julga, entre as notas pendentes da faixa dentro da janela Bad, a de menor |erro| (evita *note lock* em sequências rápidas). Notas mais antigas que já passaram da janela Good no momento desse toque viram Miss.
- **Hold:** a cabeça é julgada no toque. A cauda é julgada na soltura, com janelas 1,5× mais largas (63/125/162/225 ms) aplicadas a `endTimeMs`, porque soltar no vidro é menos preciso. Soltar depois do fim conta Perfect; segurar até o fim completa automaticamente com Perfect; soltar mais de 225 ms antes do fim é Miss. Um hold vale 2 objetos de julgamento.
- Miss e Bad quebram o combo. Perfect, Great e Good mantêm.

### Pontuação

- Valor por julgamento: Perfect 1,0 · Great 0,75 · Good 0,5 · Bad 0,25 · Miss 0.
- Peso por objeto: `big` = 2, demais = 1.
- `score = round(900 000 × Σ(valor×peso)/Σ(peso) + 100 000 × maxCombo/total)`, máximo 1 000 000.
- `accuracy % = 100 × Σ(valor)/objetosJulgados`, sem peso.
- Rank pela precisão final: SSS ≥ 99,5 · SS ≥ 98 · S ≥ 95 · A ≥ 90 · B ≥ 80 · C ≥ 70 · D < 70.
- Estrelas de desempenho (0–5): 1 = concluiu · 2 = rank A ou melhor · 3 = S ou melhor · 4 = Full Combo (sem Miss nem Bad) · 5 = All Perfect.
- Estrelas de dificuldade do chart (`ChartRef.stars`): calculadas por `core/rating.ts` (densidade, picos, trocas de faixa, holds, número de faixas).

## 4. Fluxo de telas

```
boot → title (toque para começar; desbloqueia o áudio) → home
home → library (lista + detalhes + dificuldade + velocidade) → play → results → library | play (de novo)
home → records | customize | settings | editor | credits
```

O canvas WebGL fica fixo atrás do DOM e nunca é recriado. As telas trocam por transições (fade, slide, zoom, partículas) enquanto o cenário faz crossfade. O menu toca música própria. Na biblioteca a prévia da música selecionada abaixa (duck) a música do menu.

## 5. Catálogo inicial (originais do projeto)

Todas as faixas são compostas e sintetizadas por código (`tools/musicgen`), com licença do próprio projeto (`license.type = "original"`, verificada).

| id | Título | Gênero | BPM | Cenário | Charts (dificuldade → faixas) |
|---|---|---|---|---|---|
| `yozakura-signal` | Yozakura Signal (夜桜シグナル) | jpop (future funk) | 128 | `neon-city` (cidade japonesa à noite) | easy 4 · normal 4 · hard 4 · expert 4 |
| `hyperlane-2099` | Hyperlane 2099 | edm | 150 | `cyber-grid` (futurista) | normal 4 · hard 6 · expert 6 · master 6 |
| `hoshizora-orbit` | Hoshizora Orbit (星空オービット) | electronic (ambient/chill) | 100 | `cosmos` (espaço, nebulosa) | easy 4 · normal 4 · hard 6 |
| menu | Luminote Theme | ambient loop | 90 | `aurora-peaks` (montanhas, aurora, céu estrelado) | — |

Artista exibido: **"Luminote Sound Lab"**. Duração alvo: 1:45 a 2:15 por música. Áudio em OGG Vorbis, cerca de 160 kbps, 44,1 kHz, estéreo.

## 6. Identidade visual

- **Clima:** noites japonesas, neon, luz em vidro, céu estrelado, interfaces de jogo AAA. Original: nada de personagens, logos ou layouts copiados.
- **Paleta base:** noite índigo `#0B0820` · violeta `#2A1B5C` · ciano elétrico `#3CF2FF` · magenta sakura `#FF4FA3` · âmbar `#FFC46B` · branco-gelo `#EAF6FF`.
- **Notas (esquema padrão):** tap ciano (círculo) · alt magenta (quadrado) · small branco-gelo (círculo pequeno) · big âmbar (círculo grande com anel) · hold ciano→violeta (barra luminosa).
- **Julgamentos:** Perfect dourado-arco-íris · Great ciano · Good verde-menta · Bad laranja · Miss cinza-vermelho.
- **Tipografia** (OFL, empacotada localmente em `public/fonts`): títulos e logo em fonte geométrica larga; texto e números tabulares legíveis; acentos japoneses em subconjunto.
- **Movimento:** easing exponencial/back suave, 180–600 ms, só transform e opacity. "Reduzir movimento" corta parallax, tremor e partículas.

## 7. Desempenho

- Loop único `requestAnimationFrame` (Agente 4) chama `renderer.frame()` e `screen.update()`. O ritmo de quadros respeita o modo (bateria 60 · equilibrado até 120 · máximo até o limite da tela) e o alvo de FPS, sem passar do que o display oferece.
- No Android, a casca escolhe o modo de display com a maior taxa compatível com o modo de desempenho e informa ao JS as taxas suportadas.
- Qualidade adaptativa: se o tempo de quadro estourar o orçamento por cerca de 1 s, reduzir `renderScale` do cenário, depois partículas. Subir de volta com histerese.
- Diagnóstico opcional: FPS, 1% low, taxa do display, tempo de quadro, memória JS, quedas de quadro, latência de áudio.

## 8. Build e entrega

```
cd luminote/game && npm run build        # gera game/dist
cd luminote/android && ./build-apk.sh     # copia dist para assets e gera o APK
```

O projeto Android em `luminote/android` tem `settings.gradle.kts` próprio. Não interfere no app WatchX da raiz.

## 9. Pontos de integração (fábricas e DOM)

Cada módulo exporta uma fábrica fixa. O app (`src/app/app.ts`) monta tudo:

| Arquivo | Exporta | Responsável |
|---|---|---|
| `src/audio/index.ts` | `createAudioEngine(): AudioEngine` | Agente 2 |
| `src/game/index.ts` | `createPlayController(audio: AudioEngine, opts: PlayOptions): PlayController` | Agente 2 |
| `src/core/index.ts` | reexporta `parseChart`, `serializeChart`, `validateChart`, `approachMs`, `rateChart`, `TimingMap`, `GameSession`, `computeRank`, `computeStars` | Agente 2 |
| `src/render/index.ts` | `createRenderer(canvas: HTMLCanvasElement): Renderer` | Agente 3 |
| `src/ui/index.ts` | `installUi(): void` (CSS e fontes), `createScreens(ctx: AppContext): Partial<Record<ScreenId, Screen>>`, `createTransitionLayer(el: HTMLElement): TransitionLayer` | Agente 3 |
| `src/ui/strings.ts` | `uiStrings: Record<string, string>` (pt-BR) | Agente 3 |
| `src/app/*`, `src/main.ts`, `index.html` | app, roteador, loop, settings, storage, biblioteca, plataforma, perf, diagnóstico, i18n | Agente 4 |

```ts
// src/ui/index.ts
export interface TransitionLayer {
  /** Cobre a tela com a transição, roda `swap` (troca de telas) e revela. */
  run(kind: TransitionKind, swap: () => Promise<void>): Promise<void>;
}
```

O roteador faz: `transition.run(kind, async () => { await old.exit(to); old.unmount(); await next.mount(params); })` e depois `await next.enter(from)`.

DOM base (`index.html`, Agente 4):

```html
<canvas id="stage"></canvas>   <!-- WebGL fixo em tela cheia, nunca recriado -->
<div id="screens"></div>        <!-- o roteador monta screen.el aqui -->
<div id="overlay"></div>        <!-- camada de transição, toasts, modais -->
<div id="diag"></div>           <!-- diagnóstico (Agente 4) -->
```

Loop (Agente 4), uma vez por rAF quando `perf.shouldRender(now)`:
`screen.update?.(dt)` → `renderer.frame(dt, uniforms)` (nesta ordem). A tela de jogo chama `const f = ctrl.tick(); renderer.setPlayFrame(f)` dentro do `update`. O renderer, durante o jogo, desenha o playfield a partir do controller registrado em `beginPlay` e do último frame recebido. O renderer nunca chama `tick()`.

Ponte Android (`window.LuminoteNative`, Agente 4): `getDisplayInfo(): string(JSON)`, `setPreferredRefreshRate(hz: number)`, `vibrate(ms, amplitude0to255)`, `setKeepScreenOn(bool)`, `saveFile(name, mime, base64): boolean`, `exitApp()`, `getPowerInfo(): string(JSON)`. O botão voltar chama `window.__luminoteBack()` (retorna `true` se tratado).
