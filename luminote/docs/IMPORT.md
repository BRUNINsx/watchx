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
