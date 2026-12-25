# TOMBO: o que está pronto e o que falta

Primeira versão jogável (item 19 do pedido). "Testado" quer dizer teste automático com a física
real, sem tela, em `tests/` (rode tudo com `tests/run.sh`). **Nada foi testado em celular ainda.**

## Pronto

### Personagem
- Andar, correr, disparar, agachar, deitar, rolar, escorregar, pular, com aceleração e freada naturais. `test_character`
- Parkour que mede o obstáculo: salto por cima, escalada, agarrar e percorrer borda, pular da parede,
  escada de mão, deslizar por baixo, mortal com pouso certo ou errado. `test_parkour`
- Ragdoll com 16 corpos, juntas com limite e massa por parte; 16 regiões de dano e fraturas; tropeço
  (física parcial), queda e levantada misturando física e animação. `test_character`
- 34 emotes: 10 danças, 8 gestos, 12 poses, 4 reações; roda com favoritos; o rosto acompanha.
- Pegar, carregar, arremessar, empurrar e puxar objetos; sentar; abrir portas; entrar e sair de carro.
- Editor: 6 cabelos, chapéus, óculos, camisas, calças, calçados, cores, altura e porte.

### Veículos
- 4 modelos próprios (Compacto Pipoca, Jegue 4x4, Raio GT, Trovão 7500): suspensão por roda, curva de
  aderência por superfície, motor, marchas, tração, freio de mão, arrasto e capotagem. `test_vehicles`
- Lataria que amassa onde bateu, vidros, faróis, portas, capô, para-choques e rodas que saem, direção que
  desalinha, motorista arremessado. `test_vehicles_damage`
- 9 melhorias em níveis (motor, turbo, pneus, suspensão, freios, para-choque, aerofólio, blindagem,
  gaiola) que mudam a física, e pintura. `test_flow` mede a diferença com o motor novo.

### Mapas
- **Vila Tombo**: praça, morro, avenida, praia, mega-rampa, boliche, demolição, martelos e telhados.
- **Campo Aberto**: pista oval, pátio e colinas. `test_world_maps`, `test_world_routes`
- 49 objetos (47 no Sandbox) com massa, resistência e quebra próprias; 8 mecanismos. `test_world_props`

### Carreira
- 8 fases com objetivos principais, extras e secretos, estrelas, medalhas e recordes. `test_career_levels`
- Um robô começa do zero, vence as 8 e compra cada uma só com o dinheiro ganho. `test_playthrough`
- Pontos por batida, fratura, distância, manobra e combo; repetir a mesma batida vale cada vez menos. `test_career`
- Loja e garagem; economia simulada para não travar o jogador. `test_economy`

### Sandbox
- Tudo liberado, sem objetivo. Ferramentas: Mão física, selecionar, mover, girar, tamanho, duplicar,
  excluir, congelar, física, colisão, ligar, impulso, explosão, pintar e acionar mecanismo.
- Voluntários com pose, dança, assento em carro e queda; você pode assumir qualquer um.
- Desfazer e refazer, gravidade, câmera lenta, cenas salvas (renomear, duplicar, abrir, excluir).
  `test_sandbox_*`, `test_flow`

### Interface, som e desempenho
- 9 telas de menu sobre cenário 3D, HUD por modo, pausa, resultado. `test_flow` abre todas e procura botão morto.
- Toque com posição, tamanho e transparência editáveis; controle Bluetooth. `test_ui_touch`
- Som e música próprios, sintetizados, que mudam com força e distância. `test_audio`
- Presets baixo, médio, alto e ultra, resolução dinâmica e orçamento de corpos físicos. `test_quality`
- Medido no preset médio: 192 a 272 desenhos por quadro nos pontos do mapa; 415 com uma pilha de 60
  objetos no Sandbox. Física e script: até 1,8 ms por quadro na máquina de desenvolvimento.

## Só um aparelho confirma
- FPS, aquecimento e memória. A máquina de desenvolvimento não tem placa de vídeo.
- Conforto dos botões de toque e controle Bluetooth de verdade.
- Os sons: foram medidos (volume, corte, emenda do loop), mas ninguém ouviu.

## Frágil
- **Primeiro Tombo**: quem desce entre 45 e 80 km/h não é arremessado e precisa repetir.
- **Demolição** e **Engavetamento** com o compacto sem melhorias passam com pouca folga.
- Objetivos extras e secretos: a regra tem teste, mas nem todos foram cumpridos jogando.
- O Jolt às vezes avisa "exceeded the maximum number of jobs" nos testes acelerados; em tempo real não apareceu.
- Em aparelho sem Vulkan (GL Compatibility) o jogo roda, com contraste mais duro e sombra serrilhada nos martelos.
- Multidão, pilhas grandes e 8 ragdolls juntos passam da meta de 250 desenhos.

## Falta (na ordem sugerida)
1. **Base personalizável** (áreas, construções, elevador, bancada, pisos). Não há botão no menu até existir.
2. **Editor de mapas** (terreno, estrada, clima, horário). Hoje o Sandbox salva objetos sobre os 2 mapas prontos.
3. **Mais mapas** dos 10 pedidos: rodovia, montanha, indústria, deserto, neve, estádio e outros.
4. **Mais veículos**: moto, bicicleta, sedã, SUV, van, ônibus, especiais.
5. Personalização visual do carro: adesivos, modelos de roda, acessórios.
6. Trânsito e pedestres com vontade própria.
7. Clima e hora do dia nos mapas prontos.
8. Assinatura de loja (hoje o APK usa chave de teste), ficha e política da Google Play.
