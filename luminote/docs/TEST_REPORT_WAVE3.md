# NoteX — Onda 3: relatório de testes e revisão independente (Agentes 5 e 6)

Data: 22/12/2026 · branch `claude/modest-maxwell-n0fg3i` · onda 3 = commit `30c67c6` (base da entrega anterior: `12ec08d`, 0.1.0) · método da revisão: `ponytail-review` sobre `12ec08d..HEAD` (163 arquivos, +30 331 / −1 176; 63 arquivos em `game/src`).

Ambiente igual ao da onda 1 (`docs/TEST_REPORT.md` §1): Linux x86-64, 4 vCPU, Chromium headless com **SwiftShader** (sem GPU: tempos de quadro pessimistas), Node 22, Vite 6, Vitest 2, TypeScript 5.9, Android SDK local. Carga assumida: **um jogador por aparelho**, app local sem rede.

## Veredito

**Pode entregar.** Os 6 pedidos da onda 3 estão atendidos e funcionando de ponta a ponta. Nenhuma regressão em julgamento, pontuação, sincronia, pausa, navegação ou persistência. Corrigi 3 problemas pequenos (1 de memória no importador que derrubaria o app com certos MP3, 2 de alvos de toque < 44 px) e acrescentei 1 teste e 1 estado novo ao tour de layout. O que sobra é de severidade baixa ou só se mede num celular.

## 1. Resultados (rodando, não só lendo)

| Verificação | Resultado |
|---|---|
| `npx tsc --noEmit` | limpo |
| `npx vitest run` | **134/134** (133 antes + 1 teste novo), 11 arquivos |
| `node ../tools/charts/validate.mjs` | **41 charts válidos** (9 músicas) |
| `npm run build` | OK · JS 731,7 kB · `keytar.webp` 102 kB |
| `npm run e2e -- --quick` (depois das correções) | **7/7 OK**: smoke 95 s (TUDO OK) · nav 117 s (28/28) · lifecycle 64 s (18/18, heap após GC em 6 jogadas 12,4–12,5 MB, estável) · sync 63 s (3/3) · gameplay 110 s (5/5) · perf 112 s (pacing 0 falhas) · layout 258 s (780×360 e 1280×720: **0 problemas, 0 alvos < 44 px**, 0 erros) |
| `node tests/browser/import-e2e.mjs` | **OK** (arquivo inválido → mensagem clara; 2 arquivos de uma vez; ID3 e nome do arquivo; BPM 128/150 detectados; jogar; autoplay 22/22 Perfect; persiste após recarregar; apagar) — análise de 1 música: 597 ms |
| `node tests/browser/audio-check.mjs` | **20/20 PASS** |
| `android/build-apk.sh` (release) | **OK** · `dist/NoteX-0.1.0.apk` **19,9 MB** (22,5 MB descompactado, 131 arquivos) · assinatura OK · minSdk 26 / target 35 · `application-label: NoteX` |
| Músicas no APK (`unzip -l`) | **9 músicas** (`audio.ogg` + `song.json` de cada, `index.json` com as 9) + `menu/theme.ogg` + **41 `.lnchart`** + arte da personagem |

### 1.1 As 6 músicas novas, de ponta a ponta no navegador

Roteiro próprio (cópia do `e2e/gameplay.mjs` com outras jogadas; bot com entrada sintética no instante exato pelo relógio do jogo, toque na superfície real). Relatório: `game/e2e/out/wave3-newsongs-report.json`.

| Jogada completa (Master, toque, tudo no tempo) | Faixas | Julgamentos | Resultado | Tela de resultados | Recorde |
|---|---|---|---|---|---|
| Mirage Boss Rush | 6 | 925 | 1.000.000 · SSS · 100 % | números = fórmula | salvo |
| Akatsuki Drive | 6 | 938 | 1.000.000 · SSS | idem | salvo |
| Prism Diva | 6 | 983 | 1.000.000 · SSS | idem | salvo |
| Aurora Bloom | 4 | 968 | 1.000.000 · SSS | idem | salvo |
| Maré Dourada | 4 | 954 | 1.000.000 · SSS | idem | salvo |
| Horizon Crown | 6 | 1009 | 1.000.000 · SSS | idem | salvo |

- Fácil, Normal, Difícil e Expert de cada música (24 jogadas curtas, primeiras 14 notas): carregam e todas as notas tocadas saem **Perfect**; diferença entre o toque e o julgamento ≤ 0,99 ms. Duas jogadas curtas "falharam" só no roteiro: uma nota **fora do plano** (a 15ª, sem toque de propósito) passou antes de sair e virou Miss — artefato do teste, não do jogo.
- `tests/songs.test.ts` (vitest) já confere os 41 charts: esquema, coerência com o `song.json`, estrelas e autoplay = 1.000.000.
- 0 erros de página.

### 1.2 Sonda da onda 3 (`game/e2e/out/wave3-probe*.mjs`, saídas `wave3-probe.json`)

**Personagem (idol keytar) — home e título, 780×360, 851×393, 1280×720, 2400×1080**

| Item | Resultado |
|---|---|
| Sobreposição da arte com botões da home (cartão Jogar, "continuar", 6 blocos, barra do topo) | **0 px** nos 4 tamanhos; arte = 80–81 % da altura da tela |
| Título: arte × logo/"Toque para começar" | 0 px (a caixa do rodapé cruza a arte, mas o texto do rodapé fica à esquerda — conferido na captura) |
| Animação rodando | sim (transform do corpo muda; notas ♪ no ritmo: 6–10 em 8 s a 90 BPM) |
| Laço rAF da personagem (contado pela assinatura do `frame` em `keytar.ts`) | ~50/s visível · **0** com `document.hidden` · **0** com `display:none` (IntersectionObserver) · volta ao reaparecer · **0** depois de sair da home · 1 laço só depois de 8 idas e voltas; 1 personagem no DOM; `IntersectionObserver.disconnect()` chamado ao sair |
| Custo de pintura (trace A/B 3 s, com × sem personagem) | Paint 212 × 212, raster 350 × 369 ms → o `drop-shadow` da arte **não** é refeito a cada quadro (o corpo tem `will-change: transform` e vira camada). Custo extra só de estilo: +33 ms em 3 s (≈ 0,3 ms/quadro no headless) |

**SFX do menu**

| Item | Resultado |
|---|---|
| Toque (touch) em cada bloco da home | exatamente **1 som** (`ui-tap`) por toque |
| Biblioteca: tocar numa música / num chip | 1 som (`ui-select`) |
| Configurações: interruptor | `ui-toggle-off` / `ui-toggle-on` |
| `pointerover` de dedo (touch) passando pelos 6 blocos | **0** sons de hover |
| Mouse devagar pelos 6 blocos (160 ms cada) | 6 hovers · os 6 no mesmo instante: **1** (limite de 80 ms) |
| Análise dos 23 sons (`tools/sfx/analyze.py`) | menu: pico −11 a −20 dBFS, centróide 0,4–1,8 kHz, ~0 % acima de 4 kHz; toques: ataque ≤ 1,2 ms até −6 dB; bordas em silêncio |

Observação: com mouse parado sobre a tela, o Chromium manda um `pointerover` de mouse quando um botão novo aparece embaixo do cursor (troca de tela) → 1 hover extra. Num celular não há mouse; com toque puro, 0.

**Cor de destaque e tema fixo**

| Item | Resultado |
|---|---|
| Personalização › aba da cor: 10 cores + matiz/brilho; tema antigo (nocturne/sakura/cyber/aurora) | seletor de tema **removido**; `data-theme` fixo em `nocturne`; o `uiTheme` antigo só vira cor na migração |
| Escolher `#FF7EB9` | CSS `--lm-accent` = `#FF7EB9`, renderer `uAccent` = (255,126,185) (alvo e valor mostrado após a transição), personagem `--ia` = `#ff7eb9` |
| Recarregar a página | cor, CSS, renderer e personagem continuam `#FF7EB9` |

**Volta ao mundo (menu)**

| Item | Resultado |
|---|---|
| Legendas | trocam na metade do crossfade ("Lago alpino na hora azul — Suíça" → "Floresta Amazônica na névoa da manhã — Brasil"), com animação de saída/entrada |
| Custo do crossfade (SwiftShader, 851×393) | quadro p50 16,7 ms segurando × **33,3 ms** durante os 4,5 s de transição (2 cenas desenhadas) — ver aberto #5 |

**Importar — memória e segurança**

| Item | Resultado |
|---|---|
| URLs `blob:` | 4 criadas (áudio + capa de 2 músicas) → **4 revogadas** 5 s depois de apagar; 0 vivas |
| Cache de áudio decodificado | no máximo **2** buffers (`MAX_CACHED_BUFFERS = 2`): música atual + tema do menu |
| Sem espaço (estimate cheio) | "Espaço insuficiente: a música tem 1,3 MB e restam 1,9 MB…" antes de decodificar |
| `IndexedDB put` com `QuotaExceededError` | "Sem espaço para guardar a música neste aparelho…" e **nada** fica salvo pela metade (0 ids) |
| Nome de arquivo com `<img onerror=…>` e `<b>` | aparece como texto; 0 elementos injetados, 0 scripts executados (título, lista, biblioteca) |
| Tags ID3/FLAC/M4A malformadas | `readTags` nunca lança (fuzz existente + teste novo com tamanho declarado de 200 MB) |
| Exportação | não existe exportação de áudio no app; o editor exporta só `.lnchart` (JSON). `canExportAudio()` = false para "personal" |
| Android `MainActivity` (seletor) | `ACTION_GET_CONTENT` + `CATEGORY_OPENABLE`, tipos MIME do `accept`, `EXTRA_ALLOW_MULTIPLE`, sem permissão nova; cancelar devolve `null`; `ActivityNotFoundException` tratado. Sem problemas |

### 1.3 Layout

- Tour completo do `layout` no `--quick` (780×360 e 1280×720, todas as telas): 0 problemas, 0 alvos < 44 px.
- Editor, 5 celulares (780×360 … 932×430): **0 alvos < 44 px** (antes: 2 em cada — os chips "Fácil"/"Normal").
- **Estado novo no tour**: tela Importar (inicial e revisão) em 780×360, 851×393, 932×430, 1280×720, 2400×1080: 0 problemas; alvos < 44 px **4 → 0** após a correção #3.

## 2. Bugs encontrados → corrigidos

| # | Sev. | Onde | Cenário | Correção |
|---|---|---|---|---|
| 1 | **Alta** (derruba o app) | `game/src/app/user-songs.ts:174-184` (`unsync`) | Um MP3 com tag ID3v2.3 "não sincronizada" (flag 0x80) cujo tamanho cobre o arquivo todo fazia o leitor de tags montar um `number[]` com um item por byte. Medido com 80 MB (limite do importador): **1,5 GB de heap e 3,2 s**. Num celular o WebView morre ao importar. | Saída em `Uint8Array` do tamanho da entrada: **0 MB extra e 0,26 s**. Teste novo em `tests/user-songs.test.ts` (desfaz FF 00 → FF e termina rápido com tamanho declarado de 200 MB). |
| 2 | Baixa | `game/src/editor/editor.css:685-694` | Editor, aba Chart, celulares: chips "Fácil"/"Normal" com 40 px de área útil. Causa: o extensor `::after` usa `--tap`, que passa de 44 px em telas ≥ 393 px de altura, e as fileiras de chips se sobrepunham. | Em `max-height: 520px`: extensor fixo de 44 px (`top/bottom: -4px`) + `row-gap: 8px` + `padding-block: 4px`. 0 alvos pequenos em 5 celulares; layout igual. |
| 3 | Baixa | `game/src/ui/styles/import.css:270` e `:497` | Revisão da importação: campos Título/Artista e listas Gênero/Cenário com 31–36 px de altura nos celulares. | `min-height: max(44px, 3.6rem)` e `44px` no bloco `max-height: 440px` (o formulário já rola). |

Testes (não produto): `game/e2e/layout.mjs` ganhou os estados `import` e `import-review` (gera um WAV de teste original de 30 s; não salva nada).

## 3. Revisão do código (12ec08d..HEAD)

**O que a mudança faz:** troca os sons do menu e dos toques por síntese acústica suave; acrescenta 6 músicas originais com 30 charts; põe o menu numa "volta ao mundo" de 8 paisagens com legendas; fixa o tema e deixa o jogador mudar só a cor de destaque (CSS + cenas + personagem); coloca a personagem keytar na home e no título; e cria "Importar minha música" (IndexedDB + chart automático + seletor do Android).

Achados (numerados; os 3 primeiros já corrigidos acima):

**Must fix — corrigidos:** #1 `unsync` (memória), #2 e #3 (alvos de toque).

**Should fix — em aberto:**

4. **Capa enorme dentro da tag** (`game/src/ui/views/import.ts:184`). `createImageBitmap` decodifica a imagem no tamanho original antes de reduzir para 512 px. Uma capa de 8000×8000 px ocupa ~256 MB ao decodificar. Correção simples: ignorar imagens de tag acima de alguns MB ou pedir `createImageBitmap(blob, { resizeWidth: 512 })`, conferindo no aparelho. Se ficar: raro, mas pode fechar o app ao importar.
5. **Crossfade da volta ao mundo desenha 2 cenas** (`game/src/render/index.ts` `drawLayer`). No SwiftShader o quadro dobra (16,7 → 33,3 ms) por 4,5 s a cada 26,5 s. Numa GPU fraca pode cair de 60 para 30–45 FPS no menu durante a troca. Medir no aparelho; se cair, baixar a escala do fundo só durante o crossfade.
6. **Pico de memória ao importar arquivo grande** (`import.ts:625-640`, `:149-154`): o arquivo fica 2× em memória (`ArrayBuffer` + `new Blob([bytes])`), mais a cópia `bytes.slice(0)` para decodificar e o PCM estéreo antes da mistura mono. Para 80 MB / 15 min, ~400 MB no pico. Guardar o próprio `File` (já é um Blob) evitaria uma cópia, mas precisa de teste com `content://` no Android.
7. **Código morto / sobrando (lean):**
   - `createLumi` + `idol.svg` (`game/src/ui/character/index.ts:84-445`): a personagem vetorial "Lumi" não é usada (o padrão é a keytar e ninguém passa `variant: "lumi"`), mas o SVG (57 KB) vai inteiro no JS. −360 linhas e −57 KB no bundle. Não apaguei: é arte de personagem — decisão do dono.
   - `game/src/ui/components/idol.ts`: o carregador por `import.meta.glob` ("para compilar enquanto o módulo não existe") virou andaime; um `import` direto basta (−10 linhas).
   - `isPlayableLicense(meta)` em `library.ts:188` é sempre verdadeiro (a licença acabou de ser forçada); `canExportAudio` e `isPersonalSong` só são usados nos testes (a garantia vale porque não há exportação de áudio).
8. O buffer decodificado de uma música importada apagada continua no cache do motor até ser trocado (limitado a 2 buffers; ~23 MB por minuto de música a 48 kHz estéreo). Pode ser removido no `delete`.

**Nice to have:**

9. `keytar.ts` monta 3–8 strings de `transform` por quadro (corpo, aura, notas). Barato (medido +0,3 ms/quadro de estilo no headless), mas dá para pular as notas apagadas e arredondar menos.
10. `app.ts:218` ainda escreve `data-theme` a partir de `uiTheme`, e `theme.ts:32` força `nocturne`. Inofensivo (o valor salvo é sempre `nocturne`), mas duplicado.

Verificado e sem problema: julgamento/pontuação/relógio não mudaram (só o som `hit-release` no fim de hold limpo); `renderer.setQuality` recompila só as cenas visíveis; agenda da volta ao mundo é função pura do tempo e sem alocação; cache de áudio de 2; SFX do menu limitados (hover 80 ms, tick 55 ms) e só com mouse/teclado; nenhum controle toca 2 sons por toque (busca em todo `src`); nomes/tags do usuário sempre como texto (`h()` cria nós de texto; os `innerHTML` restantes são SVG próprio e números); IndexedDB com transações únicas por gravação e erros de cota legíveis; seletor do Android sem permissões novas.

Veredito: pode entregar. Lean: −380 linhas possíveis (item 7).

## 4. Em aberto (resumo)

| Sev. | Item |
|---|---|
| Baixa-média | #4 capa gigante na tag (decodificação sem limite de pixels) |
| Baixa | #5 custo do crossfade em GPU fraca (medir) |
| Baixa | #6 pico de memória ao importar arquivos de 60–80 MB |
| Info | #7 código morto (Lumi vetorial 57 KB no bundle, carregador por glob, checagens sempre verdadeiras) |
| Info | #8 buffer de música apagada no cache até a próxima música |
| Info | A versão continua `0.1.0` / `versionCode 1` (o APK tem o mesmo nome da entrega anterior). Instalar por cima funciona (`adb install -r`), mas para distinguir as entregas vale subir para 0.2.0 / versionCode 2. |
| Info (já conhecido) | "Luminote Sound Lab" no `author` dos charts antigos e na assinatura do certificado (CN=Luminote) — ids internos mantidos de propósito. |

## 5. O que só dá para verificar num celular

- **Importar no Android real**: seletor do sistema com várias músicas, leitura de `content://` pelo WebView, quais formatos o aparelho decodifica (FLAC, Opus, M4A/ALAC), arquivos de 60–80 MB (memória, #6), capas grandes (#4), cota do IndexedDB do WebView e se `storage.persist()` evita a limpeza.
- **Som**: se os SFX novos soam suaves no alto-falante do celular e em fone Bluetooth; atraso real dos toques.
- **Personagem e menu numa GPU real**: custo das camadas com `filter: blur/drop-shadow`, crossfade da volta ao mundo (#5), compilação da próxima paisagem sem engasgo (`KHR_parallel_shader_compile` pode não existir no aparelho).
- **Memória**: buffers de áudio decodificados (2 × ~45 MB) + importação num aparelho de 2–3 GB.
- Tudo da lista da onda 1 (`TEST_REPORT.md` §11): latência de toque e de áudio, taxas de atualização reais, térmica, safe areas, ciclo de vida.

## 6. Arquivos mudados nesta revisão (nada commitado)

| Arquivo | Mudança |
|---|---|
| `game/src/app/user-songs.ts` | `unsync` com `Uint8Array` (#1) |
| `game/tests/user-songs.test.ts` | teste de dessincronização com tamanho enorme (#1) |
| `game/src/editor/editor.css` | chips do editor ≥ 44 px em celulares (#2) |
| `game/src/ui/styles/import.css` | campos da revisão ≥ 44 px (#3) |
| `game/e2e/layout.mjs` | estados `import` e `import-review` no tour de layout |
| `docs/TEST_REPORT_WAVE3.md` | este relatório |

Roteiros descartáveis (pasta ignorada `game/e2e/out/`): `wave3-newsongs.mjs`, `wave3-probe.mjs`, `wave3-probe2.mjs`, `wave3-import-mem.mjs`, `wave3-import-quota.mjs`, `wave3-import-xss.mjs`, `edchips.mjs`; jogadas das músicas novas: `wave3-newsongs-report.json`. Nenhum servidor ficou rodando (portas livres, nunca 5222; Vite e Chromium encerrados ao final de cada roteiro).
