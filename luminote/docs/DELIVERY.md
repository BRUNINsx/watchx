# NoteX 0.1.0 — primeira entrega (protótipo jogável)

Isto é um **protótipo jogável**, não o produto final. Tudo abaixo foi testado
em navegador (Chromium sem GPU) e no build do APK; **nada foi testado em um
celular real ainda**.

## Instalar

1. Copie `dist/NoteX-0.1.0.apk` para o celular (Android 8.0 ou superior).
2. Abra o arquivo e permita "instalar apps desconhecidos" quando pedir.
3. O app abre sempre na horizontal. Use fones com fio para a menor latência.
4. Na primeira vez, faça **Configurações → Calibração → Iniciar calibração** para ajustar o offset.

Gerar de novo: `cd android && ./build-apk.sh` (detalhes em `docs/BUILD.md`).
O APK é assinado com uma chave local em `android/keystore/` (fora do git):
**faça backup dela**, senão futuras atualizações não instalam por cima.

## Funcionalidades implementadas

| Área | O que tem |
|---|---|
| Menu | Título e menu animados com cenário vivo, partículas, música tema e pulso no BPM; Jogar, Biblioteca, Recordes, Personalização, Configurações, Editor, Créditos |
| Transições | Fade, deslize, zoom e partículas entre telas; troca gradual de cenário |
| Biblioteca | Capas grandes, prévia musical, busca, filtro por gênero, favoritos, oficial × comunidade |
| Seleção | Nome, artista, capa, BPM, duração, dificuldade, faixas, recorde, velocidade e personalização antes de jogar |
| Músicas | 3 músicas originais (NoteX Sound Lab, CC BY 4.0): Yozakura Signal (128 BPM, cidade japonesa à noite), Hyperlane 2099 (150 BPM, futurista, 6 faixas no Master), Hoshizora Orbit (100 BPM, céu estrelado) |
| Charts | 11 charts, Easy a Master, 4 e 6 faixas |
| Notas | Círculo, quadrado, barra luminosa (hold), pequena, grande; formatos e cores personalizáveis |
| Julgamento | Perfect ±42, Great ±83, Good ±108, Bad ±150 ms; caudas 1,5×; sem note lock |
| Pontuação | Score 1.000.000, precisão, combo, maior combo, contagem por julgamento, ranks D/C/B/A/S/SS/SSS, estrelas, recordes locais |
| Resultados | Animação, distribuição dos acertos, recorde anterior, novo rank, tentar novamente, sugestão de offset |
| Cenários | Cidade neon japonesa, cidade futurista, céu estrelado; parallax, partículas, luz dinâmica, pulso no BPM; fundo personalizado |
| Personalização | Formato e cor das notas, efeitos de acerto, linha de acerto, sons, volumes, intensidade de animação, tema |
| Acessibilidade | Redução de movimento e efeitos, alto contraste |
| Desempenho | Economia / Equilibrado / Máximo, FPS automático (60–180 Hz conforme a tela), qualidade gráfica, redução de partículas, escala de render adaptativa, painel de diagnóstico (FPS, Hz, tempo de frame, memória, quedas) |
| Editor | Waveform, BPM automático + tap tempo, offset, grade com snap, 4/6 faixas, todos os tipos de nota, desfazer, teste do mapa, salvar e exportar `.lnchart` |
| Android | WebView com assets locais, sem permissão de internet, vibração opcional, pede a maior taxa de atualização suportada |

## Testes (resumo — completo em `docs/TEST_REPORT.md` e `docs/REVIEW.md`)

- 80 testes unitários, 11 charts válidos, 7 suítes e2e (layout em 10 resoluções,
  gameplay, ciclo de vida, navegação, sincronia, perf, detecção de Hz): tudo OK.
- Jogada perfeita = 1.000.000 em 4K e 6K; atrasos de +60/+100/+130 ms dão Great/Good/Bad.
- Notas cruzam a linha de acerto a +0,55 ms do relógio de áudio (p95 0,84 ms).
- 21 bugs corrigidos pelo QA, 4 pela revisão independente (hold após pausa,
  sinal do offset visual, rascunho perdido no editor, injeção de HTML no editor).

## Desempenho

- Relógio musical vem do áudio (`getOutputTimestamp`), nunca dos frames.
- Toques julgados pelo horário do evento, não pelo frame.
- Por frame: 0,5–0,9 ms de JavaScript, 5 draw calls, sem alocações nos caminhos quentes; memória JS estável em 7–8 MB.
- FPS absoluto **não foi medido em GPU real** (teste em renderização por software).
- Cache de áudio decodificado limitado a 2 faixas (~90 MB).

## Problemas conhecidos

- **Não testado em celular real**: latência de toque e de áudio, troca real de Hz, GPU, bateria e aquecimento.
- Sem perfil de offset para fones Bluetooth (calibre manualmente).
- Editor só edita o BPM inicial (sem mudança de BPM no meio).
- Classificação por estrelas ainda não calibrada com jogadores.
- Charts gerados por algoritmo e revisados por medição, não por um mapeador humano.
- Músicas mixadas por medição (−14 LUFS), sem ouvido humano.
- Perder o foco da janela durante um hold julga a cauda na hora.
- Editor: dois botões no celular com 40 px de altura (meta 44).
- Identificadores internos ainda usam "luminote" (pacote `com.luminote.game`, pasta do projeto). Trocar o pacote depois exige desinstalar e reinstalar.
- Catálogo licenciado de terceiros ainda vazio: só há as músicas originais (ver `docs/LICENSING.md`).
