# Luminote — Pesquisa e Referências (Agente 1)

> Objetivo: extrair o que funciona em osu!/osu!mania, Sonolus e Project SEKAI, mais boas práticas de engenharia de jogos de ritmo em Android/WebView, e confrontar com `docs/ARCHITECTURE.md`.
> Pesquisa feita em dez/2026 por busca web (o container bloqueia acesso direto à maioria dos sites). Tudo marcado **(a verificar)** não foi confirmado numa fonte primária e precisa ser validado antes de virar regra.
> Nada aqui autoriza copiar interface, arte, nomes, sons ou músicas dos jogos citados. Mecânicas genéricas (faixas, janelas de tempo, combo) não são protegidas. A expressão visual e sonora é.

---

## 1. osu! e osu!mania

### 1.1 Janelas de acerto (Overall Difficulty, OD)
No osu!mania as janelas dependem do OD do mapa (0–10). Fonte: [osu! wiki — Overall difficulty](https://osu.ppy.sh/wiki/en/Beatmap/Overall_difficulty), [Judgement/osu!mania](https://osu.ppy.sh/wiki/en/Gameplay/Judgement/osu!mania).

| Julgamento | Janela (± ms) | OD 5 | OD 8 |
|---|---|---|---|
| MAX (300 arco-íris) | 16 (fixo; na prática ±16,5 por arredondamento) | 16 | 16 |
| 300 | 64 − 3×OD | 49 | 40 |
| 200 | 97 − 3×OD | 82 | 73 |
| 100 | 127 − 3×OD | 112 | 103 |
| 50 | 151 − 3×OD | 136 | 127 |
| Miss (toque cedo demais conta Miss) | 188 − 3×OD **(a verificar)** | 173 | 164 |

- Mapas ranqueados costumam usar OD 7–8,5 **(a verificar)**.
- Holds (long notes): cabeça e cauda julgadas. A soltura usa janelas mais largas, cerca de ×1,5 em algumas versões **(a verificar)**. Soltar cedo demais rebaixa ou erra a nota.
- Nota escolhida: a mais antiga ainda não julgada na coluna. Isso pode causar "note lock", quando um toque atrasado consome uma nota velha em vez da seguinte.

### 1.2 Pontuação e precisão
- Precisão no osu!mania ([wiki — Accuracy](https://osu.ppy.sh/wiki/en/Gameplay/Accuracy)):
  `acc = (305·MAX + 300·n300 + 200·n200 + 100·n100 + 50·n50) / (305 · total)` (com ScoreV2/lazer. No ScoreV1, MAX vale 300).
  Pesos relativos: 300 ≈ 0,98 · 200 ≈ 0,66 · 100 ≈ 0,33 · 50 ≈ 0,16. É bem mais punitivo que o Luminote (1 · 0,75 · 0,5 · 0,25).
- Pontuação máxima de 1 000 000 (ScoreV2/lazer). No lazer, a parcela de combo no mania é pequena (≈1%) e quase tudo vem da precisão **(a verificar)**. O ScoreV1 dava bônus por combo.
- Ranks do osu! (SS/S/A/B/C/D) usam precisão e, no modo padrão, a ausência de Miss. O mania usa só a precisão.

### 1.3 Velocidade de rolagem constante × BPM
- O jogador escolhe a velocidade de rolagem (*scroll speed*), independente do BPM. No lazer, o tempo de aparição ≈ `11485 / velocidade` ms **(a verificar)**.
- Charts podem ter mudanças de velocidade (SV). Muitos jogadores preferem "velocidade constante" para ler melhor.
- **Lição:** o BPM nunca deve alterar a velocidade de leitura sem o jogador pedir. O ARCHITECTURE.md já segue isso.

### 1.4 Erro de acerto e Unstable Rate (UR)
- **Hit error meter:** barra com cada acerto (cedo/tarde) em tempo real.
- **UR = desvio-padrão dos erros (ms) × 10** ([wiki — Unstable rate](https://osu.ppy.sh/wiki/pt/Gameplay/Unstable_rate)). O UR mede consistência, não precisão: dá para ter UR baixo errando sempre no mesmo sentido (offset errado).
- Os erros são medidos no tempo do mapa. Com modificadores de taxa, eles são escalados.

### 1.5 Calibração de offset
- **Offset universal** (áudio global), **offset local** por mapa e, no lazer, sugestão de offset com base no erro médio da última partida **(a verificar)**.
- Assistente de offset: tocar no ritmo de um metrônomo.
- **Lição:** mostrar o erro médio nos resultados e oferecer "aplicar ajuste sugerido" resolve 80% dos problemas de sincronização relatados pelos jogadores.

### 1.6 Lições para o Luminote
1. Janelas fixas e públicas, iguais para todos os charts, deixam os recordes comparáveis. (O osu! varia por OD. Para um jogo de toque, janelas fixas são mais simples.)
2. Hit error meter opcional, erro médio e UR (ou "estabilidade") na tela de resultados.
3. Velocidade em passos de 0,1, com prévia ao vivo na seleção.
4. Recordes atrelados ao **hash do conteúdo do chart**, como o osu! faz com o MD5 do .osu. Chart alterado = recorde novo.
5. Estrelas de dificuldade calculadas automaticamente (já previsto em `core/rating.ts`).

---

## 2. Sonolus

O Sonolus é um "player" de jogos de ritmo: o app é genérico e o conteúdo (regras, aparência, fases) vem de servidores. Fontes: [Sonolus Wiki — Engine specs](https://wiki.sonolus.com/engine-specs/overview), [Level configuration](https://wiki.sonolus.com/getting-started/explore/level-configuration), [Criar skins/backgrounds/SFX/particles](https://wiki.sonolus.com/getting-started/advanced/create-skins-backgrounds-sfx-and-particles), [Custom server — item](https://wiki.sonolus.com/custom-server-specs/misc/particle-item).

### 2.1 Modelo
| Peça | O que é | Equivalente no Luminote |
|---|---|---|
| **Engine** | Regras do jogo (julgamento, desenho, entrada). Tem modos *play*, *watch* (replay), *preview* e *tutorial*. Declara quais sprites, sons e partículas usa, por nome. | `core/` + `game/` + `render/` (uma engine fixa: "faixas verticais 4/6") |
| **Skin** | Sprites com nomes padronizados, mapeados por nome para a engine | Esquema de notas (formas e cores) |
| **Background** | Imagem/config com blur e máscara | Cenários procedurais |
| **Effect** | Pacote de SFX (clips por nome) | Sons de acerto |
| **Particle** | Textura com sprites + efeitos nomeados | Partículas de julgamento |
| **Level** | Dados da fase (entidades por arquétipo), música, capa, prévia; aponta a engine e permite trocar skin/background/SFX/partículas | `song.json` + charts |
| **Custom server / coleção** | Servidores HTTP com listas de itens (nome único, versão, autor, tags) e arquivos referenciados por hash + URL **(a verificar: formato SRL)** | Futuro: pacotes da comunidade |

### 2.2 O que aprender (sem copiar a interface)
1. **Separar regra de aparência.** O chart descreve *o quê* (tempo, faixa, tipo). A skin descreve *como aparece*. Isso atende ao requisito "permita personalizar os formatos" sem tocar no chart.
2. **Tipos de nota por nome estável** (`tap`, `alt`, `small`, `big`, `hold`) e skins que mapeiam cada nome para um sprite/forma. Um nome desconhecido cai no padrão (`tap`).
3. **Formato versionado** (`format` + `version`, já presente em `SongMeta`) e validador que rejeita versão futura com mensagem clara.
4. **Arquivos por hash** (sha256) no pacote: integridade, cache e chave de recordes.
5. **Modo *watch/autoplay*:** serve para testar charts, para a demonstração no menu e para o QA automatizado (Agente 5).
6. **Pacote único** para conteúdo da comunidade (ex.: `.lnpack` = zip com `song.json`, charts, áudio, capa e `license`).
7. **Cuidado:** no modelo descentralizado do Sonolus, a responsabilidade pelo conteúdo é de quem opera cada servidor. O Luminote distribui o conteúdo dentro do app, então **a responsabilidade é nossa** (ver `LICENSING.md`). Não abrir upload público sem verificação de direitos.

---

## 3. Project SEKAI (Colorful Stage)

### 3.1 Jogabilidade (referência, não modelo)
- Campo largo dividido em **12 subfaixas**, com notas de **largura variável** (de 1 a 12 subfaixas) ([guia Bilibili](https://www.bilibili.com/read/cv13690032/)).
- Tipos: tap, hold (com pontos intermediários e curvas), flick (deslizar), versões "críticas" douradas que valem mais, e notas de rastro (*trace*) adicionadas depois **(a verificar)**.
- Janelas para tap, como divulgadas pela comunidade em quadros de 60 fps **(a verificar)**: Perfect ±2,5 quadros (≈41,7 ms) · Great ±5 (≈83,3 ms) · Good ±6,5 (≈108,3 ms) · Bad ±7,5 (≈125 ms). Flick e trace são mais tolerantes.
  → As janelas do ARCHITECTURE.md (42/83/108/150) são praticamente essas, com Bad mais largo. Números de janela não são protegidos. A diferença do Luminote está na apresentação.
- Combo, Full Combo (sem Miss/Bad) e All Perfect. Pontuação influenciada pelo poder das cartas (gacha) **(a verificar detalhes)**. O Luminote **não** deve ter nada que altere pontuação fora da habilidade.

### 3.2 O que faz parecer premium
1. **Perspectiva:** faixas em trapézio, notas que nascem perto do ponto de fuga e crescem ao chegar. A leitura continua clara porque a linha de acerto fica larga e baixa.
2. **Resposta imediata ao toque:** a faixa acende no toque mesmo sem nota, a linha de acerto brilha e o efeito muda por julgamento.
3. **Som de toque distinto por tipo de nota**, curto e "crocante", e som diferente para o crítico.
4. **Efeitos sincronizados com o BPM** (pulsos de luz e câmera) sem atrapalhar a leitura: o fundo escurece atrás das faixas.
5. **Resultados encenados:** contagem animada, rank revelado com impacto, selo de FC/AP e detalhes por julgamento.
6. **Consistência:** a mesma linguagem visual (cores, tipografia, easing) em todas as telas, transições curtas (<600 ms) e nunca uma tela "seca".
7. Arte de capa (jacket) forte em cada música.

### 3.3 O que NÃO copiar
- Nomes, logos, personagens (Virtual Singers, unidades), MVs, histórias e o termo "Colorful Stage".
- Sprites das notas (setas de flick rosa, notas douradas com o mesmo desenho), paleta e formato das faixas, layout da tela de resultados, das molduras e dos menus, fontes e SFX.
- Sistema de cartas que altera pontuação.
- As 12 subfaixas com notas de largura variável: não é proibido, mas **não é** o nosso design. O pedido é 4/6 faixas com toque simples.

---

## 4. Engenharia de jogos de ritmo (Web/Android)

### 4.1 Relógio: áudio > quadros
- O tempo da música vem do **relógio de áudio**, nunca de `frames × dt`. Somar `dt` acumula deriva e varia com a taxa de quadros.
- `AudioContext.currentTime` avança em blocos. No Android, o callback do hardware pode entregar de 5 a 20 ms por vez, então usá-lo direto no desenho faz as notas "tremerem".
- **Padrão recomendado:** manter um mapa linear `perfMs → songMs` (inclinação ≈1 e deslocamento), ajustado com pares de `getOutputTimestamp()` (`{contextTime, performanceTime}`: o instante de contexto que está saindo no alto-falante em `performanceTime`) e suavizado por filtro passa-baixa. Então:
  - desenho: `songMs(rafTimestamp)`, monotônico e sem saltos para trás;
  - entrada: `songMs(event.timeStamp)`, no mesmo domínio, sem chamar `performance.now()` no handler.
- `getOutputTimestamp()` está amplamente disponível desde 2021 ([MDN](https://developer.mozilla.org/en-US/docs/Web/API/AudioContext/getOutputTimestamp)). `outputLatency` existe no Chrome desktop desde a v102 ([web.dev](https://web.dev/articles/audio-output-latency)). O suporte e a precisão no **Chrome/WebView Android** são incertos ou recentes **(a verificar no aparelho e no [caniuse](https://caniuse.com/mdn-api_audiocontext_outputlatency))**. Fallback: `baseLatency` + calibração manual.
- Use `latencyHint: "interactive"` (o navegador pode ignorar; [MDN baseLatency](https://developer.mozilla.org/en-US/docs/Web/API/AudioContext/baseLatency)). Não fixe `sampleRate`: deixe a taxa nativa (normalmente 48 kHz no Android) e evite reamostragem no caminho de saída.
- No Android, o Chrome usa AAudio (caminho de baixa latência/MMAP em aparelhos compatíveis) com fallback para OpenSL ES **(a verificar versão e condições)**.
- **Bluetooth:** a latência do A2DP fica entre 100 e 300 ms e muitas vezes é mal informada. Calibração obrigatória, idealmente **um offset por rota de saída** (alto-falante / fone com fio / Bluetooth), detectada pela casca nativa (`AudioManager.getDevices`).

### 4.2 Entrada por toque
- Use **`pointerdown`/`touchstart` com `event.timeStamp`**. No Chrome, eventos discretos (down/up) são despachados na hora. Só os contínuos (move) são alinhados ao rAF **(a verificar no WebView)**. O `timeStamp` vem do evento do hardware (`MotionEvent`), não do instante em que o JS rodou.
- `touch-action: none` no campo de jogo, viewport sem zoom e listeners não passivos onde for preciso usar `preventDefault`.
- Multitoque: mapear `pointerId → faixa`. O hold fica preso ao dedo mesmo que ele escorregue um pouco para fora da faixa. Arrastar para outra faixa **não** gera toque novo (sem "slide-in").
- A área de toque é a **coluna inteira** da faixa (não só perto da linha), e as faixas externas absorvem a sobra até a borda útil.
- **Gestos do sistema:** na horizontal, o gesto de voltar vem das bordas esquerda e direita. Use o modo imersivo, deixe margem nas faixas externas e `setSystemGestureExclusionRects` (limite de ~200 dp de altura por borda **(a verificar)**).
- A amostragem de toque é de 120–480 Hz conforme o aparelho. O jitter de toque (~2–8 ms) entra no erro. Toque de dedo é menos preciso que teclado, então janelas um pouco mais largas que as do osu!mania são adequadas.

### 4.3 Taxa de atualização alta no Android
Fontes: [Android — Frame rate](https://developer.android.com/media/optimize/performance/frame-rate), [Android Developers Blog — High refresh rate](https://android-developers.googleblog.com/2020/04/high-refresh-rate-rendering-on-android.html).
- `Surface.setFrameRate()` (API 30+) é a API preferida para superfícies próprias, mas o WebView desenha na janela da Activity e não expõe a sua superfície.
- Para a janela: `WindowManager.LayoutParams.preferredDisplayModeId` (escolher em `Display.getSupportedModes()` um modo **com a mesma resolução** e a maior taxa; trocar resolução causa tela preta) ou `preferredRefreshRate`. No Android 15+ há `View.setRequestedFrameRate`/categorias de taxa (ARR) **(a verificar)**.
- O `requestAnimationFrame` do WebView segue o vsync da janela. Se a janela estiver a 120 Hz, o rAF roda a 120. Alguns fabricantes limitam a 60 Hz em apps fora de lista, em modo de economia ou em "Game Mode" **(a verificar por fabricante)**. O diagnóstico deve medir o rAF real, não confiar no modo pedido.
- **Limitar FPS:** prefira **pedir um modo de display menor** (ex.: 60 Hz no modo bateria) a pular quadros. Pular quadros de forma desigual (60 numa tela de 90) causa judder. Se precisar pular, use divisores da taxa (120→60/40, 90→45, 144→72/48).
- Declarar o app como jogo (`android:appCategory="game"`) habilita Game Mode/Dashboard em alguns aparelhos **(a verificar efeitos)**.

### 4.4 Desempenho, bateria e temperatura
- **WebGL:** `antialias:false` (fazer AA só nas notas via shader/SDF), `alpha:false`, `powerPreference:"high-performance"`, `preserveDrawingBuffer:false`. Cenário com `renderScale` 0,5–0,75 e playfield em resolução cheia. Bloom em meia ou um quarto de resolução.
- **DOM sobre o canvas custa composição.** Durante a partida, mantenha o mínimo de DOM (HUD simples ou desenhado no WebGL). **Evite `backdrop-filter: blur` sobre o canvas animado:** ele refaz o desfoque a cada quadro e é um dos maiores vilões em GPUs móveis. Para "vidro", use painéis semitransparentes sólidos ou um fundo desfocado gerado no próprio WebGL em baixa resolução.
- Temperatura: `PowerManager.getCurrentThermalStatus()` (API 29) e `getThermalHeadroom()` (API 30) permitem reduzir a qualidade **antes** do throttling. Exponha isso em `getPowerInfo()`. Exponha também `isPowerSaveMode()`.
- Áudio decodificado em PCM float32 ocupa ~42 MB para 2 min estéreo a 44,1 kHz. Libere o buffer ao sair da música. Para **prévias na biblioteca**, use um arquivo curto separado (`preview.ogg`, 15–20 s) ou `<audio>`, em vez de decodificar a música inteira.
- Pausa e foco: em `onPause` e na perda de foco de áudio (ligação), pausar o jogo e suspender o `AudioContext`. Na volta, contagem 3-2-1 e ressincronização.
- Casca: servir os assets com `WebViewAssetLoader` (`https://appassets.androidplatform.net/...`) em vez de `file://`. O `fetch`/`decodeAudioData` em `file://` esbarra em CORS. Use `setMediaPlaybackRequiresUserGesture(false)`.
- Vibração: para baixa latência, `view.performHapticFeedback(...)` ou `VibrationEffect.createPredefined(EFFECT_TICK)` (API 29). Vibrar em toda nota gasta bateria. Ofereça "só em Miss/notas grandes" como padrão.
- Acessibilidade: evite flashes grandes acima de 3 por segundo (referência WCAG 2.3.1). Em BPM alto, os pulsos de tela inteira precisam de limite. Ofereça "Reduzir flashes".

### 4.5 Medição real de latência
- Grave um vídeo em câmera lenta (240 fps) do dedo tocando e do flash ou som. Isso dá a latência toque→imagem e toque→som reais.
- Metrônomo com flash: compara o atraso do áudio com o da imagem e valida `visualOffsetMs` separado de `audioOffsetMs`.

---

## 5. Recomendações para o Luminote

### 5.1 Comparação com o ARCHITECTURE.md

| Tema | ARCHITECTURE.md | Avaliação |
|---|---|---|
| Relógio de áudio + `getOutputTimestamp` + deriva suave | ✔ | Correto. Detalhar o **mapa perf→song** (§4.1) e usar o timestamp do rAF no desenho. |
| `event.timeStamp` → `perfToSongMs` | ✔ | Correto. Garantir que é `pointerdown` (discreto) e nunca `performance.now()` no handler. |
| `audioOffsetMs` e `visualOffsetMs` separados | ✔ | Correto (igual a jogos maduros). Adicionar **perfil por rota de áudio** (Bluetooth). |
| Janelas 42/83/108/150 | ≈ SEKAI e ≈ osu!mania OD 7 | Adequadas para toque. Manter fixas. Bad 150 é generoso, mas aceitável porque quebra combo. |
| Toque >150 ms adiantado é ignorado | ✔ | Bom: evita punir toques "fantasma". |
| "Julga a nota pendente **mais antiga**" | ⚠ | Causa *note lock* em jacks/streams na mesma faixa. Ver R2. |
| Cauda do hold com as mesmas janelas | ⚠ | Soltar com precisão no vidro é difícil. Ver R3. |
| Precisão 1/0,75/0,5/0,25 | ok | Mais branda que o osu! (Great vale 0,75 contra ~0,66). Combina com o público mobile. Com SSS ≥ 99,5, o topo continua exigente (~98% Perfect). |
| Score 90% precisão + 10% combo | ok | Um Miss no meio custa até ~50 000 pontos. É escolha de design (o lazer usa ~1% de combo **(a verificar)**). Manter, mas documentar. |
| `approachMs = 10000/(speed+1.5)` | ⚠ | Velocidade 12 = 741 ms, lento para jogadores avançados (que usam ~400–500 ms). Velocidade 1 = 4 s (ok). Ver R4. |
| Taxa alta via `preferredDisplayModeId` | ✔ | Correto para WebView. Filtrar modos pela mesma resolução e limitar FPS trocando de modo, não pulando quadros. |
| Estrelas de desempenho e rank | ✔ | Ok. |
| `LicenseInfo.type` lista `"osu-featured-artist"` (types.ts) | ✘ | **Errado:** a licença FA vale só para o osu!. Ver `LICENSING.md` §1. |

### 5.2 Recomendações priorizadas por agente

**Agente 2 — Jogabilidade e Áudio**
1. **(P0) Mapa perf→song suavizado** com pares de `getOutputTimestamp()`. Desenho usa `songMs(rafTime)`, entrada usa `songMs(event.timeStamp)`. Nunca `currentTime` cru no desenho. Testar com jitter simulado.
2. **(P0, R2) Seleção de nota anti-note-lock:** entre as notas pendentes da faixa dentro da janela, escolher a de **menor |erro|**. Se a mais antiga já passou da janela Good, ela fica para virar Miss em vez de consumir o toque.
3. **(P1, R3) Cauda do hold mais tolerante:** soltar até 108 ms (Good) antes do fim ainda conta Perfect/Great (ou aplicar ×1,5 nas janelas de soltura). Miss só se soltar antes da janela Bad ×1,5. Isso evita frustração no toque.
4. **(P1, R4) Curva de velocidade:** aceitar passos de 0,1 e levar o topo a ~400 ms. Proposta: `approachMs = 4000 × 0,1^((speed−1)/11)` (1→4000, 6→1404, 9→750, 12→400), ou manter a fórmula atual e permitir velocidade até 20 (465 ms). Decidir após teste com jogadores.
5. **(P1)** Calcular e guardar **erro médio, desvio (UR = desvio×10), contagem FAST/SLOW** e histograma (array fixo, sem alocação). Sugerir offset nos resultados ("Aplicar +12 ms").
6. **(P1)** Lead-in: começar o relógio negativo, com `leadIn = max(2000, approachMs) ms` antes da 1ª nota (na velocidade 1 a nota leva 4 s para descer).
7. **(P2)** Validador de chart: primeira nota ≥ lead-in, sem notas sobrepostas na mesma faixa (< 30 ms), hold com fim > início + 100 ms, número de faixas de acordo com o `ChartRef`.
8. **(P2)** Prévia da biblioteca por arquivo curto ou `<audio>`, sem decodificar a faixa inteira.
9. **(P2)** Opção de som de acerto "no tempo da nota" (agendado) contra "no toque" (imediato, com o atraso de saída).

**Agente 3 — Design e Experiência**
1. **(P0)** Legibilidade primeiro: escurecer o cenário atrás das faixas (painel de faixa, ajuste "brilho do cenário", padrão ~60% de escurecimento), alto contraste das notas e **forma + cor** em todo tipo (daltonismo).
2. **(P0)** Resposta imediata: a faixa acende no `pointerdown` mesmo sem nota, a linha de acerto pulsa e há efeito por julgamento. Isso é o que mais dá sensação "premium" (§3.2).
3. **(P0)** **Sem `backdrop-filter` sobre o canvas em jogo.** Nos menus, só se o desempenho medido permitir. "Vidro" via WebGL ou painéis semitransparentes.
4. **(P1)** Perspectiva leve (trapézio) é opcional. Se usar, mantenha a linha de acerto larga e os alvos de toque retangulares na tela (não em perspectiva).
5. **(P1)** Resultados encenados: contagem, rank com impacto, FC/AP, FAST/SLOW, gráfico de erro. Visual próprio, sem layout do SEKAI.
6. **(P1)** Limite de flashes (≤3/s em área grande) e "Reduzir flashes", além de "Reduzir movimento".
7. **(P2)** 6 faixas num celular de 6" na horizontal dão ~17 mm por faixa (ok). Não deixar faixa útil a menos de ~8 mm da borda (gesto de voltar).

**Agente 4 — Engenharia e Arquitetura**
1. **(P0)** `WebViewAssetLoader` (https) em vez de `file://`. `setMediaPlaybackRequiresUserGesture(false)`. Imersivo, `layoutInDisplayCutoutMode = SHORT_EDGES` e CSS `env(safe-area-inset-*)` com `viewport-fit=cover` (edge-to-edge é obrigatório com targetSdk 35).
2. **(P0)** Modo de display: filtrar `getSupportedModes()` pela resolução atual. Bateria = pedir modo 60 Hz (não pular quadros). Medir o rAF real no diagnóstico.
3. **(P0)** Pausar em `onPause`/perda de foco de áudio, suspender o `AudioContext` e retomar com contagem.
4. **(P1)** `getPowerInfo()` com `thermalStatus`, `thermalHeadroom`, `powerSave` e bateria. A qualidade adaptativa reage à temperatura antes da queda de FPS.
5. **(P1)** Expor a **rota de áudio** (alto-falante/fio/Bluetooth) e guardar o offset por rota.
6. **(P1)** Recordes com chave `songId + difficulty + hashDoChart`.
7. **(P1)** Build falha se alguma música tiver `license.verified !== true` ou `license.type` fora da lista permitida (ver `LICENSING.md` §6).
8. **(P2)** Vibração via `performHapticFeedback`/efeitos predefinidos (menor latência).
9. **(P2)** Testar a dica `desynchronized: true` no contexto WebGL (menos latência de apresentação) **(a verificar no WebView)**.

**Agente 5 — Testes e Qualidade**
1. **(P0)** Testes unitários das fronteiras: ±42/±42,001, 150 cedo (ignorado) e 151, cauda do hold, 1 000 000 com tudo Perfect, peso do `big`, limites de rank e estrelas.
2. **(P0)** **Independência de FPS:** autoplay com erro zero simulado a 30/60/90/120/144 Hz deve dar o mesmo resultado (tudo Perfect, erro médio ≈0). Com erro injetado de +30/−60/+120 ms, os julgamentos esperados.
3. **(P0)** Entrada atrasada no quadro: evento com `timeStamp` anterior ao quadro deve ser julgado pelo timestamp, não pelo quadro.
4. **(P1)** Relógio com jitter/salto simulado em `getOutputTimestamp`: `songMs` monotônico, sem saltos para trás >1 ms.
5. **(P1)** Aparelho real: vídeo 240 fps (latência toque→imagem e toque→som), Bluetooth, 60/90/120 Hz, economia de bateria, 3 músicas seguidas medindo FPS e temperatura, abrir e fechar 20 músicas (memória estável), ligação no meio da partida, minimizar e voltar.
6. **(P1)** Resoluções: 16:9, 19,5:9, 20:9, 21:9, tablet 16:10 e 4:3. Câmera em furo e notch dos dois lados. Faixas e HUD fora dos recortes.
7. **(P2)** Note lock: jack rápido na mesma faixa com toque atrasado na 1ª nota não deve "roubar" a 2ª.

---

## Fontes
- osu!: [Overall difficulty](https://osu.ppy.sh/wiki/en/Beatmap/Overall_difficulty) · [Judgement/osu!mania](https://osu.ppy.sh/wiki/en/Gameplay/Judgement/osu!mania) · [Accuracy](https://osu.ppy.sh/wiki/en/Gameplay/Accuracy) · [Unstable rate](https://osu.ppy.sh/wiki/pt/Gameplay/Unstable_rate)
- Sonolus: [Engine specs](https://wiki.sonolus.com/engine-specs/overview) · [Level configuration](https://wiki.sonolus.com/getting-started/explore/level-configuration) · [Skins/backgrounds/SFX/particles](https://wiki.sonolus.com/getting-started/advanced/create-skins-backgrounds-sfx-and-particles) · [Particle specs](https://wiki.sonolus.com/particle-specs/overview) · [Background configuration](https://wiki.sonolus.com/background-specs/resources/background-configuration) · [Custom server item](https://wiki.sonolus.com/custom-server-specs/misc/particle-item)
- Project SEKAI: [Guia de julgamento (Bilibili)](https://www.bilibili.com/read/cv13690032/) · [game8 pjsekai](https://game8.jp/pjsekai/594763)
- Web Audio: [web.dev — Audio output latency](https://web.dev/articles/audio-output-latency) · [MDN getOutputTimestamp](https://developer.mozilla.org/en-US/docs/Web/API/AudioContext/getOutputTimestamp) · [MDN outputLatency](https://developer.mozilla.org/docs/Web/API/AudioContext/outputLatency) · [MDN baseLatency](https://developer.mozilla.org/en-US/docs/Web/API/AudioContext/baseLatency) · [caniuse outputLatency](https://caniuse.com/mdn-api_audiocontext_outputlatency)
- Android: [Frame rate](https://developer.android.com/media/optimize/performance/frame-rate) · [High refresh rate rendering](https://android-developers.googleblog.com/2020/04/high-refresh-rate-rendering-on-android.html)
