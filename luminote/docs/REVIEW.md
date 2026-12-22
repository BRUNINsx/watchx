# NoteX — Revisão independente (Agente 6)

Data: 22/12/2026 · branch `claude/modest-maxwell-n0fg3i` · base `95eea03` · método: `ponytail-review` + `ponytail-audit` aplicados a todo o `luminote/`.

Carga assumida: **um jogador por aparelho** (app local, sem servidor, sem rede — o manifesto nem pede `INTERNET`). "Escala" aqui significa: aparelho Android médio/fraco, sessões longas, 60–165 Hz, toques de 6 dedos.

## Veredito

**Pronto para a primeira entrega**, com as correções abaixo já aplicadas. O núcleo de ritmo está correto e bem testado: o relógio vem do áudio (não do quadro), as entradas são julgadas pelo `event.timeStamp`, offsets têm o sinal certo no julgamento, holds, pausa/retomada e fim da música funcionam. Achei e corrigi 4 bugs pequenos (1 de jogabilidade, 1 de sinal no offset visual, 1 de perda de dados no editor, 1 de injeção de HTML no editor) e apaguei código morto. O que sobra é de baixa severidade ou só dá para medir num celular.

O que eu verifiquei **rodando** (não só lendo):

| Verificação | Resultado |
|---|---|
| `npx tsc --noEmit` | limpo (antes e depois) |
| `npx vitest run` | 79/79 antes → **80/80** depois (1 teste novo de pausa durante hold) |
| `node ../tools/charts/validate.mjs` | 11 charts válidos |
| `npm run e2e -- --quick` (antes das correções) | 7/7 suítes OK (smoke, nav, lifecycle, sync, gameplay, perf, layout) |
| `npm run e2e -- --quick` (depois das correções) | 7/7 OK — ver §6 |
| Sondas próprias no `GameSession` (vitest descartável) | jack de 100 ms, hold sem soltar, cabeça perdida + toque tardio, contagem de julgamentos com holds — todos conforme a especificação |
| Teste novo contra o código antigo | falha no `HEAD` (cauda não julgada), passa com a correção |

## 1. Requisitos da primeira entrega

| Requisito | Estado | Evidência (arquivo · como verifiquei) |
|---|---|---|
| Menu principal premium e animado | ✅ | `ui/views/title.ts`, `ui/views/home.ts` + cenários WebGL `render/scenes/*`; e2e `smoke`/`layout` abrem e fotografam em 2 viewports, 0 problemas de layout |
| Seleção de músicas funcionando | ✅ | `ui/views/library.ts` (busca, gênero, dificuldade, prévia, favorito); e2e `nav` (biblioteca → jogo → sair) |
| ≥ 3 músicas demo | ✅ | `public/songs/{yozakura-signal,hyperlane-2099,hoshizora-orbit}` · `validate.mjs` |
| Uma música 4 faixas e uma 6 faixas | ✅ | Yozakura 4K (4 dif.), Hyperlane 4K/6K, Hoshizora 4K/6K · `validate.mjs` (coluna `lanes`) |
| Notas círculo e quadrado | ✅ | `app/settings.ts:31` (`circle`, `square`, `diamond`, `hexagon`, `bar`), padrão tap=círculo, alt=quadrado; shader em `render/playfield-shaders.ts` |
| Perfect/Great/Good/Bad/Miss | ✅ | `core/timing.ts` (±42/83/108/150 ms, cauda ×1,5) · `tests/core.test.ts`, e2e `gameplay` (offset +60/+100/+130/sem toque → Great/Good/Bad/Miss) |
| Combo e pontuação | ✅ | `core/scoring.ts` (900 000 × Σv·w/Σw + 100 000 × maxCombo/total) · `tests/session.test.ts`, e2e `gameplay` compara com fórmula reimplementada |
| Cenário animado (noite japonesa + futurista) | ✅ | `render/scenes/neon-city.ts` (cidade japonesa à noite, lanternas, sakura), `cyber-grid.ts` (horizonte futurista), `cosmos.ts`, `aurora-peaks.ts` |
| Efeitos sincronizados | ✅ | cenários recebem `beat/bpm` do `PlayFrame` (`render/index.ts:512`); efeitos por evento de julgamento (`render/index.ts:453`) · e2e `sync`: cruzamento das notas < 1 ms do relógio |
| Transições | ✅ | `ui/transitions.ts` (`fade`, `slide-left/right`, `zoom`, `particles`) · e2e `nav` |
| Tela de resultados | ✅ | `ui/views/results.ts` (rank, estrelas, barras, histograma, FAST/SLOW, sugestão de offset, novo recorde) · e2e `gameplay` lê os números da tela |
| Configurações básicas | ✅ | `ui/views/settings.ts` (jogo, áudio, calibração, desempenho, vibração, acessibilidade) · e2e `nav` (persistência após recarregar) |
| Modos economia/equilibrado/máximo | ✅ | `app/perf.ts`, `app/app.ts:165` · e2e `perf` (13/13 pacing) |
| FPS automático | ✅ | `perf.desiredDisplayRate()` + `LuminoteBridge.setPreferredRefreshRate` · e2e `perf` (60…165 Hz simulados) |
| Redução de partículas/efeitos | ✅ | `app/app.ts:172-183` (`reduceParticles`, `reduceEffects`, adaptativo) |
| Qualidade gráfica | ✅ | low/medium/high/ultra + escala de render · e2e `perf` |
| Overlay de diagnóstico | ✅ | `app/perf.ts` `DiagOverlay` (FPS, ms, latência, térmico, bateria) |
| Ranks D–SSS | ✅ | `core/scoring.ts:24` · `tests/core.test.ts` |
| Estrelas | ✅ | `computeStars` (0–5) + estrelas de dificuldade `core/rating.ts` |
| Recordes locais | ✅ | `app/storage.ts` (backup, validação por entrada, demo não salva) · e2e `nav` (armazenamento corrompido, cota cheia) |
| Velocidade de rolagem independente do BPM | ✅ | `core/speed.ts` (`approachMs` só depende da velocidade 1–12) |
| Licença por música | ✅ | `song.json → license` (tipo, titular, termos, `verified`); músicas sem `verified: true` são recusadas (`app/library.ts:146`); exibida na biblioteca (`licenseBadge`) e em Créditos |
| Editor de charts | ✅ | `src/editor/*` (importar áudio, BPM automático/tap, notas, holds, teste real, rascunhos, exportar `.lnchart`) · e2e `layout` (estados do editor), `tests/editor.test.ts` |

Nenhum requisito ausente.

## 2. Achados (do mais grave ao menos grave)

Legenda: **Corrigido = sim** quando a mudança está neste branch (não commitada).

| # | Sev. | Onde | Cenário concreto | Corrigido |
|---|---|---|---|---|
| 1 | Média | `game/play-controller.ts:180-198` (antes: `pause()` chamava `resetInput()`) | Jogador está num hold, aperta pausa, tira o dedo e continua. O hold ficava "segurado" para sempre e no fim virava **Perfect automático** sem ninguém segurar. Ao mesmo tempo não havia como "pegar de volta" o hold: toques durante a contagem eram ignorados. | **sim** |
| 2 | Média | `ui/views/settings.ts:433` e `ui/strings.ts:327` | O offset visual no jogo é `visual = relógio + offset` (positivo = notas chegam **mais cedo**; doc `CHART_FORMAT.md` §3.1, medido no e2e `sync`). A descrição dizia "Positivo desenha as notas mais tarde" e o anel da calibração usava `relógio − offset` (sinal oposto). Quem ajustasse olhando o anel ou o texto ia corrigir para o lado errado. | **sim** |
| 3 | Média | `editor/drafts.ts:100-107` | Se a gravação no IndexedDB falhasse (cota cheia, transação abortada), `put()` engolia o erro e guardava só na memória. O editor mostrava "Rascunho salvo neste aparelho" e o rascunho **sumia ao fechar o app**. Agora só cai na memória quando não existe IndexedDB; outros erros chegam ao chamador, que mostra "Falha ao salvar o rascunho". `discard()` passou a tolerar a falha (`editor/screen.ts:1513`). | **sim** |
| 4 | Baixa-média | `editor/screen.ts:1077` | O nome do arquivo de áudio importado ia para `innerHTML`. Um arquivo chamado `<img src=x onerror=…>.ogg` executaria script na página, com acesso ao `window.LuminoteNative` (gravar arquivos em Downloads, vibrar, fechar o app). Agora só nós de texto. | **sim** |
| 5 | Baixa | `ui/components/dom.ts:21` | Atributo `html` do construtor `h()` (escrevia `innerHTML`) não era usado em lugar nenhum — porta aberta para o mesmo erro do #4. Apagado. | **sim** |
| 6 | Baixa | `audio/engine.ts:23` (`MAX_CACHED_BUFFERS = 4`), `clearCache()` (`:214`) nunca chamado | Cada música decodificada ocupa ~48 MB (2 canais × 48 kHz × ~125 s × float32). Depois de passar pelas prévias das 3 músicas + tema do menu, ~180 MB de áudio ficam na memória do processo do WebView. O heap JS medido pelo QA (7–8 MB) **não** inclui isso. Em aparelho de 2–3 GB o sistema pode matar o renderer (o app se recria via `onRenderProcessGone`, perdendo o estado). Correção sugerida: cache de 2 buffers, ou `clearCache()` ao entrar no jogo, depois de medir no aparelho. | não |
| 7 | Baixa | `game/play-controller.ts:425` × `ui/views/play.ts:148` | Perder o foco da janela (`blur`) durante um hold julga a cauda na hora (o controlador escuta `blur` antes da tela pausar) → normalmente Miss. Pausar pelo botão agora deixa o jogador pegar o hold de volta (#1). As duas regras são defensáveis, mas diferem. | não (decisão de design) |
| 8 | Baixa | `android/app/build.gradle.kts:49` | Sem `keystore/keystore.properties`, o build **release** é assinado silenciosamente com a chave de debug. `build-apk.sh` cria a chave antes, mas `gradle assembleRelease` direto gera um APK "release" que depois não atualiza o instalado. Sugestão: falhar o build release sem chave. | não |
| 9 | Baixa | `android/.../LuminoteBridge.kt:129` | `saveFile` decodifica Base64 sem limite de tamanho (string inteira na memória do Java). Hoje só exporta charts pequenos; se um dia exportar áudio/replays, limitar. | não |
| 10 | Baixa | `ui/components/controls.ts:318` | O stepper repete com `setInterval` enquanto o dedo segura; se a tela for desmontada no meio (voltar com o dedo no botão), o intervalo não é limpo (a versão da biblioteca usa `onDispose(stop)`, esta não). | não |
| 11 | Info | `ui/views/play.ts:46` | A tela de jogo mantém um segundo `HitErrorStats` com os mesmos dados de `session.hitErrors` (cabeças, sem misses). Duplicação, não bug. | não |
| 12 | Info | `app/library.ts:61-72` | `rate()` procura `core.rateChart` dinamicamente "se o motor exportar" — o motor exporta (`core/index.ts:63`); o caminho alternativo é morto (−8 linhas possíveis). | não |
| 13 | Info | `ui/views/play.ts:367` | `placeHud()` monta uma string-chave e chama `laneLayout()` a cada quadro (1 string/quadro). Custo desprezível; só um item de "zero alocação". | não |
| 14 | Info | `ui/styles/components.css:721-735` | CSS `.lm-lanes__bars` ficou sem uso depois de apagar `lanesBadge` (#15). | não |
| 15 | Info | vários | Código morto apagado: `fmtDec` (`format.ts`), `hasString` (`i18n.ts`), `kvPersistent` (`kv.ts`), `lanesBadge` (`badges.ts`), `sectionTitle` (`controls.ts`) — sem nenhuma referência em `src`, `tests`, `dev`, `e2e`, `tools`. | **sim** |

### Verificado e sem problema

- **Relógio:** `audio/clock.ts` mapeia `performance.now()` → tempo de contexto *ouvido* via `getOutputTimestamp()` filtrado, com fallback `currentTime − latência`; congela com o contexto suspenso (limitado a `currentTime`). O jogo nunca soma `dt` para o tempo da música: `tick()` lê `clock.nowMs()`.
- **Entradas:** `laneDown/laneUp` usam `perfToSongMs(e.timeStamp) − audioOffsetMs`; `update()` tem 50 ms de tolerância extra para eventos que chegam depois do quadro, `press()` usa o instante exato. Sem "note lock" (escolhe a nota mais próxima dentro de ±150 ms).
- **Sinal do offset de áudio:** toques atrasados → média positiva → "Ajustar offset" soma → julgamento subtrai. Correto (calibração e resultados).
- **Pausa/retomada:** o relógio congela; retomar reancora o relógio no instante pausado e agenda o áudio com compensação do atraso de saída (há ~100–200 ms de silêncio no início, mas notas e som continuam alinhados). Contagem 3-2-1 antes de retomar.
- **Fim da música:** resultado uma única vez, 1,5 s após a última nota (ou quando o áudio acaba) e só com todos os julgamentos feitos; misses também encerram.
- **Pools/alocação:** `GameSession` (arrays tipados, eventos em pool), `PlayController.tick`, `renderer.frame` e `PerfMonitor` não alocam por quadro.
- **Ouvintes:** controlador remove os de `window`/superfície no `dispose`; telas usam `listen()` com remoção automática; QA confirmou por CDP que não sobra ouvinte após 8 jogadas.
- **Android:** sem `INTERNET`, `allowFileAccess/ContentAccess=false`, depuração só em build debug, `MIXED_CONTENT_NEVER_ALLOW`, sem janelas múltiplas, navegação externa vai para o navegador, `..` recusado no `GameAssetsHandler`, ponte só com métodos `@JavascriptInterface` e argumentos limitados (vibração ≤ 400 ms, nome de arquivo saneado). Chave de release e `local.properties` estão no `.gitignore` e **nunca** entraram no histórico (`git log --all --name-only`).

## 3. O que mudei

| Arquivo | Mudança |
|---|---|
| `game/src/game/play-controller.ts` | Pausa não zera mais a entrada: dedos/teclas continuam sendo rastreados (sem julgar) enquanto pausado; em `resume()`, hold cuja faixa ninguém toca é solto no instante da retomada. (#1) |
| `game/tests/controller.test.ts` | Teste novo: soltar na pausa → cauda Miss na retomada; tocar de novo na contagem → hold segue até Perfect. Falha no código antigo. |
| `game/src/ui/views/settings.ts` | Anel da calibração usa `relógio + offset visual`, o mesmo sinal do jogo. (#2) |
| `game/src/ui/strings.ts` | "Positivo faz as notas chegarem mais cedo à linha." (#2) |
| `game/src/editor/drafts.ts` | `put()` só usa a memória quando não há IndexedDB; outras falhas propagam. (#3) |
| `game/src/editor/screen.ts` | Info do arquivo sem `innerHTML` (#4); `discard()` tolera falha de gravação (#3). |
| `game/src/ui/components/dom.ts` | Removido o atributo `html` não usado. (#5) |
| `format.ts`, `i18n.ts`, `kv.ts`, `badges.ts`, `controls.ts` | Funções exportadas sem uso apagadas. (#15) |

Total: ~+60 / −36 linhas. Nada de logo, marca, músicas ou charts foi tocado. Nada commitado.

## 4. Em aberto

- #6 (memória do áudio decodificado) — medir no aparelho antes de mudar o tamanho do cache.
- #7 (blur × botão de pausa durante hold) — decidir a regra.
- #8 (release sem chave assinado com debug) — tornar erro.
- #9, #10 — pequenos, sem impacto hoje.
- #11–#14 — limpeza opcional (−20 a −30 linhas).
- Já listados pelo QA e ainda válidos: alvos de 40 px na aba Chart do editor em celulares; "Luminote Sound Lab" nos metadados das músicas/capas (assets — fora do meu escopo).

## 5. Só dá para verificar num celular real

- Se o `event.timeStamp` do WebView Android corresponde ao toque real (latência toque → evento) e se `getOutputTimestamp()` reflete a latência de saída real (alto-falante, fone com fio, Bluetooth).
- Uso de memória com as 3 músicas decodificadas (#6) num aparelho de 2–3 GB; se o renderer é morto em segundo plano.
- Se o Android entrega `pointercancel` para os dedos na tela quando o app vai para segundo plano (a correção #1 depende disso para não manter um hold "segurado" por um dedo que sumiu; sem o evento, o comportamento volta a ser o antigo, nunca pior).
- Ordem de `blur` × `visibilitychange` no WebView ao apertar Home/abrir a cortina de notificações (#7).
- `notifyLifecycle("pause")` é assíncrono (`evaluateJavascript`) e roda logo antes de `webView.onPause()`: confirmar que a música pausa sempre ao sair do app.
- Troca real de taxa de atualização (90/120/144/165 Hz), térmica e bateria em sessões longas, GPU real.

## 6. Testes depois das correções

| Verificação | Resultado |
|---|---|
| `npx tsc --noEmit` | limpo |
| `npx vitest run` | **80/80** (6 arquivos) |
| `node ../tools/charts/validate.mjs` | 11 charts válidos |
| `npm run e2e -- --quick` | **7/7 OK**: smoke 82 s · nav 115 s · lifecycle 61 s (pausa, contagem, retomada sem salto, página oculta, blur) · sync 60 s · gameplay 108 s (5 jogadas) · perf 106 s · layout 245 s (0 problemas de layout, 2 alvos < 44 px já conhecidos no editor, 0 erros de página) |
| `node tests/browser/audio-check.mjs` | **20/20 PASS** (pausa congela, retomada contínua, suspend/resume, metrônomo < 2 ms, prévias, menu, duck, sfx) |

Nenhum servidor ficou rodando (os scripts usam porta livre / 5199 e encerram o Vite e o Chromium ao terminar).
