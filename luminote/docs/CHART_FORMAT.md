# Luminote — Formato de músicas e charts

> Responsável: Agente 2 (Jogabilidade e Áudio). Tipos oficiais em `game/src/core/types.ts`.
> Validação e leitura em `game/src/core/chart.ts` (`validateChart`, `validateSongMeta`, `parseChart`, `serializeChart`, `checkChartAgainstSong`).

## 1. Pasta de uma música

```
public/songs/
  index.json                  catálogo (CatalogManifest)
  yozakura-signal/
    song.json                 metadados (SongMeta)
    audio.ogg                 áudio (OGG Vorbis, 44,1 ou 48 kHz, estéreo)
    cover.webp                capa
    easy.lnchart              um arquivo por dificuldade (ChartFile, JSON)
    normal.lnchart
    ...
```

### 1.1 `index.json` (catálogo)

```json
{
  "format": "luminote-catalog",
  "version": 1,
  "songs": ["yozakura-signal", "hyperlane-2099", "hoshizora-orbit"],
  "menuMusic": { "file": "menu/theme.ogg", "bpm": 90, "offsetMs": 0, "loopStartMs": 0, "loopEndMs": 64000 }
}
```

`menuMusic.file` é relativo a `songs/`. `loopStartMs`/`loopEndMs` definem o laço (sem eles, o arquivo inteiro repete).

### 1.2 `song.json`

```json
{
  "format": "luminote-song",
  "version": 1,
  "id": "yozakura-signal",
  "title": "Yozakura Signal",
  "titleAlt": "夜桜シグナル",
  "artist": "Luminote Sound Lab",
  "genre": "jpop",
  "category": "official",
  "bpm": 128,
  "offsetMs": 0,
  "durationMs": 118000,
  "audio": "audio.ogg",
  "cover": "cover.webp",
  "preview": { "startMs": 45000, "durationMs": 15000 },
  "scene": "neon-city",
  "palette": { "primary": "#FF4FA3", "secondary": "#2A1B5C", "accent": "#3CF2FF" },
  "license": {
    "type": "original",
    "holder": "Projeto Luminote",
    "terms": "Composição original do projeto; distribuição no app permitida.",
    "verified": true
  },
  "charts": [
    { "difficulty": "easy", "level": 2, "lanes": 4, "file": "easy.lnchart", "noteCount": 180, "stars": 1.6 }
  ],
  "tags": ["future funk", "noite"],
  "description": "Neon e cerejeiras numa avenida de Tóquio."
}
```

Regras (`validateSongMeta`):
- `id`: minúsculas, números e hífens (é também o nome da pasta).
- `offsetMs` precisa ser igual ao `timing.offsetMs` de todos os charts da música.
- `preview` precisa caber dentro de `durationMs`.
- `license.verified` precisa ser `true`. Música sem direitos verificados não é distribuída.
- `charts[]`: uma entrada por dificuldade, sem repetir. `noteCount` = número de notas do arquivo (um hold conta 1). `stars` = `rateChart(parseChart(chart))` (uma casa decimal).
- `checkChartAgainstSong(meta, ref, parsed)` confere `songId`, dificuldade, faixas, nível, offset, `noteCount` e se a última nota cabe no áudio.

## 2. Chart (`<dificuldade>.lnchart`)

JSON com o tipo `ChartFile`. As notas são escritas em **beats** (tempo musical). O jogo converte para milissegundos com o mapa de tempo.

```json
{
  "format": "luminote-chart",
  "version": 1,
  "songId": "hyperlane-2099",
  "difficulty": "hard",
  "level": 9,
  "lanes": 6,
  "author": "Luminote Sound Lab",
  "speedMultiplier": 1,
  "timing": {
    "offsetMs": 120,
    "bpms": [
      { "beat": 0, "bpm": 150 },
      { "beat": 128, "bpm": 75 }
    ]
  },
  "notes": [
    { "beat": 4, "lane": 0, "type": "tap" },
    { "beat": 4, "lane": 5, "type": "tap" },
    { "beat": 4.5, "lane": 2, "type": "alt" },
    { "beat": 5, "lane": 3, "type": "hold", "endBeat": 6.5 },
    { "beat": 7, "lane": 1, "type": "big" },
    { "beat": 7.25, "lane": 4, "type": "small", "shape": "diamond" }
  ]
}
```

| Campo | Regra |
|---|---|
| `format` / `version` | `"luminote-chart"` / `1` |
| `songId` | id da música (pasta) |
| `difficulty` | `easy`, `normal`, `hard`, `expert`, `master` |
| `level` | inteiro 1–15, dentro da faixa da dificuldade: easy 1–6 · normal 2–9 · hard 4–12 · expert 6–14 · master 8–15 |
| `lanes` | `4` ou `6` (definido por chart) |
| `author` | texto |
| `speedMultiplier` | opcional, 0,25–4. Multiplica a velocidade do jogador **só** se ele ativar "usar velocidade do chart". |
| `timing.offsetMs` | ms do primeiro sample do áudio até o beat 0 |
| `timing.bpms` | pontos `{beat, bpm}`; **um no beat 0 é obrigatório**; beats sem repetição; bpm 10–1000; podem vir fora de ordem |
| `speedChanges` | opcional, `{beat, multiplier}` com 0 < multiplier ≤ 10. Só visual (ver §4). |
| `notes` | pelo menos uma; até 20 000 |

### 2.1 Tipos de nota

| `type` | Aparência padrão | Regra |
|---|---|---|
| `tap` | círculo ciano | toque normal |
| `alt` | quadrado magenta | toque normal (variação visual, mesmo julgamento) |
| `small` | círculo pequeno | toque normal, para sequências rápidas |
| `big` | círculo grande com anel | toque normal, **peso 2 na pontuação** e efeito maior |
| `hold` | barra luminosa | exige `endBeat > beat`. Cabeça no toque, cauda na soltura. Vale 2 objetos de julgamento. |

`shape` (opcional): `circle`, `square`, `diamond`, `hexagon`, `bar`. Sobrepõe a forma padrão do tipo. O jogador ainda pode trocar a forma por tipo nas configurações.

### 2.2 Regras de validação (`validateChart`)

- Todos os campos da tabela acima. Mensagens em pt-BR, cada uma começa com o caminho do campo (`notes[12].lane: ...`).
- `lane` inteiro de 0 a `lanes − 1`.
- Só `hold` tem `endBeat`, e ele é obrigatório no hold.
- Nenhuma nota antes do início do áudio (tempo em ms ≥ 0).
- **Sem sobreposição:** duas notas na mesma faixa com menos de 1 ms de diferença são erro.
- **Nada dentro de um hold:** nenhuma nota pode começar na mesma faixa entre o início e o fim (inclusive) de um hold.
- As notas podem vir fora de ordem: o parser ordena.

`parseChart(file)` valida e lança `ChartError` (com `.errors`) se houver problema. O editor pode usar `parseChart(file, { validate: false })` para charts em construção.

### 2.3 Resultado do parse (`ParsedChart`)

- `notes[]` em milissegundos (`timeMs`, `endTimeMs`), ordenadas por tempo, depois por faixa (empates mantêm a ordem do arquivo). `id` = índice nessa ordem (estável para o mesmo arquivo).
- `judgementCount` = taps + 2 × holds.
- `firstNoteMs` = início da primeira nota; `lastNoteMs` = maior fim (cauda de hold incluída).

### 2.4 Serialização (`serializeChart`)

Ordem fixa das chaves, **uma nota por linha**, notas ordenadas por beat e faixa, campos desconhecidos descartados. Assim os diffs de charts ficam pequenos e legíveis. Ferramentas e editor devem salvar sempre por ela.

## 3. Modelo de tempo

Três domínios, nunca misturados (ver `contracts.ts`):

| Domínio | O que é |
|---|---|
| `beat` | tempo musical do chart |
| `songMs` | posição na linha do tempo do áudio (0 = primeiro sample do arquivo). Notas e julgamentos vivem aqui. |
| `perfMs` | relógio de parede (`performance.now()`, `event.timeStamp`) |

- `beat → songMs`: `TimingMap` (`core/timing-map.ts`). `ms = offsetMs + Σ(beats de cada trecho × 60000 / bpm do trecho)`. Beats antes do primeiro ponto usam o primeiro BPM; depois do último, o último BPM.
- `perfMs → songMs`: `SongClock.perfToSongMs()` (`audio/`), a partir do relógio de áudio (`getOutputTimestamp()`), suavizado e monotônico. O desenho usa `SongClock.nowMs()`; os toques usam `event.timeStamp`. Nunca a contagem de quadros, nunca `currentTime` cru.
- Antes do áudio começar o `songMs` é negativo (lead-in). A primeira nota sempre tem pelo menos `max(2000, approachMs + 500)` ms de antecedência para descer desde o topo.

### 3.1 Convenções de offset (sinal)

| Ajuste | Fórmula no `PlayController` | Efeito de um valor **positivo** |
|---|---|---|
| `timing.offsetMs` (chart) | `noteMs = offsetMs + beats × 60000/bpm` | as notas ficam mais tarde no áudio |
| `audioOffsetMs` (jogador) | `tempoDeJulgamento = clock.perfToSongMs(e.timeStamp) − audioOffsetMs` | a janela de acerto vai para mais tarde (o som chega depois do que o sistema informa, p. ex. Bluetooth). Se o jogador acerta em média +20 ms atrasado, aumente `audioOffsetMs` em 20. |
| `visualOffsetMs` (jogador) | `visualMs = clock.nowMs() + visualOffsetMs` | o desenho mostra um instante posterior: as notas chegam à linha **mais cedo** (compensa atraso da tela). Se as notas parecem cruzar a linha depois do som, aumente. |

`audioOffsetMs` também move o relógio da sessão (falhas por atraso, auto-complete de holds), mas **não** move o desenho. `visualOffsetMs` só move o desenho.

## 4. Velocidade de rolagem

- `approachMs(speed) = 4000 × 0,1^((speed − 1) / 11)`, com `speed` limitado a 1–12 (1 → 4000 ms · 7 (padrão) → ~1140 ms · 12 → 400 ms). É o tempo que a nota leva do topo até a linha de acerto.
- A velocidade é do jogador e **não depende do BPM**. Com "usar velocidade do chart", a velocidade efetiva é `speed × speedMultiplier` (calculada pelo app antes de criar o controller).
- Posição normalizada: `noteProgress(noteMs, visualMs, approachMs) = 1 − (noteMs − visualMs) / approachMs` (0 = topo, 1 = linha).
- `speedChanges` (opcional, só visual): `ScrollMap` integra o multiplicador no tempo; use `scrollMap.noteProgress(...)` no lugar de `noteProgress`. O julgamento nunca muda.

## 5. Julgamento e pontuação (resumo; regra completa em ARCHITECTURE.md §3)

- Janelas (±ms, inclusivas): Perfect 42 · Great 83 · Good 108 · Bad 150. Toque mais de 150 ms adiantado é ignorado.
- Cada toque julga, entre as notas pendentes da faixa dentro de ±150 ms, a de menor |erro|. Notas mais antigas que já passaram de +108 ms nesse toque viram Miss (anti *note lock*).
- Cauda de hold: janelas 1,5× (63 · 125 · 162 · 225) em torno de `endTimeMs`; soltar depois do fim = Perfect; segurar até o fim = Perfect automático; soltar mais de 225 ms antes = Miss. Cabeça perdida = cauda perdida.
- Score: `round(900 000 × Σ(valor×peso)/Σpeso + 100 000 × maxCombo/total)`, `big` pesa 2.
- Estrelas de desempenho (0–5), cumulativas: +1 concluiu · +1 rank ≥ A · +1 rank ≥ S · +1 Full Combo · +1 All Perfect.
- Estrelas de dificuldade: `rateChart` (`core/rating.ts`, fórmula no cabeçalho do arquivo).

## 6. Pacote para compartilhar (futuro): `.lnpack`

Arquivo ZIP com a pasta da música na raiz:

```
minha-musica.lnpack (zip)
  song.json
  audio.ogg
  cover.webp
  easy.lnchart
  hard.lnchart
  pack.json        opcional: { "format": "luminote-pack", "version": 1, "createdWith": "Luminote 0.x", "sha256": { "<arquivo>": "<hash>" } }
```

- Na importação: validar `song.json` e todos os charts, conferir hashes, limitar tamanhos (áudio ≤ 20 MB, chart ≤ 2 MB, capa ≤ 2 MB), ignorar caminhos com `..` ou absolutos, e marcar a música como `category: "community"`.
- Sem `license.verified = true`, o pacote só toca localmente e não pode ser republicado.
- O id da música ganha um prefixo do autor se já existir no catálogo.
