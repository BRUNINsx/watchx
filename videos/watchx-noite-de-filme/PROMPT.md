# Prompt: "Noite de filme" (WatchX, 66 s, horizontal)

Este é o prompt do filme desta pasta. Copie, troque o que estiver entre colchetes e use em outro chat para fazer uma variação.

---

Você é diretor(a), editor(a) e engenheiro(a) gráfico(a). Faça um filme de lançamento do **[WatchX]** inteiro em código e me entregue o MP4.

**ENTRADAS**
- Site: **[https://bruninsx.github.io/watchx/]**. Abra, crie perfis de demonstração, percorra todas as telas e fotografe em alta resolução. A interface do filme é a do site: não redesenhe nem invente tela.
- Fotografe **estados sucessivos** da mesma tela (cada letra digitada, cada mensagem, cada voto, cada pessoa que entra), porque eles viram a animação.
- No player, fotografe duas vezes, com o vídeo preto e com o vídeo branco. Com `cor = preto + filme × (branco − preto)` qualquer cena toca por baixo dos controles reais.
- Filmes na tela: só os abertos que o próprio site oferece (Sintel, Big Buck Bunny e Tears of Steel, da Blender Foundation, CC BY). Dê o crédito no fim.
- Música: **[componha uma trilha original em código, 120 BPM]**.
- Marca: fundo #0d0c10, violeta #9c74ff, lavanda #c2b4ff, menta #8ddcc4. Fontes: Manrope para o produto, serifada para a história. Frase: "O play é junto."
- Fatos permitidos: só o que você viu funcionando no site. Nada de números de usuários, prêmios ou promessas.

**DIREÇÃO**
- A ideia em uma frase: **três janelas do mesmo prédio passam três filmes diferentes; no fim, as três piscam com a mesma cena.**
- O filme abre e fecha no mesmo enquadramento. O que mudou entre os dois é o produto.
- Duas vozes: serifada quando fala das pessoas, Manrope quando mostra o site.
- Proibido: locução genérica, ícones flutuando, fundo de partículas sem função, tela parada por mais de 1 s, frase com mais de 5 palavras, texto em cima da parte que se quer mostrar.

**ESTRUTURA** (1 batida = 0,5 s; todo corte cai na batida)

| Tempo | O que se vê | Texto |
|---|---|---|
| 0–6 | Fachada à noite. Três janelas, três filmes, três cores de luz | Sexta, 21h. / Três amigos. / Três filmes diferentes. |
| 6–8 | Preto. Meio tempo de silêncio no fim | E se fosse um play só? |
| 8–10 | **Primeiro impacto.** A marca em metal | |
| 10–22 | Uma câmera só atravessa seis telas reais, 2 s cada | Entre só com um nome. / Tudo num lugar só. / Procure por gênero. / Escolha e dê o play. / Ou cole um link. / Volte de onde parou. |
| 22–24 | A música respira | Mas filme bom se vê junto. |
| 24–34 | A sala, estado por estado: criar, convidar, chat, votação, call | Abra uma sala. / Mande o link. / Conversem. / A turma escolhe. / E todo mundo se ouve. |
| 34–36 | Escuro, três aparelhos, contagem. Silêncio | 3 · 2 · 1 |
| 36–40 | **Segundo impacto.** Notebook e dois celulares com o mesmo quadro | A mesma cena. No mesmo segundo. |
| 40–44 | A cena ocupa um cinema; três cabeças na frente da tela | O sofá vira cinema. |
| 44–50 | Legendas, transmitir, TV e celular deitado | Ajuste a legenda. / Mande para a TV. / Ou leve no bolso. |
| 50–54 | Oito mundos em 3D, um por batida | um gênero por corte |
| 54–56 | Todas as telas do site viram um mural | |
| 56–60 | A marca em metal | O play é junto. |
| 60–66 | A mesma fachada. Agora as três janelas mostram a mesma cena | Um filme só. Endereço do site e créditos |

**CONSTRUÇÃO**
- 1920×1080, 30 fps, WebGL2 e Canvas 2D, sem servidor e sem relógio: `window.seek(t)` desenha o quadro do tempo `t` e nada mais.
- Cada tela do site é um objeto em 3D com espessura, reflexo no chão, foco e desfoque de movimento real (média de vários instantes do mesmo quadro).
- Elementos importantes (menu, cartões, mensagens) saem da tela e flutuam na frente dela.
- Renderize em trechos paralelos e una com ffmpeg. Trilha a −14 LUFS, pico de −1 dB.

**CUIDADOS**
- O texto da interface precisa ser legível: tela inclinada no máximo 25°, e parada pelo menos 1 s.
- O primeiro quadro já tem luz e imagem, porque ele vira a miniatura.
- Preto e silêncio de 0,25 s antes de cada impacto.

**CONFERÊNCIA**
1. Mostre uma folha com um quadro por segundo antes do render final e corrija o que estiver cortado, ilegível ou vazio.
2. Confira três quadros em volta de cada corte.
3. No MP4 pronto, confira duração, preto, congelamento e volume.

**INÍCIO**
Comece me mostrando as fotos do site e a tabela de batidas. Depois faça o filme.

---

## Depois da primeira versão

Peça uma mudança por mensagem, com o tempo: "em 0:28, deixe as mensagens maiores". Pedidos juntos demais desfazem o que já estava bom.
