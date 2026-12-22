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
música com `song.json`, `audio.ogg`, `cover.webp` e os 5 `.lnchart`). O app carrega esse índice depois do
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
node ../tools/personal-pack/playcheck.mjs --par=4   # toca cada master no jogo (autoplay, Chromium headless)
cd ../android && ./build-apk.sh
```

Etapas (`--steps transcode,analyze,chart,cover,index,verify`, padrão: todas):

- **transcode**: corta silêncio digital > 1 s no início/fim, normaliza para −14 LUFS integrados (loudnorm em
  duas passadas, true peak ≤ −1 dBTP; limitador suave só quando preciso) e grava OGG Vorbis q4 44,1 kHz.
- **analyze**: madmom (RNN + DBN, com compassos de 3/4 e 4/4) rastreia batidas e tempos fortes; cada batida
  é refinada num envelope de ataques de 2,9 ms; o BPM é levado para a faixa 80–190; a música é cortada em
  trechos retos (ajuste robusto) e só vira mapa de tempo com vários pontos quando o andamento realmente
  muda (bandas ao vivo, edições, mudanças de BPM) — senão fica um BPM único. Também extrai ataques por
  faixa (graves/caixa/agudos), notas tonais (voz/melodia) e o nível tonal para os holds.
- **chart**: só põe notas em ataques detectados, encaixados na grade da própria música (1/1–1/4; tercinas
  só em compassos onde dominam). Densidade por trecho segue a energia (refrões mais cheios, intros e
  partes calmas mais vazias), alvo de notas/s igual ao dos charts oficiais; master em 6 pistas nas
  músicas rápidas/densas; holds onde o som tonal sustenta; `big` nos inícios de seção; `small` nas
  semicolcheias. Regras do `validate.mjs` (jacks, simultâneas, nada nos primeiros 1,5 s) aplicadas na
  geração; estrelas pelo mesmo cálculo do `rateChart`.
- **cover**: cena do NoteX renderizada + título/artista com a etiqueta "PESSOAL" (`covers.mjs`, sem arte
  das músicas).
- **index**: `song.json` (prévia de 15 s no trecho mais forte, cena e paleta) e `index.json`.
- **verify**: grade × ataques detectados em janelas de 30 s (mediana, p95) e % de notas a ±25 ms / ±10 ms
  de um ataque, em `<work>/pack-report.md`; `--clicks` grava `<work>/<id>/clicks-master.wav` (música +
  clique em cada nota do master) para conferir de ouvido.

`--meta` aceita um JSON por nome de arquivo para corrigir título/artista/gênero/cena
(`{"arquivo.mp3": {"id": "...", "title": "...", "artist": "...", "genre": "pop-br", "scene": "rio-bay",
"master6": true}}`); sem ele, usa as tags ID3 e um nome de arquivo limpo.

