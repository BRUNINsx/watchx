---
name: reels-estilo-tv
description: Edita Reels/TikToks verticais no estilo que o usuário pediu: a interface do app animando numa TV num quarto escuro, texto cinético e revelação do logo. Use quando pedirem vídeo, reels, tiktok, promo ou "editar daquele jeito" para o WatchX ou outro produto. Também guarda o que foi aprendido dos 8 vídeos de referência (ferramentas do Claude Code e padrões de edição).
---

# Reels no estilo "app na TV"

O modelo pronto fica em `videos/watchx-promo/` (projeto HyperFrames: HTML + GSAP renderizado para MP4).
As anotações completas dos vídeos de referência estão em `videos/APRENDIZADOS.md`. Leia esse arquivo
quando a pergunta for sobre as ferramentas citadas (Find Skills, Superpowers, Claude-Mem, Impeccable,
Task Observer, RTK, Context Mode, Headroom, OmniRoute, Claude Code Setup).

Antes de escrever ou mudar uma composição, carregue a skill `hyperframes`, que traz o contrato de render.
Rode o CLI como `node .claude/skills/hyperframes/scripts/plugin-cli.mjs <comando>` dentro da pasta do projeto,
ou `hyperframes <comando>` se ele estiver instalado globalmente.

## A receita (medida no vídeo de referência, ~13 s + o cartão final do TikTok)

1. **Cenário**, sempre visível: parede de ripas de madeira escura, a TV ocupando ~92% da largura
   (y ≈ 600–1176 em 1080×1920), o notebook na mesa e um abajur-orbe na cor da marca, com reflexo
   na mesa. Um brilho radial atrás da TV acompanha o brilho da tela. Vinheta nas bordas.
   Um leve balanço de câmera na mão (±6 px, ±0,25°). Nada de zoom lento no quarto.
2. **A interface se usando**, de 0 a ~7,7 s, um beat a cada ~1,5–2 s:
   a pílula da aba desliza (expo.out 0,45 s), um cartão cresce (scaleY de 0,45 para 1),
   uma lista expande com reações que entram com mola, e alguém digita um comentário
   e aperta o botão de enviar. A câmera faz zoom e pan *dentro* da tela (#cam, power2.inOut).
   Entre um beat e outro: desfoque 8–10 px e fade de 0,15–0,18 s.
3. **Texto cinético**, de ~7,8 a 11,4 s: três frases curtas, uma palavra a cada 0,10–0,12 s,
   de blur(8px) para 0 em 0,14 s, com uma palavra na cor de destaque.
   Avatares em pílula podem entrar no lugar de uma palavra ("Veja o que seus [ALM] assistem.").
4. **Logo**, de ~11,5 s até o fim (mínimo 2 s parado): o ícone entra com back.out(1.5)
   e depois a palavra se abre por uma máscara de largura (expo.out 0,6 s).
5. **Legenda de gancho** fixa a vídeo todo, no meio da tela, logo abaixo da TV: texto branco
   em negrito, 44 px, com sombra e um emoji ("Isso levou só 30 minutos com o Claude 😳").
   No `index.html` ela é a variável `hook`.
6. **Sem música.** O usuário põe um som em alta no próprio TikTok.

## Cuidados neste ambiente

- A rede bloqueia o cdn.jsdelivr: o GSAP fica em `assets/gsap.min.js`. Nunca aponte para um CDN.
- Emoji: declare `@font-face` para o "Noto Color Emoji" com um subconjunto do
  `/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf`, feito com
  `pyftsubset ... --text="😳😂🔥❤️"` (a fonte inteira tem 11 MB).
- Marque com `data-layout-ignore` a vinheta e o notebook decorativo, senão o `check` acusa texto coberto.
- Use a identidade do produto do usuário: logo, cores e fonte (no WatchX, `web/public/logo.svg`,
  `web/src/styles.css` e Manrope). Nunca use a marca de terceiros vista nas referências.
- Render: `hyperframes check`, depois `hyperframes snapshot --at ...` (olhe os quadros) e por fim
  `hyperframes render -o <arquivo>.mp4`. O render leva ~50 s para 15 s de vídeo.

## Outros padrões dos vídeos de referência (para outros formatos)

- Gancho no primeiro quadro: um número grande, uma pergunta ou o resultado. Nunca uma tela preta.
- Legenda palavra a palavra sincronizada com a fala, com uma palavra destacada
  (cor ou itálico serifado).
- Capítulos numerados (01–05) com um cartão do repositório (dono/nome, ⭐, licença) e o comando de instalação.
- Uma única cor de destaque por vídeo. CTA final: "Comenta PALAVRA que eu te mando o passo a passo".

## Variante: "tour de funcionalidades" com música (projeto `videos/watchx-features`)

Vertical 1080×1920, ~47 s, um corte por compasso da música. Feito para o pedido "mostrar tudo do app, fluido, com VFX e música".

- **Imagens reais do app:** grave o app web rodando (Vite em 127.0.0.1:5173) com Playwright em contexto mobile (390×844, dpr 2, `hasTouch`) e `Page.startScreencast` do CDP, depois junte os quadros com ffmpeg em 30 fps. Sala/sincronia/chat/call funcionam entre duas abas com um broker MQTT local (aedes) — reescreva o WebSocket do broker público para ele num init script. Hosts bloqueados (thumbs do YouTube, metahub live) → `ctx.route` servindo arquivos locais.
- **Música:** `hyperframes audio <mp3> --only bpm,sections,loudness,downbeats` acha o BPM, as seções e os tempos fortes. Use a seção mais alta (o refrão/clímax), começando um compasso antes da batida forte, e corte cada cena num downbeat. `<audio data-media-start=...>` escolhe o trecho.
- **Montagem gerada:** `build.py` lê a lista de cenas (clipe, ponto de entrada, título, palavra de destaque, transição, punch-in) e gera `index.html` a partir de `template.tpl` (o modelo não pode ter extensão .html na raiz, senão o check acha duas composições).
- **VFX à mão (GSAP):** transições whip, whip vertical, zoom, flash + tremida de câmera, glitch (saltos em `tl.set` + faixas RGB), giro retrato↔paisagem; brilho que pulsa em cada batida; faixa de luz em cada compasso; auroras e partículas; punch-in de 1.2–1.35× (mais que isso corta a interface); títulos palavra por palavra saindo do desfocado com separação de cor; `data-motion-blur="on"` na raiz (render ~1 quadro/s).
- **Regras que o check cobrou:** não animar `letterSpacing` (use `scaleX`); textos 2+ palavras precisam ~0.5 s + 0.3 s/palavra na tela; a última linha fica ≥ 2 s; títulos dentro de x 130–950 e y 300–1250; vídeo menor que a vaga → `tpad=stop_mode=clone` no corte.
- **Entrega:** uma versão com música e outra muda (`ffmpeg -an`), porque o TikTok/Instagram pode silenciar música com direitos autorais; o mp3 nunca vai para o git.

## Variante horizontal: "apresentação do app para o YouTube" (projeto `videos/watchx-apresentacao`)

1920×1080, mesma música e mesmos cortes de compasso, mas sem cortes secos: **uma tela contínua**. Cada funcionalidade é uma "estação" (celular de um lado, eyebrow numerado + título grande + uma frase curta do outro, lados alternando), espalhadas num caminho sinuoso com leve inclinação. A câmera (`#cam` com escala/rotação em volta do centro + `#world` com a translação) desliza de uma estação para a outra com `expo.inOut` em ~0.8 s, afastando até 0.74× no meio e chegando na batida. Palavras sobem de dentro de uma máscara, a palavra de destaque ganha um traço de marca-texto que cresce, o celular sobe no lugar enquanto a câmera chega.

- Vídeos de cada estação começam ~0.55 s antes e terminam ~0.3 s depois da vez dela, para a câmera nunca ver tela vazia no caminho.
- **Nunca posicione um tween em tempo negativo** (ex.: `t0 - 0.45` na primeira estação): o GSAP empurra a timeline inteira para frente e tudo sai da batida (os primeiros ~0.5 s ficam pretos). O template trava isso com `Math.max(0, …)` e um `throw` se algum filho começar antes de 0.
- `fromTo` da câmera em vários pontos da timeline precisa de `immediateRender: false` (senão o último criado define a posição inicial e a abertura mostra o lugar errado).
- Com `data-motion-blur="on"`, um zoom lento contínuo na câmera deixa a imagem toda levemente borrada nas partes paradas: a câmera fica parada entre as viagens; o movimento de "vida" vem dos celulares flutuando e das partículas.
