---
name: edits-fandom
description: Faz edits estilo TikTok/AMV (anime, filme, série, jogo) com corte na batida, velocity, whip, flash, recorte de personagem, photo dump, legenda palavra a palavra e correção de cor. Use quando pedirem "edit", "faz uma edit", "edit de personagem", "igual aqueles vídeos", ou quando mandarem clips + música. SEMPRE pergunte estilo e materiais antes de começar uma edit nova.
---

# Edits de fandom

Regra do usuário: **aprender o estilo, não copiar**. Use a gramática das referências (`references/estilos.md`)
com ordem, texto e combinação próprios. Não coloque logo do TikTok, @ nem assinatura, a menos que peçam.

## 1. Pergunte antes (toda edit nova, e de novo ao entregar uma)

O usuário pediu isto explicitamente. Use AskUserQuestion se existir. O que já veio na mensagem não se pergunta.

1. **Estilo**: colagem/mangá, história em câmera, intro lenta + drop, limpo, diálogo + explosão, diálogo + drop seco, ou mistura.
2. **Clips**: quais arquivos, de quem é a edit (personagem, casal, obra), cenas obrigatórias. Peça sem marca d'água, 1080p, sem legenda queimada.
3. **Música**: arquivo de áudio e qual trecho/drop. Sem arquivo: entregar mudo com a grade de um BPM combinado, ou trilha sintetizada.
4. **Texto**: letra, diálogo legendado, nome, nenhum. Idioma.
5. **Formato e duração**: 1:1, 9:16 ou 16:9; segundos; clima (triste, hype, romântico, sombrio).

## 2. Ouça e olhe o material

- Referência nova: `python scripts/analisar.py ref.mp4 saida [fim_s]` e olhe as folhas. Transição só se entende a 20 quadros/s.
- Música: ache BPM e o drop com librosa; confira que os cortes caem no grave (±15 ms). Se o tempo varia, use a lista de batidas, não uma grade fixa.
- Clips: faça folhas de quadros, anote takes (tempo, enquadramento, direção do movimento, cor) antes de montar.
- Fala: extraia só o canal central se for 5.1 (`pan=mono|c0=FC`) e meça onde a fala começa e termina.

## 3. Monte

`scripts/engine.py` renderiza a partir de uma lista de takes. Exemplo completo: `videos/edit-teste-sintel/edit.py`.

```python
S(b(3), 317.92, .53, speed=(1.2,.8,1.6), grade='quente', cut='cutout')   # inicio, tempo na fonte, centro x (0-1)
```

- `cut`: `hard flash zoomout zoomin lens spin whipL/R/U/D cutout luma mix burn`. O motor acelera o take que sai na
  mesma direção do que entra: isso é o que faz parecer uma câmera só.
- `speed=(entrada, meio, saída)`: velocity. Rápido no corte, lento no meio; quadros intermediários por fluxo óptico.
- `pulses` (soco de zoom), `shake` (px), `split` (RGB), `flash`, `strobe`, `cards` (photo dump), `behind` (texto atrás da pessoa),
  `shrink` (quadro encolhe), `lock` (não usar quadros antes de `t`).
- `grade`: `neutro dialogo quente frio papel escuro`. Ajuste em `GRADES`; fonte já saturada pede menos.
- Legendas: `captions=[dict(words, times, end, font, size)]`, uma palavra por tempo.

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
- Render de 17 s em 1080×1080 a 60 fps: ~80 s com 4 núcleos. Vídeo de TikTok/filme/música comercial não vai para o git (repositório público).
- Entregue e pergunte: o que mudar neste, e os 5 itens da seção 1 para a próxima.

## Ambiente

`pip install opencv-python-headless numpy scipy librosa pillow onnxruntime`. Recorte: `isnet-general-use.onnx`
(github danielgatis/rembg, release v0.0.0) em `<trabalho>/models/isnet-general.onnx`. Fontes: raw.githubusercontent.com/google/fonts
(BarlowCondensed, PlayfairDisplay, Rajdhani) em `<trabalho>/fonts/`. Clips livres para teste: download.blender.org (CC BY, dar crédito).
