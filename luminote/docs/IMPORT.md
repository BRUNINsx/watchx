# Importar minha música

Com **Importar minha música** você joga o NoteX com arquivos de música que já
tem no celular. O jogo detecta o ritmo e cria charts nas 5 dificuldades
automaticamente.

> **Responsabilidade e privacidade**
>
> - Importe apenas músicas que **você tem o direito de ouvir** (arquivos que
>   você comprou, gravou ou recebeu com permissão). A responsabilidade pelos
>   arquivos é sua.
> - As músicas importadas **ficam só neste aparelho**, guardadas dentro do
>   próprio app (IndexedDB do WebView). O NoteX não envia, não sobe para a
>   internet, não exporta e não compartilha esses arquivos.
> - O NoteX não baixa nem inclui músicas protegidas por direitos autorais: todo
>   áudio de "Minhas músicas" vem do seu próprio aparelho.
> - Ao desinstalar o app ou limpar os dados dele, as músicas importadas, os
>   charts gerados e os recordes delas são apagados.

## Como usar

1. Na **Biblioteca**, toque em **Importar** (ou abra a tela pelo filtro
   **Minhas músicas**).
2. Toque em **Escolher músicas do aparelho**. Abre o seletor de arquivos do
   Android; dá para escolher **várias músicas de uma vez**.
   Formatos: MP3, M4A/AAC, OGG, Opus, WAV e FLAC (o que o aparelho conseguir
   decodificar). Arquivos com DRM não funcionam.
3. O jogo lê o arquivo, lê título/artista/capa das tags (MP3 ID3, FLAC, M4A)
   ou do nome do arquivo (`Artista - Título.mp3`), decodifica e analisa o
   ritmo. Uma música de 4 minutos leva poucos segundos. Dá para **Cancelar**
   a qualquer momento.
4. **Revise**:
   - **Título, artista, gênero e cenário** (o cenário muda ao vivo atrás do
     menu).
   - **BPM** e **início do compasso (offset)** detectados, com a confiança
     da detecção. Toque em **Ouvir com metrônomo**: o clique agudo deve cair
     no primeiro tempo de cada compasso. Se não cair, ajuste com ±0,1 BPM,
     ÷2/×2, ±1/±10 ms, ou use **Toque no ritmo** durante o metrônomo (a cada
     4 toques o jogo recalcula BPM e offset). **Restaurar** volta ao detectado.
   - **Faixas** do Expert (4 por padrão) e do Master (6 por padrão).
5. Toque em **Gerar charts**. Em seguida: **Jogar agora**, **Biblioteca** ou
   **Próxima música** (quando escolheu várias). Com várias músicas, **Gerar
   todas sem revisar** usa o ritmo detectado em todas.

As músicas aparecem na Biblioteca no filtro **Minhas músicas**. Recordes,
resultados, prévias, velocidade, demonstração e calibração funcionam como nas
músicas oficiais (mesmo relógio de áudio e mesmo julgamento).

### Gerenciar

Na coluna **Minhas músicas** da tela de importação:

- ▶ **Jogar**.
- ⚙ **Editar / regerar charts**: muda título, artista, gênero, cenário, BPM,
  offset e faixas e gera os charts de novo (o áudio não é reprocessado).
- 🗑 **Apagar**: remove o áudio, a capa e os charts do aparelho. Os recordes
  continuam salvos caso você importe a mesma música de novo.

O rodapé mostra quanto espaço as suas músicas ocupam e quanto resta. Se faltar
espaço, o jogo avisa antes de importar.

## Como o chart automático funciona (resumo)

- **Análise** (`src/app/autochart.ts`, em fatias que não travam a tela): o
  áudio é decodificado a 16 kHz mono só para análise (o arquivo original
  comprimido é o que fica guardado). Fluxo espectral em 3 bandas — graves
  (bumbo), médios (caixa/voz) e agudos (pratos) —, detecção de ataques,
  regiões tonais sustentadas (para notas longas) e volume ao longo da música.
- **Ritmo**: BPM pelo envelope de ataques (mesmo algoritmo do editor),
  refinado na fase das batidas; primeiro tempo do compasso pelos acentos do
  grave.
- **Grade**: ataques encaixados em 1/2, 1/4 e 1/8 de tempo, e quiálteras
  quando a música pede claramente.
- **Seções**: energia por compasso detecta partes calmas e "drops".
- **Dificuldades**: Fácil → Master com densidade crescente (as mesmas faixas
  de notas/s das músicas oficiais), notas longas em sons sustentados, notas
  pequenas em sequências rápidas, notas grandes em acentos e drops, notas
  quadradas/redondas, acordes só nas dificuldades altas. Regras de
  ergonomia: alternância de mãos, sem repetições impossíveis na mesma faixa
  (no Master nunca < 120 ms), no máximo 2 notas simultâneas (3 só no Master
  de 6 faixas). O resultado passa pela mesma validação dos charts oficiais e
  recebe nível e estrelas.
- O mesmo arquivo com os mesmos ajustes gera sempre os mesmos charts.

## Limitações

- O ritmo é estimado com **um BPM fixo**: músicas com mudança de andamento,
  rubato ou ao vivo podem sair fora da grade em partes (ajuste o BPM/offset
  para a parte principal).
- Músicas com pouca percussão (baladas, clássicas) geram charts mais leves;
  as dificuldades altas podem ficar abaixo da densidade usual.
- O formato depende do aparelho: a maioria decodifica MP3, M4A/AAC, OGG,
  Opus, WAV e FLAC; arquivos protegidos (DRM) não abrem.
- Duração: 20 s a 15 min; tamanho máximo do arquivo: 80 MB.

## Para desenvolvedores

| Parte | Arquivo |
|---|---|
| Tela (rota `"import"`) | `game/src/ui/views/import.ts`, `game/src/ui/styles/import.css` |
| Análise e geração | `game/src/app/autochart.ts` |
| Armazenamento (IndexedDB `notex-user-songs`), tags, ids | `game/src/app/user-songs.ts` |
| Integração com a biblioteca (`category: "personal"`) | `game/src/app/library.ts` |
| Seletor de arquivos no Android | `android/.../MainActivity.kt` (`chooserIntent`) |
| Testes | `game/tests/autochart.test.ts`, `game/tests/user-songs.test.ts`, `game/tests/browser/import-e2e.mjs` |

- Licença das músicas importadas:
  `{ type: "personal", verified: true, holder: "Arquivo pessoal do usuário", terms: "Uso pessoal neste aparelho; não é exportado nem redistribuído." }`.
  `canExportAudio(meta)` é `false` para elas; o editor exporta só `.lnchart`
  (sem áudio). O catálogo oficial (`public/songs`) recusa `category: "personal"`.
- Android: o seletor usa `ACTION_GET_CONTENT` + `CATEGORY_OPENABLE` (interface
  do Storage Access Framework no Android 8–15), com `audio/*` + tipos extras e
  `EXTRA_ALLOW_MULTIPLE`. Nenhuma permissão nova (sem `READ_EXTERNAL_STORAGE`
  nem `READ_MEDIA_AUDIO`): o seletor concede leitura temporária dos arquivos
  escolhidos e o WebView entrega cada um ao JS como `File`.
- Teste de ponta a ponta (Chromium): `node tests/browser/import-e2e.mjs`
  (sobe o Vite numa porta livre e o encerra no final).

## Pacote pessoal embutido (`songs-personal/`)

Além da importação no aparelho, a build do jogador pode trazer um **pacote pessoal** já pronto: as
músicas ficam em `game/public/songs-personal/` (mesmo formato do catálogo: `index.json` + uma pasta por
música com `song.json`, `audio.ogg`, `cover.webp` e um `.lnchart` por dificuldade incluída). O app carrega esse índice depois do
catálogo oficial (`HttpSongLibrary.loadPack`), força `category: "personal"` e a licença pessoal, e as
músicas aparecem em **Minhas músicas** com o selo **Pessoal**, nunca exportáveis com o áudio. Sem a
pasta (ou sem o índice) o jogo segue normalmente, sem avisos. O catálogo oficial (`songs/index.json`)
continua recusando `personal`.

**A pasta é ignorada pelo git** (`luminote/.gitignore`): áudio, charts, capas e metadados do pacote nunca
entram no repositório. O Vite copia `public/` para `dist/` e o `android/build-apk.sh` empacota `dist/`,
então o pacote vai junto no APK gerado na sua máquina.

### Reconstruir o pacote

Requisitos: `ffmpeg`/`ffprobe`, Python 3.11+, Node com `game/node_modules` instalado (Playwright para as
capas).

```bash
python3 -m venv /tmp/pp-venv
/tmp/pp-venv/bin/pip install -r tools/personal-pack/requirements.txt
/tmp/pp-venv/bin/pip install --no-build-isolation "madmom @ git+https://github.com/CPJKU/madmom"   # opcional (melhor sync)

/tmp/pp-venv/bin/python -I tools/personal-pack/build.py ~/Música/minhas \
    --meta minhas-meta.json --work /tmp/notex-pack --clicks musica-a musica-b
node tools/charts/validate.mjs          # oficial + songs-personal
cd game && npx vitest run tests/songs.test.ts tests/personal-pack.test.ts
node ../tools/personal-pack/playcheck.mjs --par=4   # toca o chart mais difícil de cada música no jogo (autoplay, Chromium headless)
cd ../android && ./build-apk.sh
```

Etapas (`--steps transcode,analyze,chart,cover,index,verify`, padrão: todas):

- **transcode**: corta silêncio digital > 1 s no início/fim (corte exato na amostra: reamostra primeiro e
  corta depois), normaliza para −14 LUFS integrados (loudnorm em duas passadas, true peak ≤ −1 dBTP;
  limitador suave só quando preciso) e grava OGG Vorbis q4 44,1 kHz. Confere o OGG contra o original:
  duração igual à do original menos o corte, amostra por amostra, e atraso zero no começo e perto do fim.
- **analyze**: lista os ataques candidatos (fluxo espectral por faixa — graves, médios, agudos e banda
  toda — com latência de cada faixa calibrada nos tempos exatos das músicas oficiais). Cada ataque tem
  dois tempos: `t` (primeira energia) e `t_body` (início do corpo do som — bumbo, caixa, voz), porque em
  mixagens reais o chiado agudo de uma consoante, palheta ou chimbal chega 10–45 ms antes do que se ouve
  como a batida. madmom (RNN + DBN) rastreia batidas e tempos fortes. O mapa de tempo é um ajuste
  contínuo ancorado em `t_body` dos ataques fortes, com pontos de tempo só onde baixam o erro local em
  ≥ 1 ms; uma edição (salto de fase) só entra quando os ataques e a ativação de batida concordam dos dois
  lados; trechos curtos de tempo estranho que escondem um salto de fase são recusados. Músicas de
  andamento livre usam o modo rubato. Se o mapa não passar nos limites de qualidade, a música falha em
  vez de sair fora de sincronia (`analysis-failed.json`).
- **chart**: uma nota só existe sobre um ataque real, no tempo `t_body`, e só de classes de ataque com
  precisão ≥ 95% medida em misturas de referência. Toda nota precisa ser confirmada por pelo menos 2 de 3
  detectores independentes (os públicos de `audit.py`) a até 12 ms; a que não é confirmada sai — nunca
  é movida para onde não há som. A nota vai para a grade só se houver uma posição a ≤ 3 ms; senão fica
  na batida fracionária exata do ataque. Compassos em silêncio não têm notas; a densidade por trecho
  segue a intensidade da música. Cada dificuldade precisa atingir o mínimo de notas/s com esses ataques
  (pacote pessoal: hard 3,0, expert 3,8, master 4,5) e ter ≥ 1,15 × a anterior; a que não atinge **não
  é incluída** (sem notas de enchimento). Toda música mantém pelo menos o Easy (mínimo 0,6 nota/s).
  Sem holds no pacote pessoal (o fim do som não é medido com precisão suficiente). Regras do
  `validate.mjs` (jacks, simultâneas, nada nos primeiros 1,5 s) aplicadas na geração.
- **cover**: cena do NoteX renderizada + título/artista com a etiqueta "PESSOAL" (`covers.mjs`, sem arte
  das músicas).
- **index**: `song.json` (prévia de 15 s no trecho mais forte, cena e paleta) e `index.json`.
- **verify**: relatório de consistência do próprio construtor em `<work>/pack-report.md` (alinhamento do
  áudio, ajuste do mapa às batidas rastreadas, ataques por segundo, notas × candidatos, densidade,
  escada de dificuldades, holds, charts DENSITY-LIMITED). Não é prova independente de sincronia: para
  isso, `--clicks` grava `<work>/<id>/clicks-master.wav` (música + clique em cada nota do master) para
  conferir de ouvido.

`--meta` aceita um JSON por nome de arquivo para corrigir título/artista/gênero/cena
(`{"arquivo.mp3": {"id": "...", "title": "...", "artist": "...", "genre": "pop-br", "scene": "rio-bay",
"master6": true, "settings": {...}}}`); sem ele, usa as tags ID3 e um nome de arquivo limpo. `settings`
ajusta a análise de uma música só quando há evidência medida (todas em segundos ou batidas, nunca
por nome de música no código):

- `barPhase`: qual batida do compasso é a 1.
- `attackShiftMs`: constante somada aos tempos medidos (só com ≥ 3 de 4 detectores concordando).
- `rubato: true`: mapa suave com um vértice por batida, para andamento livre.
- `editOverrides`, `dropTempoPointsS`, `extendBackFromS`, `forceKnotsS`: correções pontuais do mapa
  (remover/mover uma edição, tirar ou forçar um ponto de tempo, estender o mapa para trás). Se o mapa
  corrigido falhar nos limites, a correção é descartada (`mapModsRejected`).
- `densityInverseOk`: dificuldades cuja densidade pode ir contra a intensidade (aprovadas à mão).

### Auditoria independente

`tools/personal-pack/audit.py` mede o pacote sem usar o construtor: áudio idêntico ao original (G1),
relógio do jogo (G2), grade de batidas contra rastreadores independentes (G3), cada nota contra
detectores de ataque (G4), sentido musical — silêncio, densidade, escada (G5) — e as checagens do jogo,
incluindo uma partida automática do chart mais difícil de cada música (G6). Sinal: + = grade/nota depois
do ataque. Casos duvidosos vão para aprovação manual.

