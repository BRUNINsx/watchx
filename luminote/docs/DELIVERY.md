# NoteX 0.2.2 — entrega com o pacote pessoal sincronizado

Testado em navegador (Chromium sem GPU) e no build do APK; **ainda não testado em celular real**.

Instalar: `dist/NoteX-0.2.2.apk` (versionCode 4). Instala **por cima** da 0.2.0/0.2.1 (mesma chave),
mantendo recordes e configurações.

O **pacote pessoal** (músicas do próprio jogador) vai só dentro do APK: áudio, charts, capas e
metadados nunca entram no repositório (é público). O código que gera o pacote é genérico
(`tools/personal-pack/`, ver `docs/IMPORT.md`).

## O que mudou desde a 0.2.0

| Área | O que foi feito |
|---|---|
| Áudio | Corrigido o corte: as faixas do pacote terminavam ~8% antes (corte calculado antes da reamostragem) |
| Grade de batidas | Mapa de tempo contínuo ancorado no corpo do ataque (bumbo/caixa/voz), não no primeiro chiado agudo; edições de meia batida só com prova de dois rastreadores; modo rubato para música de andamento livre |
| Notas | Nota no tempo medido do ataque (no corpo do som); só entra nota confirmada por 2 de 3 detectores independentes a até 12 ms; nenhuma nota em silêncio; densidade acompanha a intensidade da música |
| Dificuldades | Cada música inclui só as dificuldades que atingem o mínimo de notas com ataques reais (escolha do jogador: sem notas de enchimento). Toda música tem pelo menos o Easy |
| Menu | Linha "Continuar" e contagem de músicas corrigidas; "Continuar" some se a dificuldade jogada não existe mais |
| Personagem | Poses da Beatrix (pronta, fever, erro, vitória) no menu, na partida e no resultado |
| QA | HUD zera ao reiniciar; tela de recordes conta só dificuldades que existem |

## Como a sincronia foi verificada

Ciclo analisador → revisor → corretores, 5 rodadas, com auditoria independente (`tools/personal-pack/audit.py`):

- Áudio e relógio do jogo idênticos ao que a análise ouviu: 20/20 músicas.
- Detector reservado (nunca usado pelos corretores): 91,3% das notas a até 15 ms de um ataque; 4,8% a mais de 30 ms.
- Amostra cega ouvida à mão pelo revisor: ~1–2% das notas não caem num ataque claro (espalhadas, sem padrão corrigível).
- Partida automática de cada chart mais difícil das 20 músicas no jogo: 1.000.000 SSS em todas.
- tsc, 164 testes unitários, validador de charts e e2e: OK.

## Problemas conhecidos

- **Grade de batidas não 100%.** A grade só comanda as linhas de compasso e a pulsação do cenário, não o tempo das notas nem o julgamento. Ainda há trechos com a grade 10–20 ms adiantada e pontos de tempo desnecessários em várias músicas (efeito visual mínimo).
- Músicas esparsas têm poucas dificuldades (algumas só o Easy); duas ficam com Easy abaixo do mínimo normal (0,8 e 1,0 nota/s).
- Sem notas longas (hold) no pacote pessoal: nenhum método mediu o fim delas com precisão suficiente.
- Não testado em celular: latência real, taxa de atualização alta, GPU, bateria e aquecimento.

---

# NoteX 0.2.0 — segunda entrega

Ainda é protótipo. Testado em navegador (Chromium sem GPU) e no build do APK;
**nada foi testado em um celular real ainda**.

Instalar: `dist/NoteX-0.2.0.apk` (19,9 MB, versionCode 2). Instala **por cima** da 0.1.0
(mesma chave), mantendo recordes e configurações.

## Novidades (pedidos após a 0.1.0)

| Pedido | O que foi feito |
|---|---|
| Sons "com cara de IA" | SFX novos: kalimba, marimba, felt piano, sino e madeira, em Ré maior pentatônico (tom da música do menu), com leve variação a cada toque. Ouça `design/sfx-preview.ogg`. Detalhes em `docs/SFX.md` |
| Mais músicas | 6 originais novas (9 no total): Mirage Boss Rush (chiptune 175), Akatsuki Drive (J-rock de abertura 180), Prism Diva (estilo Vocaloid 150), Aurora Bloom (future bass 140), Maré Dourada (samba-pop 128), Horizon Crown (orquestral 140). 5 dificuldades cada, várias com 6 faixas |
| Megalovania, anime | **Importar minha música**: escolha arquivos seus; o jogo detecta BPM/offset e gera 5 dificuldades. Ficam só no aparelho ("Minhas músicas"). Ver `docs/IMPORT.md` |
| Menus mais bonitos | Todas as telas redesenhadas (vidro, profundidade, tipografia, disco pulsando na batida) |
| Tema fixo, só a cor muda | Personalização → **Cor do menu**: 10 cores + personalizada; recolore menu, paisagens e personagem ao vivo |
| Paisagens do mundo | 8 cenários novos (Fuji, Saara, fiorde com aurora, Rio, Alpes, Egeu, savana, Amazônia) e o menu viajando entre eles com o nome do lugar |
| Personagem | Sua arte da garota com keytar, recortada e animada (respira, balança, quica na batida, pisca, pula ao tocar nos botões, notas na cor de destaque). A idol vetorial "Lumi" ficou no código como alternativa |

## Testes (completo em `docs/TEST_REPORT_WAVE3.md`)

- 134 testes unitários, 41 charts válidos, 7 suítes e2e (inclui layout em 5 resoluções com 0 problemas e 0 alvos < 44 px), teste do importador e do áudio: tudo OK.
- Master completo de cada música nova com jogada perfeita = 1.000.000 SSS.
- 3 bugs corrigidos na revisão (o pior: um MP3 com tag "unsynchronised" gigante podia derrubar o app ao importar).

## Problemas conhecidos novos

- Não testado em celular: seletor de arquivos do Android, formatos que o aparelho decodifica, memória ao importar arquivos grandes (até ~400 MB de pico com 80 MB), som dos SFX no alto-falante, custo das paisagens e da personagem na GPU.
- A transição entre paisagens do menu desenha dois cenários por 4,5 s — medir em celular fraco.
- Músicas importadas: um BPM só por música; capa gigante embutida na tag pode pesar.
- A personagem é uma imagem única: o piscar é uma pintura por cima e os movimentos são do corpo inteiro.
- Músicas e charts novos foram ajustados por medição, sem ninguém ouvir ou jogar.

---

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
