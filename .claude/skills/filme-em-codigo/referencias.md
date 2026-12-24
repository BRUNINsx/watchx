# Referências: o vídeo e os prompts

## O vídeo analisado (dezembro de 2026)

TikTok vertical, 576x1024, 30 fps, 105 s, com três filmes sobre a mesma música, um por versão do modelo.
Tempo medido por análise automática: ~112 BPM (batida de ~0,53 s), volume quase constante, -10,2 LUFS. O drop fica em 52,9 s.

| Faixa | O que faz | O que ensina |
|---|---|---|
| De cima (4.6) | texto e barras sobre preto, planos longos | correto, mas parece apresentação de slides |
| De baixo (5.5) | logo de partículas, dados animados, números grandes | uma forma diferente para cada dado (barra, coluna, anel, área) |
| Do meio (5.6) | filme com voz própria, mundos 3D e dados reais | **o padrão a seguir** |

Cortes detectados nos primeiros 101 s (mudança brusca de imagem, limiar 0,18; clarões também contam):

| Faixa | Total | 0–26 s | 26–52 s | 52–78 s | 78–101 s |
|---|---|---|---|---|---|
| 4.6 | 7 | 2 | 1 | 4 | 0 |
| 5.6 | 74 | 4 | 2 | 30 | 38 |
| 5.5 | 59 | 12 | 18 | 20 | 9 |

A faixa do meio quase não corta antes do drop (6 vezes) e corta 68 vezes depois. Esse contraste é a maior lição de ritmo do vídeo.

### A faixa do meio, plano a plano

| Tempo | Plano | Técnica |
|---|---|---|
| 0–9 s | texto digitado sobre água preta, com reflexo; cursor laranja | reflexo deslocado por ruído; o cursor é o fio condutor |
| 9–13 s | a câmera entra no cursor, vira tabela de números e abre até o espectrograma da música | um único movimento de escala |
| 13–17 s | o espectrograma tomba e vira montanha; "achei a batida", "achei o drop" | dado real como cenário |
| 18–24 s | cilindro de caixa de música feito de código | metáfora literal do texto |
| 24–29 s | 1950, preto e branco, um rato no labirinto; só a trilha é colorida | troca total de linguagem, cor só no que importa |
| 29–52 s | milhares de etiquetas voando, com o ano correndo; o material muda por década | acúmulo que cria tensão |
| 52–53 s | tela preta, quatro palavras | o vazio antes do drop |
| 53–59 s | título em relevo iridescente feito das etiquetas, quatro ângulos | o resultado do acúmulo |
| 59–64 s | oceano, deserto, alpes, cidade, gelo, lava, lua, um por ~0,8 s, com uma linha de código embaixo | mesma moldura, conteúdo mudando |
| 64–70 s | água, gravidade, fogo, floresta até o átomo | zoom de escala contínuo |
| 70–98 s | placares, comparação lado a lado, números, bastidores do próprio filme | prova depois da emoção |
| 98–101 s | volta à água do começo: uma pergunta | final em laço |

O filme mistura shader com render de software 3D: a tela mostra código `bpy` e `CYCLES` (Blender) e o crédito "using 3D software".
Este ambiente não tem placa de vídeo, então o modelo da pasta `videos/` usa só shader.

## Como são os prompts desse tipo de vídeo

O autor do vídeo não publicou o prompt, e a busca não o encontrou. O filme diz "One prompt", sem mostrar o texto.
O que segue vem de prompts publicados por outros criadores para o mesmo tipo de filme.

### Anatomia que se repete

1. **Entradas**: o que o modelo recebe ou deve perguntar antes (música, logo, telas, fatos).
2. **Direção**: a ideia, o clima, a paleta, a tipografia e uma lista de proibições.
3. **Estrutura**: tabela por compasso e batida, com um evento em cada uma.
4. **Construção**: duração, resolução, fps, tecnologia, `seek(t)` sem relógio nem sorteio.
5. **Cuidados**: erros conhecidos, efeitos sonoros alinhados pelo pico, volume final.
6. **Conferência**: renderizar quadros parados, olhar, corrigir e só então exportar.
7. **Início**: "mostre a tabela de batidas antes de escrever código".

Os prompts curtos também existem ("me surpreenda") e dão liberdade de história. Os longos têm ~2.200 a 4.100 caracteres.
O que todos fixam: formato, duração e ritmo. O que deixam livre: história e desenho das cenas.
Vários resultados "de um prompt só" levaram duas rodadas ou mais. Depois da primeira versão, peça **uma mudança por mensagem**.

### Modelo de prompt (preencha os colchetes)

```text
Faça um filme de [34] s, [1080x1920], 30 fps, todo em código. Nada de vídeo de banco nem gerador de vídeo.

ENTRADAS
- Assunto: [produto ou história]. Fatos que podem aparecer: [lista]. Não invente nenhum outro.
- Música: [arquivo ou "componha uma a 120 BPM"]. Meça BPM, primeira batida forte e drop antes de tudo.
- Marca: [logo, cores, fonte]

DIREÇÃO
- Ideia em uma frase: [...]
- Quem fala: [primeira pessoa / narrador]. Frases de até 8 palavras, em português.
- Objeto que atravessa o filme: [cursor, linha, bola...]
- Imagens que quero ver: [mundos, dado real, letra em relevo...]
- Proibido: aparência de slide, partículas sem motivo, elástico exagerado, texto pequeno, tela parada.

ESTRUTURA
- Verso calmo, subida, 0,25 s de silêncio, drop em [12] s, sequência de mundos (1 por segundo), marca, volta ao começo.
- Todo corte em batida. Algo muda em cada batida depois do drop.

CONSTRUÇÃO
- Cada quadro depende só de seek(t). Render em paralelo, MP4 H.264 com a trilha a -14 LUFS.

CONFERÊNCIA
- Mostre a tabela de batidas e [espere meu ok / siga direto].
- Antes do render final, faça folha de contato com um quadro por batida e uma tira em volta de cada corte.
  Olhe, liste os defeitos e corrija.
```

### Pedidos bons para a segunda rodada

- "Entre 14 e 22 s, deixe os mundos mais lentos: 6 em vez de 8."
- "O texto do segundo 8 está difícil de ler. Só isso."
- "Troque a paleta para [cor], sem mexer no tempo."

## Fontes lidas

- Prompts: [X-RayLuan/awesome-opus-5-5-video-prompts](https://github.com/X-RayLuan/awesome-opus-5-5-video-prompts) (lido em parte), [joeseesun/opus-video-prompts](https://github.com/joeseesun/opus-video-prompts), [Jing Shi](https://jingshi.substack.com/p/steal-these-prompts-4-product-launch), [APIMaster](https://apimaster.ai/blog/claude-opus-5-5-video-prompts), [PixTV](https://www.pixtv.ai/opus-5-6)
- Método e skills: [motionmaxxing](https://github.com/Tejashmakwana/motionmaxxing) (Apache-2.0), [motion-graphics-skills](https://github.com/charlie947/motion-graphics-skills) (MIT), [opus-js-animations](https://github.com/klsoen/opus-js-animations) (MIT), [video-shotcraft](https://github.com/Vincentwei1021/video-shotcraft), [PDoomVideo](https://github.com/JohnHeibel/PDoomVideo/wiki), [apiyi: seek(t)](https://help.apiyi.com/en/claude-video-seek-time-function-frame-rendering-en.html)
- Shaders: Inigo Quilez, [relevo](https://iquilezles.org/articles/terrainmarching), [distorção de domínio](https://iquilezles.org/articles/warp), [fbm](https://iquilezles.org/articles/fbm) (vistos só no resumo da busca)

Nenhum código dessas fontes foi copiado para o repositório.
