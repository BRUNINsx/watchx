# NoteX — Relatório de testes e qualidade (Agente 5)

Data: 22/12/2026 · build web `luminote-game@0.1.0` · APK `NoteX-0.1.0.apk` (release).

## 1. Ambiente

| Item | Valor |
|---|---|
| Máquina | Linux x86-64, 4 vCPU, 15 GB RAM, **sem GPU** e sem emulador Android |
| Navegador | Chromium 158.0.8127.88 headless (Playwright 1.63.0) |
| GL | ANGLE + **SwiftShader** (software): FPS e ms de quadro são **pessimistas** (≈ 10–20× mais lentos que uma GPU móvel) |
| Node / Vite / Vitest / TypeScript | 22.23.5 / 6.4.6 / 2.1.9 / 5.9.3 |
| Android | SDK local, Gradle (via `android/build-apk.sh`), assinatura com a chave local de release |
| Servidor de teste | `e2e/serve.mjs` (Vite dev **sem HMR**, para edições não recarregarem a página durante a suíte) |

Flags do Chromium: `--use-gl=angle --use-angle=swiftshader --enable-unsafe-swiftshader --ignore-gpu-blocklist --autoplay-policy=no-user-gesture-required --enable-precise-memory-info --js-flags=--expose-gc`.

## 2. Scripts (em `game/e2e/`, saídas em `game/e2e/out/`, ignorado pelo git)

| Script | O que faz | Duração |
|---|---|---|
| `lib.mjs` | servidor, launch, `bootToHome`, `go(screen)`, espera de transições, lista de viewports | — |
| `detect.mjs` | **detector de layout** dentro da página: texto truncado (scroll > client com clip/ellipsis/line-clamp; placeholder de input medido com canvas), recortado por ancestral que não rola, fora da tela, **sobreposição** de textos/controles (com hit-test para modais), **alvos de toque < 44 px** (sonda real com `elementFromPoint` ±21,5 px — conta extensores `::after` e recortes), DOM velho | — |
| `layout.mjs` | tour de todas as telas × 10 viewports com screenshots e relatório (`--sizes=`, `--only=`, `--no-shots`) | ≈ 3,5 min / viewport |
| `gameplay.mjs` | jogadas automáticas com **entrada sintética no instante exato** (ponteiro ou teclado; espera ativa no relógio do jogo), verificação de cada julgamento, fórmulas, tela de resultado, recorde | ≈ 15 min |
| `lifecycle.mjs` | mapeamento de faixas 6K, multi-touch, pausa (`luminote:pause-request`, `visibilitychange`, `blur`), contagem, reiniciar, sair, 2ª música, vazamento de ouvintes, heap em 8 jogadas | ≈ 2 min |
| `nav.mjs` | todos os botões da home, voltar (botão / Esc / `__luminoteBack()`), DOM velho, persistência, armazenamento corrompido, cota cheia | ≈ 2 min |
| `sync.mjs` | sincronia áudio/vídeo: amostra `renderer.vMs` × relógio de áudio a cada quadro e mede o instante em que cada nota cruza a linha | ≈ 2 min |
| `perf.mjs` | mocks de `LuminoteNative.getDisplayInfo` (60…165 Hz), chips de FPS oferecidos, pedidos `setPreferredRefreshRate`, simulação do pacing (`shouldRender`), autoplay de 60 s no chart mais pesado | ≈ 8 min |
| `run-all.mjs` | `npm run e2e` (tudo) · `npm run e2e -- --quick` · `--only=nav,sync` | ≈ 60 min / 10 min |
| (existentes) `smoke.mjs`, `tests/browser/audio-check.mjs`, `npm test` | smoke do lead, verificação do motor de áudio, testes unitários | |

## 3. Layout em telas reais (o mais importante)

Viewports (CSS px, paisagem): **780×360, 800×360, 851×393, 915×412, 932×430** (celulares, `isMobile`+`hasTouch`), **1024×768, 1280×800** (tablets), 1280×720, **1920×1080, 2400×1080**.

Estados por viewport (49): título · home · biblioteca (geral + cada música × cada dificuldade = 11, busca, busca vazia) · jogo 4K e 6K (intro, HUD, pausa, contagem) · resultados (com erros + novo recorde, AP + recorde anterior, pior que o recorde, demonstração) · recordes (vazio e com 10 recordes) · personalização (5 abas) · configurações (6 seções + calibração rodando) · créditos + modal da licença OFL · editor (início + edição: Notas, Tempo, Chart, Arquivo).

### Resultado final (após as correções)

| Viewport | Estados | Problemas (texto cortado / sobreposição / fora da tela) | Alvos < 44 px |
|---|---|---|---|
| 780×360 | 49 | **0** | 2 (editor, aba Chart: chips "Fácil"/"Normal" com 40 px de altura útil) |
| 800×360 | 49 | **0** | 2 (idem) |
| 851×393 | 49 | **0** | 2 (idem) |
| 915×412 | 49 | **0** | 2 (idem) |
| 932×430 | 49 | **0** | 2 (idem) |
| 1024×768 | 49 | **0** | 0 |
| 1280×720 | 49 | **0** | 0 |
| 1280×800 | 49 | **0** | 0 |
| 1920×1080 | 49 | **0** | 0 |
| 2400×1080 | 49 | **0** | 0 |

Antes das correções (1ª varredura, 780×360 → 1280×800): **~210 problemas** e **~130 alvos pequenos** — ver §8.

"Menores" que sobram (não visíveis, aceitos): glifos com descendentes 1–4 px maiores que a caixa de `line-clamp` (vis ≥ 0,9), ícones de estrela 1 px recortados nas abas de dificuldade, e a linha "título japonês · artista" da lista da biblioteca, que usa reticências de propósito.

## 4. Jogabilidade e julgamentos (`gameplay.mjs`, `lifecycle.mjs`)

A entrada é disparada por **espera ativa** no relógio do jogo (`clock.perfToSongMs(performance.now())`) e enviada como `PointerEvent` na superfície (centro da faixa) ou `KeyboardEvent` (D F J K / S D F J K L). Precisão do disparo: p50 0,05–0,09 ms, p99 0,1–0,4 ms. Janelas: Perfect ±42, Great ±83, Good ±108, Bad ±150 ms; cauda de hold ×1,5.

| Jogada | Chart | Entrada | Esperado | Resultado |
|---|---|---|---|---|
| perfect-4k | Yozakura Signal Expert (4K, 664 notas, 694 julgamentos com caudas) | toque | tudo Perfect, 1.000.000 | ✅ 694 P · 1.000.000 · SSS · AP |
| perfect-6k | Hyperlane 2099 Master (6K, 912 notas, 110 acordes) | toque | tudo Perfect | ✅ 921 P · 1.000.000 |
| mixed-6k | Hoshizora Orbit Hard (6K) | toque, ciclo de 10 tipos* | cada nota = julgamento planejado; placar = fórmula | ✅ 204/102/97/49/56 · 604.701 · D — **todas as notas** iguais ao planejado |
| mixed-4k-kb | Yozakura Normal (4K) | **teclado** | idem | ✅ 131/59/43/25/31 · 634.986 · C |
| second | Yozakura Normal | teclado | novo recorde + "recorde anterior" | ✅ "+365.014 · Recorde anterior 634.986" |
| demo | Hoshizora Easy (autoplay) | — | não salva recorde | ✅ "Demonstração — recorde não salvo", recordes inalterados |
| offset+60 | Yozakura Easy (16 notas) | toque +60 ms | Great | ✅ 16 Great |
| offset+100 | idem | +100 ms | Good | ✅ 16 Good |
| offset+130 | idem | +130 ms | Bad | ✅ 16 Bad |
| offset-none | idem | nenhuma | Miss | ✅ 17 Miss (inclui cauda) |
| audio-offset+40 | Hoshizora Normal | +40 ms com offset de áudio +40 | Perfect | ✅ 17 Perfect |

\* ciclo: perfect, +60 (great), +100 (good), +130 (bad), −60 (great), miss, **toque 200 ms antes (ignorado) e depois acerto**, −95 (good), −30 e +35 (perfect). Holds: soltar no fim (Perfect), soltar 100 ms antes (Great), 300 ms antes (Miss), segurar 250 ms além (Perfect).

Verificado em cada jogada: julgamento de cada cabeça e cauda; `score/accuracy/maxCombo/rank/stars/FC/AP` = fórmulas de referência reimplementadas no teste (`round(900000·Σv·w/Σw + 100000·maxCombo/total)`, hold = 2 objetos, nota grande peso 2); números da tela de resultado (placar, rank, precisão, combo, barras de julgamento); recorde salvo / anterior exibido / demo não salvo. **11/11 OK, 0 erros de página.**

| Ciclo de vida (`lifecycle.mjs`, 915×412) | Resultado |
|---|---|
| x → faixa em toda a largura no 6K (pixel a pixel, inclusive 1 faixa de margem nas bordas) | ✅ 0 divergências |
| 6 toques simultâneos acendem as 6 faixas e soltam | ✅ |
| `luminote:pause-request` pausa, abre o menu, relógio congelado | ✅ (Δ 0 ms em 1,5 s) |
| Contagem 3-2-1 e retomada sem salto | ✅ (salto 0,1 ms) |
| `visibilitychange` oculto → pausa + AudioContext suspenso; visível → contexto volta, jogo segue pausado com menu | ✅ |
| `blur` da janela pausa | ✅ |
| Reiniciar: relógio volta ao início, placar zerado | ✅ |
| Sair: volta à biblioteca, `activePlay()` = null, sem voz de música | ✅ |
| Ouvintes de `window`/`document` iguais aos de antes (CDP `getEventListeners`) após sair e após 8 jogadas | ✅ sem vazamento |
| 2ª música depois da 1ª toca normalmente | ✅ |
| Heap após GC em 6 jogadas seguidas (MB) | ✅ 8,5 · 7,8 · 7,7 · 7,7 · 7,7 · 7,8 (estável) |

## 5. Sincronia áudio/vídeo (`sync.mjs`, `audio-check.mjs`)

Para cada quadro desenhado, o teste guarda `performance.now()`, o tempo usado pelo renderer (`vMs`, vindo de `PlayFrame.visualMs`) e o relógio de áudio no início do quadro. O cruzamento de cada nota com a linha de acerto (z = (timeMs − vMs)/approach muda de sinal) é interpolado entre os dois quadros e convertido para tempo da música.

| Chart (35 s autoplay) | Offset visual | Quadros | Notas medidas | Erro de cruzamento (média / \|p95\| / \|máx\|) | vMs − relógio | z na GPU = fórmula | Não monotônico |
|---|---|---|---|---|---|---|---|
| Hyperlane Master 6K (low) | 0 | 1775 | 174 | +0,55 / 0,84 / 2,16 ms | −0,31 ms | 8513/8513 | 0 |
| Yozakura Expert 4K (high) | 0 | 1449 | 112 | +0,59 / 0,95 / 1,49 ms | −0,37 ms | 4753/4753 | 0 |
| Hoshizora Hard 6K (low) | **+30** | 1622 | 72 | **−29,8** / 29,9 / 30,0 ms (esperado −30) | −0,26 ms | 3790/3790 | 0 |

Conclusão: as notas cruzam a linha **no instante do relógio de áudio (< 1 ms em média)**; o offset visual desloca exatamente o que promete. Os ~0,5 ms são o intervalo entre o `tick()` e o início do quadro. O que **não** dá para medir aqui: a latência real de saída de áudio e de apresentação da tela no aparelho (ver §9).

`node tests/browser/audio-check.mjs`: **20/20 PASS** (pausa congela, retomada contínua < 2 ms, suspend/resume, metrônomo alinhado < 2 ms, prévias, menu, duck, sfx).

## 6. Navegação e persistência (`nav.mjs`) — 28/28 OK

- Título → home com toque; os 6 blocos da home abrem a tela certa (biblioteca, recordes, personalização, configurações, editor, créditos).
- Voltar por **botão da barra, Esc e `window.__luminoteBack()`** em todas as telas volta à home; após cada transição há 1 tela montada, nenhum modal aberto, sem `data-transitioning`.
- Cartão "Jogar" → biblioteca → jogo; Esc no jogo pausa; voltar na pausa inicia a contagem; "Sair" volta à biblioteca e libera o controlador.
- Na home, o 1º "voltar" mostra o aviso de saída e a home continua.
- Configurações (velocidade, offsets, modo, FPS, tema, acessibilidade) persistem após recarregar, com as classes de tema/acessibilidade aplicadas; favoritos e recordes persistem.
- Armazenamento corrompido: settings lixo / tipos errados → padrões; recordes lixo **com backup** → restaura do backup; sem backup → começa vazio sem quebrar; estrutura errada; tudo corrompido; **cota cheia** ao salvar não derruba o app.

## 7. Desempenho (`perf.mjs`)

### 7.1 Taxa de atualização (mock de `LuminoteNative.getDisplayInfo`)

Chips de "Alvo de FPS" oferecidos (x = visível mas desabilitado pelo modo) e Hz pedido em `setPreferredRefreshRate` (0 = "a mais alta"):

| Tela suportada | Economia | Equilibrado | Máximo |
|---|---|---|---|
| 60 | Auto 30 60 · pede 60 | Auto 30 60 · 60 | Auto 30 60 · auto→0 |
| 60/90 | 90(x) · sempre 60 | Auto 30 60 90 · auto→90 | auto→0, 90→90 |
| 60/90/120 | 90(x) 120(x) · 60 | até 120 · auto→120 | auto→0, 120→120 |
| 60/120/144 | 60 | 144(x) · auto→120 · **90→60** (sem modo 90) | 144→144 · auto→0 |
| 60/90/120/144/165 | 60 | 144(x) 165(x) · auto→120 | 165→165 · 144→144 · auto→0 |

Alvo 30 pede 60 Hz (divisor inteiro). Os pedidos seguem o modo (economia ≤ 60, equilibrado ≤ 120, máximo sem teto).

### 7.2 Pacing (`perf.shouldRender` alimentado com vsync sintético + ruído)

| Tela | Modo / alvo | FPS desenhado | Pedido |
|---|---|---|---|
| 60 Hz | equilibrado/auto | 60 | 60 |
| 90 Hz | equilibrado/auto | 90 | 90 |
| 120 Hz | equilibrado/auto | 120 | 120 |
| 120 Hz | economia/auto · equilibrado/60 | 60 (16–17 ms regulares) | 60 |
| 120 Hz | máximo/90 | 90 (mistura 8/16 ms — só até o painel trocar para 90) | 90 |
| 144 Hz | máximo/auto | 144 | 0 |
| 144 Hz | equilibrado/auto · máximo/120 | 120 | 120 |
| 144 Hz | máximo/60 | 60 | 60 |
| 165 Hz | máximo/auto | 165 | 0 |
| 165 Hz | máximo/144 | 144 | 144 |
| 120 Hz | máximo/30 | 30 | 60 |

13/13 OK. (Bug corrigido: a estimativa de 165 Hz pelo rAF virava "180 Hz" — §8.)

### 7.3 Autoplay no chart mais pesado (Hyperlane 2099 Master 6K, cenário neon-city, 915×412 @ DPR 2,625)

Medido com SwiftShader (CPU desenhando os pixels): os FPS absolutos **não** representam um celular; servem para comparar modos e para ver a adaptação, o custo de CPU e a memória.

| Execução | Config | FPS médio (mín) | 1 % low | Alvo | Quadros perdidos | CPU JS/quadro | Heap início→fim (pico) | Escala de render | Qualidade final |
|---|---|---|---|---|---|---|---|---|---|
| battery (60 s) | economia · high | 21,6 (15) | 12 | 30 | 315 | 0,74 ms | 10,4→7,4 MB (12,6) | 0,55 → 0,55 (0 mudanças) | medium · partículas low |
| balanced (60 s) | equilibrado · high | 12,6 (7) | 6,7 | 30 | 1099 | 0,77 ms | 7,4→7,5 (8,5) | 0,8 → 0,5 (3) | high · low |
| max (60 s) | máximo · ultra | 7,2 (4) | 4 | 30 | 1477 | 0,93 ms | 7,5→7,5 (8,7) | 0,9 → 0,5 (4) | ultra · low |
| q-low (25 s) | equilibrado · low | **43,6** (31) | 20 | 60 | 393 | 0,46 ms | 7,5→7,1 (8,5) | 0,9 → 0,5 (4) | low · low |
| q-medium (25 s) | equilibrado · medium | 20,9 (13) | 10 | 30 | 439 | 0,52 ms | 7,1→7,1 (8,0) | 0,9 → 0,5 (4) | medium · low |
| q-high (25 s) | equilibrado · high | 12,9 (9) | 7,5 | 30 | 710 | 0,57 ms | 7,2→7,1 (8,0) | 0,8 → 0,5 (3) | high · low |
| q-ultra (25 s) | equilibrado · ultra | 6,5 (3) | 2,7 | 30 | 447 | 0,79 ms | 7,2→7,2 (8,1) | 0,9 → 0,5 (4) | ultra · low |

Leitura:
- **CPU de JS por quadro: 0,46–0,93 ms** no chart mais pesado (912 notas, 6 faixas). O gargalo aqui é só o raster por software. Em GPU real sobra margem para 120 Hz.
- **5 draw calls** por quadro em todas as qualidades.
- **Memória estável**: heap de 7–8 MB, sem crescimento em 60 s nem entre execuções (GC entre elas).
- **Adaptação funcionando**: com FPS abaixo do alvo, a escala desce até o piso 0,5 em 3–4 passos e as partículas vão para *low*. O modo economia já começa reduzido (escala 0,55, qualidade medium).
- **Alvo 30**: o rAF do headless roda a ~30 Hz, e a estimativa de taxa de tela leu "30 Hz". Num aparelho o alvo sai de `getDisplayInfo` (§7.1).
- 0 erros de página.

## 8. Bugs encontrados → corrigidos

| # | Onde | Correção (arquivo — uma linha) |
|---|---|---|
| 1 | Biblioteca: títulos "Yozaku…" | `ui/styles/screens.css` — `.lm-song__title` em até 2 linhas (line-clamp) em vez de reticências cedo |
| 2 | Biblioteca: "Chegada em" empurrado para fora | `screens.css` — `.lm-speed__head` com `flex-wrap` |
| 3 | Biblioteca: abas de dificuldade espremidas | `screens.css` — container query `diffs` (≤ 38rem) com layout compacto de 3 linhas |
| 4 | Biblioteca: busca "Buscar m" | `ui/strings.ts` + `ui/views/library.ts` — placeholder curto "Buscar" (aria-label completo mantido) |
| 5 | Biblioteca: pílulas BPM/duração/gênero estouravam a coluna central (BPM cortado) | `screens.css` — container query esconde o gênero quando a coluna é estreita |
| 6 | Biblioteca: "Demonstraç-ão" quebrado no meio da palavra / "Velocidad-e" | `screens.css` — coluna do toggle no tamanho do conteúdo, `overflow-wrap: break-word` |
| 7 | Biblioteca 16:9: colunas e botão JOGAR | `screens.css` — colunas 18,5rem/1fr/22rem e JOGAR compacto em celulares |
| 8 | Resultados: "1.000.000"/"100,00%" sobre o painel, "Tentar novamente" cortado | `ui/styles/play.css` — colunas `minmax(0,…)`, coluna de timing compacta em celulares |
| 9 | Resultados: "±0,0 ms0,0" (FAST/SLOW grudados no histograma) | `ui/views/results.ts` + `play.css` — FAST/SLOW numa linha própria `.lm-res__fs` |
| 10 | Resultados: barras de julgamento e selo "novo recorde" apertados; tablet 3:2 | `play.css` — container queries `jbars`/newrec e palco em grade no 3:2 |
| 11 | Recordes: "Charts concluídos" truncado (45 %), score "987.654" cortado, recentes "Hoshizora…" | `ui/styles/menus.css` — rótulos em 2 linhas, células com `auto-fill minmax(13,5rem)`, recentes sem capa e com mais largura no 16:9 |
| 12 | HUD: selo de dificuldade encolhia até 0 px ao lado de "Demonstração" | `play.css` — `.lm-hud__badges` com wrap e filhos `flex: none` |
| 13 | Pausa: "CONTINUAR" cortado em celulares | `play.css` — botões da pausa no tamanho do conteúdo |
| 14 | Home: descrições dos blocos cortadas (celulares e 2400×1080) | `screens.css` — blocos compactos em `max-height:520px` e `min-aspect-ratio:2/1` |
| 15 | Créditos: "Ver licença" cortado | `menus.css` — o botão não encolhe (`flex: none`) |
| 16 | Configurações › Calibração: "INICIAR CALIBRAÇÃO" estourava no 16:9 | `menus.css` — padding/tracking menores no botão |
| 17 | Alvos < 44 px: chips de gênero (33 px), busca (34), favoritar (36 de largura), opções de segmentado (38) | `screens.css`, `ui/styles/components.css` — extensores `::after` de 44 px, busca `max(44px, 3,4rem)` |
| 18 | Editor: campos "Nome do rascunho"/"Autor" esmagados (**17 px** em 780×360, 27 px em 1024×768) | `editor/editor.css` — filhos do painel rolável não encolhem; `.lme-input` sem `flex: 1` na coluna |
| 19 | Editor: controles < 44 px em celulares (`--tap × 0,8`), "SALVAR RASCUNHO" cortado, transporte saindo da tela em 2400×1080 | `editor.css` — piso de 44 px em `max-height:520px`, tracking menor, transporte compacto até 2,4:1 |
| 20 | Desempenho: 165 Hz estimado como 180 Hz (p10 do rAF com jitter) → alvo/pacing errados | `src/app/perf.ts` — quando o shell informa os modos, arredonda para o modo suportado mais próximo |
| 21 | **Android: build release quebrado** depois do commit da nova logo (splash do Android 12 apontava para `@drawable/ic_launcher_foreground`, que virou mipmap) | `android/app/src/main/res/values-v31/themes.xml` — `@mipmap/ic_launcher_foreground` |

Também corrigidos nos próprios testes: detector de layout (falsos positivos em conteúdo rolável, caixas de reticências, alvos parcialmente rolados), servidor sem HMR.

## 9. Bugs encontrados → NÃO corrigidos

| Severidade | Descrição |
|---|---|
| Baixa | Editor em celulares (780–932 px): primeira fileira de chips de dificuldade (aba Chart) tem 40 px de altura útil (a fileira de baixo sobrepõe 2 px do extensor). Botões de tipo de nota com 39–40 px de largura (51 de altura). |
| Baixa | Editor: nome do rascunho pré-preenchido fica cortado dentro do campo em 16:9 (o campo rola; é só cosmético). |
| Baixa | Em telas de 144 Hz sem modo 120 real, o alvo 120 gera intervalos 7/14 ms (judder) — o app pede 120 Hz e, no aparelho, o painel troca; só seria visível se o sistema recusar o pedido. |
| Info | 1ª varredura mostrou desvio máx. de 9,5 ms entre o disparo e o pretendido em 1 nota (perfect-6k): é o bot (um quadro do SwiftShader bloqueou a espera ativa), não o jogo — o julgamento usa `event.timeStamp` e continuou Perfect. |

| Baixa (renome) | Ainda aparece "Luminote" em dados das músicas: `author` dos 11 `.lnchart` ("Luminote Sound Lab", visível no campo Autor do editor e no `.lnchart` exportado), tag `artist` dos `.ogg` e o texto miúdo "LUMINOTE SOUND LAB" desenhado nas capas `cover.webp`. Não alterei (assets do agente de músicas / renome em andamento). |

Nenhum bug de julgamento, pontuação, recorde, pausa, sincronia, navegação ou persistência foi encontrado.

## 10. Build

| Verificação | Resultado |
|---|---|
| `npm test` (vitest) | ✅ 79/79 em 6 arquivos |
| `tsc --noEmit` | ✅ limpo |
| `npm run build` | ✅ `dist/index.html` 19,9 kB · JS 477 kB |
| `npm run smoke` | ✅ TUDO OK |
| `android/build-apk.sh` (release) | ✅ após a correção #21 · **8,6 MB** · `application-label: NoteX` · assinatura OK · minSdk 26 / target 35 |
| Músicas no APK (`unzip -l`) | ✅ `assets/game/songs/index.json`, 3 músicas (`audio.ogg`, `cover.webp`, `song.json`, 11 `.lnchart`) + `menu/theme.ogg` · 81 arquivos, 9,7 MB descompactado |

## 11. O que ainda precisa de aparelho real

- **Latência de toque** (touch → evento → julgamento) e se o `event.timeStamp` do WebView Android é fiel ao instante do toque.
- **Latência de áudio** real (saída Bluetooth/fone com fio/alto-falante) e validação da calibração com pessoas.
- **Taxas de atualização reais**: se `setPreferredRefreshRate` troca o modo do painel (90/120/144/165 Hz), VRR/LTPO, e o pacing com vsync de verdade.
- **GPU real**: FPS, 1 % low e escala adaptativa em aparelhos fracos/médios/topo (aqui é SwiftShader, sem GPU).
- **Térmica e bateria** em sessões longas (modo economia × máximo), estrangulamento térmico.
- Recortes (notch/câmera) e **safe areas** reais, barra de gestos, multi-janela, rotação.
- Multi-touch físico (mais de 6 dedos, palma), toques acidentais nas bordas.
- Ciclo de vida do Android: ligações, troca de app, tela apagada, foco de áudio.
