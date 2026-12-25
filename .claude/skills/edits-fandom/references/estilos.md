# Estilos medidos nas 6 referências do usuário (24/12/2026)

O cartão final do TikTok (logo + @) e as assinaturas dos editores ficam fora: não fazem parte do estilo.
Os números são ponto de partida. A regra do usuário: **aprender o estilo, não copiar**. Nunca refaça a
mesma sequência de cenas, o mesmo texto ou a mesma assinatura de uma referência.

**Nomes oficiais** (pedido do usuário: em inglês, para chamar pelo nome depois). São nomes nossos, não termos da comunidade.

| # | Nome | Em uma linha | Efeitos e cortes que o definem |
|---|---|---|---|
| 1 | **Paper Doll Collage** | página de mangá viva, recortes deslizando | `ink`, `manga`, corte `cutout` e `streak`, grade `papel` |
| 2 | **One-Breath Flow** | uma cena só que parece um plano sem corte | corte `zoomin/zoomout`, `flash` a cada 2–3 cortes, letra opcional |
| 3 | **Slowburn Drop** | intro lenta que explode, cada corte com uma transição | corte `blot`, `whip`, `lens`, `spin`; `subjectlock`, `leak` |
| 4 | **Silk Cut** | cinema limpo, corte seco na batida | corte `hard/mix`, nome em serifa ao lado, zero tremida |
| 5 | **Confession Burst** | conversa calma e depois rajada de cor | legenda em caixa, `cards`, `duotone`, `clones`, `smear`, `shrink` |
| 6 | **Cold Open Kill** | diálogo e drop seco, sombrio | corte `hard` na frase musical, `duotone`, `flare`, grade `escuro` |
| 7 | **Overdrive Flow** | nosso, para luta de anime: One-Breath Flow + Slowburn Drop no máximo de efeito | `impact`, `lightning`, `aura`, `shockwave`, `speedlines`, rajada de ¼ de batida |
| 8 | **Smooth Transition** | nome dado pelo usuário, 7ª referência | `cut='wipeD'` e variações, takes limpos com câmera lenta contínua, fotos empilhando devagar |

Termos que o público usa e a pesquisa confirmou: *velocity edit* (velocidade variando dentro do clipe), *flow edit* (transições contínuas),
*impact frame* (quadro único de alto contraste no golpe), *Symbiote Style* (recorte com letra atrás), *Prem Style* (diálogo no preto, depois o quadro abre).

| # | Apelido | Conteúdo | Ritmo medido | Cor |
|---|---|---|---|---|
| 1 | **colagem / mangá** | artes paradas + recortes | 1 corte a cada 0,4–0,95 s, sem intro longa; o trecho inteiro repete (loop de ~7,5 s) | papel: creme esverdeado, pouca saturação, brancos quentes |
| 2 | **história em câmera** | anime, uma cena só, em ordem | 1 corte por batida, 115 BPM (0,52 s), regularidade 0,98 (0–1, cortes principais) | alto contraste, sombras quase pretas, verde e laranja |
| 3 | **intro lenta + drop** | filme, vários takes da personagem | intro de 12 s com texto na letra; no drop 1 corte por batida, 95 BPM (0,63 s), 0,99 | intro laranja/teal; depois cada take com cor própria |
| 4 | **limpo / cinematográfico** | filme, 60 fps | 1 corte por batida, 111 BPM (0,54 s); a maioria dos cortes cai a ±15 ms do grave | cor do filme com contraste, sem brilho exagerado |
| 5 | **diálogo + explosão** | anime: cena falada, depois abertura | ~10 s de fala; depois 1 corte por batida (139 BPM, 0,43 s) e rajadas de meia batida | azul-noite saturado contra dourado |
| 6 | **diálogo + drop seco** | filme: conversa, depois montagem | ~11 s de fala; depois cortes secos de 0,3–0,7 s que seguem a frase musical, não uma grade fixa | verde-petróleo, contraste forte, luzes estouradas com brilho |

## 1. Paper Doll Collage (colagem / mangá)
- Um take entra **por cima** do anterior: a personagem recortada desliza de lado (~0,2 s) enquanto o fundo antigo desfoca.
- Adesivos com borda de papel irregular; a câmera segue de um para o outro com o fundo desfocado (profundidade falsa).
- Quadro de transição quase branco com riscos horizontais (whip + estouro), depois a imagem assenta de zoom 1,3 para 1.
- O desenho se redesenha dentro do adesivo (linha, depois cor). Texto cômico pequeno ao lado da cabeça ("??????!!!").
- **Módulo próprio**: `scripts/colagem.py` (`peca`, `cena`, `boneco`, `raios`, `confete`). Exemplo completo: `videos/edit-deku-earrings/edit_v4.py`.
- **Medido na referência**: o boneco percorre a cada 0,05 s de 50 a 70 % do que falta e não passa do ponto; sozinho ocupa 55 a 70 % da tela, em grupo 20 a 35 %; no máximo 3 recortes juntos; inclinação de até 3 a 5°; margem de papel com cantos retos de tesoura; papel RGB 232, 229, 212; sombras quentes.
- **O que muda para esta pessoa**: 1,1 a 1,5 s por cena (a referência troca a cada 0,45 s e cansa), o desenho continua vivo dentro do recorte, e cada entrada vem de um lado ou de um jeito diferente (boneco por cima, folha rasgada, zoom suave).
- **Recorte**: rode o modelo no quadro inteiro e corte depois (no quadro já cortado ele pega o fundo). Fundo branco: tire o branco ligado às bordas, assim olhos e dentes ficam. Lado em que a fonte corta o corpo ou o cabelo fica fora da tela. Cena sem recorte limpo entra como `'folha'` (foto rasgada).
- **Nunca folha vazia**: o boneco chega junto com o rasgo (`em` de -0,20 a -0,30 s).
- **Traço que ganha cor no drop**: a personagem espera em nanquim no papel e a cor escorre na batida, com sol de papel atrás.

## 2. One-Breath Flow (história em câmera)
- Sem efeito de sobra: o que move é a **câmera**. Curva em quadros de 30 fps: ~6 % de zoom nos 3 quadros antes do corte,
  ~15 % assentando nos 10 depois. Nitidez cai só nos 2 quadros em volta do corte (motion blur).
- Flash branco a cada 2–3 cortes: 1 quadro cheio + 2 quadros de saída.
- Letra da música em inglês entre colchetes, itálico condensado, no meio da tela, somando uma palavra por vez.
- Termina com fade: branco, cinza, preto (~1 s).

## 3. Slowburn Drop (intro lenta + drop)
- Intro: 1 take longo em velocity, texto em duas linhas e duas fontes (condensada reta + itálica) no meio do quadro.
- Virada do drop: a imagem vira manchas pretas desfocadas e a nova cena vaza por elas (luma).
- Depois, transições variadas, uma por corte: whip lateral com luz estourada, zoom com lente (olho de peixe), giro, dissolve.
- O movimento de dentro da cena (queda, giro de cabeça) já serve de ligação entre dois takes.

## 4. Silk Cut (limpo)
- Corte seco ou mistura de 2–4 quadros. Zero tremida, zero flash. A escolha do take é o efeito: olhar para a câmera na batida.
- Ligação por ação: chama, mão, salto. Nome em serifa fina e muito alta ao lado da pessoa, em 3 momentos.

## 5. Confession Burst (diálogo + explosão)
- Fala com **legenda em caixa preta** pequena, itálica, uma palavra por vez.
- Photo dump: fotos estalam empilhadas sobre o rosto (olho), uma a cada ~0,1–0,2 s.
- O quadro encolhe no preto com borda macia e separação RGB. Furos no quadro revelam a próxima cena. Clones azul/amarelo.
- Flash branco em quase todo corte da parte rápida, 1 quadro cheio + ~3 de saída.

## 6. Cold Open Kill (diálogo + drop seco)
- Legenda em caixa preta, palavra por palavra, colchete que abre e só fecha na última palavra.
- Primeiro take do drop é escuro e fechado (um olho, um capacete). Nada de zoom: a força vem de cor + corte.
- Pisca-pisca de cor/exposição (normal, dourado, quase preto) por ~0,3 s antes do fim, e um take calmo para fechar.

## 8. Smooth Transition
- Nenhum corte seco: o próximo take desce por cima do atual com borda esfumada, em ~0,18 s (5 a 6 quadros a 30/s). Os dois continuam se movendo.
- Cada take fica ~0,42 s, limpo, com deriva lenta e leve zoom. Batida medida: 0,616 s (97 BPM).
- Depois de 4 ou 5 takes, fotos inclinadas com borda escura fina empilham em fundo claro, uma a cada ~0,5 s, girando devagar.
- Um clarão branco e a sequência volta com luz roxa e rosa por cima.
- Nosso uso: o usuário achou o `wipe` em todo corte repetitivo. Use `suaveI`/`suaveO` como base e `wipeD` só nas viradas (voz entra, luta vira calma);
  no máximo um efeito leve por take.

## Técnicas pesquisadas (dezembro de 2026)
- **Anime e câmera lenta**: o desenho anda a 12 ou 8 quadros/s dentro dos 24. Interpolar com quadros repetidos dá movimento aos trancos:
  tire as repetições antes (o motor **ainda não faz isso**; scenepack já em câmera lenta não precisa). Falha em piscada, giro e objeto cruzando: troque o take.
  Fonte: lolligerjoj.wordpress.com, guia de Twixtor para anime.
- **Curva de velocity**: normal, acelera rápido, freia no pico, com o pico na batida (guia de curva de velocidade do CapCut).
- **Motion blur**: média de ~8 subquadros, antes dos outros efeitos (mesmo guia de Twixtor).
- **Tremida**: sobe em 3 quadros, some em 5, imagem a 105–110 % para esconder a borda (aejuice.com). S_Shake: horizontal 2x a vertical, borda espelhada.
- **Brilho**: vem depois da cor; raio maior no azul que no vermelho (S_Glow: 1 / 1,2 / 1,4), borisfx.com.
- **Impact frame**: monocromático, contorno duro, fração de segundo (blog.sakugabooru.com/glossary). Usamos 2–3 quadros de 24, alternando com o negativo.

## Revisão contra as 6 referências (o que a V1 do Deku errou)
- **Movimento não pode inverter no corte**: se o take sai com zoom para dentro, o próximo entra no mesmo sentido (`dolly`, `vortex`).
- **Primeiro quadro do take já nasce desfocado** e limpa em 8 a 10 quadros de 60. Um quadro nítido solto no corte parece defeito.
- **O próximo personagem aparece antes do corte** (0,2 a 0,25 s) em 3 a 5 cortes da edit. Fundo escuro no take novo; recorte ruim vira véu: use `push`.
- **Nada de borda esticada** (`smear` na saída) emendada em corte: parece falha. Use `push`.
- **A batida mostra imagem**, nunca preto ou papel vazio: a mancha fecha antes da batida.
- **Um eixo de cor** (azul e verde escuros) com o laranja como acento em 2 ou 3 takes. Metade dos fundos perto do preto.
- **Um efeito principal por take**. Mais energia vem de mais cortes, não de camadas.
- **Abertura**: frase palavra por palavra no preto, última palavra maior; depois o quadro abre em degraus na batida até o drop. Exemplo: `videos/edit-deku-earrings/edit_v2.py`.
