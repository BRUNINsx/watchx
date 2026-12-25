---
name: edits-fandom
description: Faz edits estilo TikTok/AMV (anime, filme, série, jogo) com corte na batida, velocity, whip, flash, recorte de personagem, photo dump, legenda palavra a palavra e correção de cor. Use quando pedirem "edit", "faz uma edit", "edit de personagem", "igual aqueles vídeos", ou quando mandarem clips + música. SEMPRE pergunte estilo e materiais antes de começar uma edit nova.
---

# Edits de fandom

Regra do usuário: **aprender o estilo, não copiar**. Use a gramática das referências (`references/estilos.md`)
com ordem, texto e combinação próprios. Não coloque logo do TikTok nem @.

Padrões do usuário (valem sem perguntar):
- **Marca `brunx`** (minúsculas, sem parênteses): não fica o vídeo todo. São **exatamente 2 aparições por edit**, em takes sorteados, grande e ao lado da
  personagem (`behind=`, atrás do cabelo). O motor avisa se não forem 2. Escolha takes com espaço vazio de um lado; em fundo branco use `cor` escura.
- **Legenda não entra em toda edit**: só se o estilo ou o pedido precisar. Quando entrar, em **inglês**; português só se ele pedir.
- **Introdução padrão**: música e imagem sobem juntas em fade por ~5 s (cenas lentas em tela cheia, sem janela abrindo nem texto no preto) e a edit
  começa no instante em que a voz ou o drop entra.
- **Legenda de música**: caixa preta, letra **amarela**, um pouco menor que a da referência, uma palavra por vez, `[` na primeira e `]` só na última.
- Transições suaves, nada forçado, e **não a mesma em todos os cortes**: ele cansou do `wipe` repetido. Base: `suaveI`/`suaveO` (zoom in e zoom out suave e curto),
  escolhido pela cena; `wipe` só em 2 viradas da história. Aprovado em 25/12/2026 na V3 do Deku (`videos/edit-deku-earrings/edit_v3.py`): é o ponto de partida das próximas. Recorte ruim é pior que nenhum: se o recorte falhar, use take inteiro.
- Durante a edit, mantenha pelo menos 2 agentes conferindo ou ajudando, cada um com um foco (ex.: transições; legenda, marca e som).
- Quer bastante efeito, mas sem confundir a cena, e movimento fluido. Gostou das transições do primeiro teste. Vai pedir filme e também anime.

## 1. Pergunte antes (toda edit nova, e de novo ao entregar uma)

Fluxo combinado: ele manda clipes e música, **você faz todas as perguntas, e só monta depois das respostas**. Clipe e música chegarem não é licença para começar. Use AskUserQuestion se existir. O que já veio na mensagem não se pergunta.

1. **Estilo**, pelo nome: Paper Doll Collage, One-Breath Flow, Slowburn Drop, Silk Cut, Confession Burst, Cold Open Kill, Overdrive Flow, Smooth Transition, ou mistura.
2. **Clips**: quais arquivos, de quem é a edit (personagem, casal, obra), cenas obrigatórias. Peça sem marca d'água, 1080p, sem legenda queimada.
3. **Música**: arquivo de áudio e qual trecho/drop. Sem arquivo: entregar mudo com a grade de um BPM combinado, ou trilha sintetizada.
4. **Texto**: letra, diálogo legendado, nome ou nenhum (inglês por padrão).
5. **Formato e duração**: 1:1, 9:16 ou 16:9; segundos; clima (triste, hype, romântico, sombrio).

## 2. Ouça e olhe o material

- Referência nova: `python scripts/analisar.py ref.mp4 saida [fim_s]` e olhe as folhas. Transição só se entende a 20 quadros/s.
- Música: ache BPM e o drop com librosa; confira que os cortes caem no grave (±15 ms). Se o tempo varia, use a lista de batidas, não uma grade fixa.
- Clips: faça folhas de quadros, anote takes (tempo, enquadramento, direção do movimento, cor) antes de montar.
- Fala: extraia só o canal central se for 5.1 (`pan=mono|c0=FC`) e meça onde a fala começa e termina.

## 3. Monte

`scripts/engine.py` renderiza a partir de uma lista de takes. Exemplo completo: `videos/edit-teste-sintel/edit.py`. Para o estilo Paper Doll Collage use `scripts/colagem.py` (exemplo: `videos/edit-deku-earrings/edit_v4.py`).

```python
S(b(3), 317.92, .53, speed=(1.2,.8,1.6), grade='quente', cut='cutout')   # inicio, tempo na fonte, centro x (0-1)
```

- `cut`: `hard flash zoomout zoomin lens spin whipL/R/U/D cutout luma mix burn blot streak flip vortex dolly pushL/R/U/D wipeD/U/L/R`. `wipe` é a Smooth Transition: o próximo take desliza por cima com borda macia. `suaveI`/`suaveO`: zoom curto para dentro/fora com fusão de 5 quadros. `vortex` e `dolly` continuam o giro/zoom de um take no outro; `push` traz o próximo take empurrando o atual; `cutout` aceita `from='Z'` (vem da câmera). Cena escura: `clareia=True` ajuda o recorte; se o motor avisar que não achou a personagem, troque o `t` ou use `push`. O motor acelera o take que sai na
  mesma direção do que entra: isso é o que faz parecer uma câmera só.
- `speed=(entrada, meio, saída)`: velocity. Rápido no corte, lento no meio; quadros intermediários por fluxo óptico.
- `pulses` (soco de zoom), `shake` (px), `split` (RGB), `flash`, `strobe`, `cards` (photo dump), `behind` (texto atrás da pessoa),
  `shrink` (quadro encolhe), `lock` (não usar quadros antes de `t`).
- `fx=[(nome, opções)]` (`scripts/fx.py`), na ordem dada. Com recorte da personagem: `contorno` (neon), `paralaxe` (fundo 2.5D),
  `clones` (cópias coloridas abrindo), `rastro` (eco). No quadro todo: `rays` (raios de luz), `zoomblur`, `leak` (luz de filme),
  `particulas` (brasa, neve, poeira), `manga` (vira página), `glitch`, `negativo`, `tiras`, `grao`. Dois a quatro por take; cor do efeito igual à do take.
  Segunda leva, com recorte: `lightning` (raios no contorno), `aura` (chama), `subjectlock` (fundo corre, personagem nítida), `speedlines`.
  No quadro todo: `ink` (traço no papel que ganha cor), `impact`, `smear` (pixels esticam), `duotone` (pisca de cor), `flare`, `shockwave`, `chroma`.
- `float` (0-1): câmera flutuando sem parar, igual em todos os takes; `shutter` 1.5: desfoque de movimento. É o que deixa fluido.
- Clipe com menos de 1080 px de altura: `amplia='<...>/animevideov3.pth'` no `prepare` (só anime, ~5 s por quadro por núcleo; faça a prévia sem).
- Clipe com quadros repetidos (24 q/s dentro de 30 ou 60) engasga: o motor tira os repetidos e redistribui o tempo sozinho. Para cena limpa e fluida use `sfps=30`.
- Scenepack em câmera lenta: `sfps=12` e `speed` de 2 a 8. Tempo na fonte continua em segundos do arquivo.
- Anime: arte quase parada pede `paralaxe`, `contorno` e `particulas`; use o modelo `isnet-anime.onnx` (`model=` no `prepare`).
- `grade`: `neutro dialogo quente frio papel escuro`. Ajuste em `GRADES`; fonte já saturada pede menos.
- Legendas: `captions=[dict(words, times, end, font, size, cor, stretch, firme)]`, uma palavra por tempo; `firme=True` não pisca a cada palavra.
  A letra vem da etiqueta do MP3 com tempo medido na voz, num arquivo fora do git: letra de música não entra no repositório.

Princípios que valem para todos os estilos:
1. O corte manda: 1 por batida no drop. Guarde meia batida e um quarto de batida para uma rajada só, perto do fim.
2. Contraste de energia: intro calma, drop, respiro de 2 batidas, rajada, final lento.
3. No máximo uma transição chamativa por corte, e corte seco entre elas. Flash em 1 de cada 3 cortes.
4. Rosto ou olho no centro do quadro no instante do corte. Direção do movimento continua de um take para o outro.
5. Conte algo (busca, perda, encontro). Lista de takes bonitos sem ordem não prende.

## 4. Confira e entregue

- `edit.py ... sheet a b passo saida.jpg` para olhar; depois do render, olhe folhas de 20 quadros/s em todas as transições.
- O motor imprime `AVISO: corte dentro do take`: corrija sempre, é um corte fora da batida.
- Confira texto legível e dentro do quadro, primeiro quadro que não seja preto, áudio e vídeo com a mesma duração.
- Som: skill `audio-listening` (espectrograma, forma de onda, LUFS sem chave; descrição por modelo de áudio só com chave do OpenRouter).
  Sem a chave, diga que o som foi visto e medido, não ouvido.
- Grão pesa: comprima a entrega (`-crf 23 -maxrate 14M -bufsize 20M`, ~20 MB em 17 s).
- Render de 17 s em 1080×1080 a 60 fps: ~80 s com 4 núcleos. Vídeo de TikTok/filme/música comercial não vai para o git (repositório público).
- Entregue e pergunte: o que mudar neste, e os 5 itens da seção 1 para a próxima.

## Ambiente

`git clone --depth 1 https://github.com/wolframs/claude-audio-listening-skill ~/.claude/skills/audio-listening` (sem licença: não copiar para este repositório).

`pip install opencv-python-headless numpy scipy librosa pillow onnxruntime`. Recorte: `isnet-general-use.onnx`
(github danielgatis/rembg, release v0.0.0) em `<trabalho>/models/isnet-general.onnx`. Ampliação: torch de download.pytorch.org/whl/cpu
e `realesr-animevideov3.pth` (github xinntao/Real-ESRGAN, release v0.2.5.0). Fontes: raw.githubusercontent.com/google/fonts
(BarlowCondensed, PlayfairDisplay, Rajdhani) em `<trabalho>/fonts/`. Clips livres para teste: download.blender.org (CC BY, dar crédito).
