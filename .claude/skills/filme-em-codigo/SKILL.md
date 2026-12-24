---
name: filme-em-codigo
description: Edita filmes curtos feitos 100% em código (shaders GLSL, texto cinético, trilha sincronizada), no estilo dos vídeos "Edit made by Claude Opus". Use quando o usuário pedir uma edição "daquele jeito do Claude Opus", um filme de lançamento, um videoclipe, uma edição cinematográfica com mundos 3D, ou quiser escrever o prompt de um vídeo assim. Para a interface do app numa TV, use reels-estilo-tv.
---

# Filme em código

Modelo pronto: `videos/watchx-mesmo-segundo/` (34 s, 1080x1920, 30 fps). Copie a pasta e troque roteiro, texto e cenas.

| Arquivo | Papel |
|---|---|
| `musica.py` | sintetiza a trilha e grava o espectrograma dela (`numpy`, `scipy`, `pillow`) |
| `shaders.js` | uma cena por programa GLSL e o pós (bloom, desfoque de movimento, tom, grão) |
| `filme.js` | `ROTEIRO` (início, fim, função), texto e `window.seek(t)` |
| `render.mjs` | folha de contato (`--sheet=0.5,3,7`), trecho (`--range=12:14`) ou filme inteiro |

A análise do vídeo de referência e dos prompts está em `referencias.md`. Leia antes de escrever um roteiro novo.

## Ordem de trabalho

1. **Ideia em uma frase**, com um objeto que atravessa o filme. No modelo: dois cursores, um por pessoa, longe um do outro.
2. **Som primeiro.** Música do usuário: medir BPM, primeira batida forte e o drop (`librosa`). Sem música: compor em `musica.py`.
   Use BPM que dê quadros inteiros por batida: a 30 fps, 120 BPM = 15 quadros e 100 BPM = 18.
3. **Tabela de batidas** antes do código: compasso, imagem, texto (até 8 palavras), movimento, transição de saída.
   Se o usuário quiser aprovar antes, mostre esta tabela e pare.
4. **Cena mais difícil primeiro**, em um quadro parado. Depois o resto.
5. **Folha de contato** com um quadro por batida. Depois uma tira de quadros seguidos em volta de cada corte. Olhe as imagens e corrija.
6. **Render completo** só quando as folhas estiverem limpas. Depois confira o MP4 (lista no fim).

## Regras de edição

- O primeiro quadro já tem luz e texto. Nunca comece em preto.
- Todo corte cai em batida. Antes do drop, planos longos com a câmera em movimento contínuo. Depois, um plano a cada 0,5 a 1 s (na referência: 6 cortes antes, 68 depois).
- Antes do drop, tire tudo: cerca de 0,25 s de tela preta e silêncio. O contraste faz o impacto.
- Cada plano entra rápido e assenta: `t + 0.45*(1-exp(-8t))` na câmera e desfoque radial que decai em ~0,2 s.
- Texto palavra por palavra: sobe 26 px, sai de 9 px de desfoque e assenta em 0,3 s (`outExpo`), uma palavra por meia batida ou batida.
- Uma serifa para a voz do filme e uma mono para dados. Uma palavra colorida por frase, no máximo.
- Mundos em sequência alternam cor e luz (dourado, neon, areia, verde, azul, vermelho, cinza, laranja).
- Um dado real vale mais que um efeito: distância calculada, mapa verdadeiro, o espectrograma da própria trilha.
- O fim repete o começo com uma mudança. No modelo, os dois cursores terminam juntos.
- TikTok e Reels: nada importante nos 370 px de baixo nem nos 120 px da direita.
- Não copie marca, frase ou cena da referência. Copie o método.

## Regras de código

- Cada quadro é função só de `t`. Proibido `Date.now`, `requestAnimationFrame`, transição CSS, `Math.random` sem semente e estado entre quadros. Só assim o render pode ser paralelo.
- Cenas pesadas em 0,5 a 0,8 da resolução. Texto sempre em resolução cheia. O grão esconde a diferença.
- Desfoque de movimento no pós (16 amostras com ruído) custa muito menos que subquadros.
- Campo de altura: marcha com poucas oitavas e normal com muitas. A normal afasta o epsilon com a distância, senão cintila.

## Erros que já aconteceram

- Criar textura muda o vínculo e as flags `UNPACK_*`. Crie os alvos **antes** de vincular a textura do texto.
- Fonte chamada `Serif` colide com a família genérica `serif` do CSS e vira Times. Use um nome próprio.
- Curva de contraste `s*s*(3-2s)` com `s > 1` fica negativa e o branco vira azul. Limite a 0..1 antes.
- Clarão que decai devagar vira véu cinza. Decaimento de ~0,06 s.

## Conferência final

- Duração, resolução, fps e áudio com `ffprobe`. Trilha perto de -14 LUFS e pico até -1 dBTP.
- `blackdetect` e `freezedetect`: só os trechos planejados podem aparecer.
- Assistir por folha de contato tirada do **MP4**, não do navegador.
- Música com direitos autorais fica fora do git. Entregue também a versão sem som quando o usuário for usar um áudio do TikTok.
