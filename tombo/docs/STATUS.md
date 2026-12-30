# TOMBO: o que está pronto e o que falta

Versão 0.5.0, sobre a primeira versão jogável (item 19 do pedido). "Testado" quer dizer teste automático com a física
real, sem tela, em `tests/` (rode tudo com `tests/run.sh`). **Nada foi testado em celular ainda.**

## Novo na 0.5.0
- Bonecos do Sandbox com cabeça própria (`src/npc/`): nome, jeito, medo, raiva, confiança e memória. Falam em balões
  (dá para desligar), cumprimentam, conversam, dançam junto, desviam de carro, fogem de explosão. São regras rodando no
  aparelho, sem internet; não é um modelo de linguagem. `test_npc`
- Quem apanha vai para cima: devolve empurrão, briga no soco (`FightMoves`) até alguém cair; o botão de empurrar vira
  soco contra quem está brigando com você. Amigos defendem, medrosos fogem. `test_npc`
- Primeiros socorros (`NpcCare`, `PersonCarry`): carregam quem apagou para longe do perigo, ajoelham e curam; machucados
  e em paz, sentam e se curam sozinhos. `test_npc`
- Pistola (Sandbox > Força): derruba, mata, fura pneu, trinca vidro, estoura objeto. Todos correm do tiro, e quem viu
  uma morte não deixa mais o jogador chegar perto. Sem sangue; Desfazer ou Levantar ressuscita. `test_npc`
- Ordens no painel do boneco: fica aqui, passeia, me segue, arruma briga, sem reação. Vão no salvamento. `test_npc`
- Cotovelo não dobra mais para trás em queda violenta. `test_character`

## Novo na 0.4.0
- Tombo ativo: empurrado, dá passos e abre os braços para não cair (`RagdollBalance`); se perde o equilíbrio, põe as
  mãos no chão, protege a cabeça, se debate no ar e se contorce segurando onde dói (`RagdollReflex`). `test_character`
- Levanta com a mão onde dói e manca se foi a perna, por alguns segundos (`SorePose`). `test_character`
- Botão Pegar empurra quem está na frente; correndo, empurra mais forte. `test_character`
- Com muita gente caindo, quem ainda está se equilibrando não congela mais no meio da queda.

## Novo na 0.3.0
- Personagem trocado por um corpo humano esculpido (MakeHuman, CC0): rosto, olhos, dentes, 10 expressões, cabelos com
  fios, roupas com textura e dobras. Mesmo esqueleto, então animações e ragdoll não mudam. `test_character_model*`
- Ombros na altura certa (`IKMath.settle_shoulders`), corpo menos inflado e parado ereto e relaxado (`Parado_Loop`).
- Carros com verniz, reflexo de céu e horizonte, cromados e vidros novos. `test_vehicles_detail`

## Novo na 0.2.1
- Listas e faixas de categorias rolam com o dedo, com embalo (`TouchScroll`). `test_ui_scroll`, `test_sandbox_panel`
- Menos calor: menu e pausa parados a 30 quadros, qualidade automática até a média, média em 720 linhas, e alívio
  quando o Android avisa que esquentou (`HeatGuard`; a leitura da temperatura só roda em aparelho). `test_quality`

## Novo na 0.2.0
- Corrida em um toque (liga e desliga; dá para voltar a segurar nas Configurações), 9 m/s. `test_ui_touch`
- Modelo do personagem refeito e 13 animações novas: trote, corrida, arrancada, freada, meia-volta, pousos,
  tropeço, levantar e gestos parado. Pé patina no máximo 0,14 m/s. `test_character`, `test_character_model*`
- Carros explodem, viram carcaça e jogam longe quem está perto (pode desligar). `test_vehicles_explosion`
- Carros com motor, painel, suspensão, luzes de freio e ré e sujeira. `test_vehicles_detail`
- Mapas Sertão, Arena Tombo e Serra Gelada, com 6 fases. `test_world_sertao`, `_arena`, `_serra`, `test_career_maps`
- Vila Tombo com fachadas, ruas e carros estacionados detalhados.
- Poeira, pegadas, vento, torcida e uma música por mapa novo. `test_audio`

## Pronto

### Personagem
- Andar, correr, disparar, agachar, deitar, rolar, escorregar, pular, com aceleração e freada naturais. `test_character`
- Rola sozinho ao cair correndo e freia antes da beirada.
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
- **Sertão**: rodovia, posto, ferro-velho, cânion. **Arena Tombo**: loop, aro de fogo, globo, contêineres.
  **Serra Gelada**: descida em curvas, lago com placas, rampa de esqui, teleférico.
- 62 objetos (60 no Sandbox) com massa, resistência e quebra próprias; 8 mecanismos. `test_world_props`

### Carreira
- 14 fases com objetivos principais, extras e secretos, estrelas, medalhas e recordes. `test_career_levels`
- Um robô começa do zero, vence as 14 e compra cada uma só com o dinheiro ganho. `test_playthrough`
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
- Medido no preset médio (`tools/perf.sh render [--map=]`): 122 a 239 desenhos por quadro nos pontos dos 5
  mapas (meta 250). Pilha de 60 objetos no Sandbox: 395; batida com motorista: 235. Física e script: até 1,8 ms por quadro na máquina de desenvolvimento.

## Só um aparelho confirma
- FPS, aquecimento e memória. A máquina de desenvolvimento não tem placa de vídeo.
- Conforto dos botões de toque e controle Bluetooth de verdade.
- Os sons: foram medidos (volume, corte, emenda do loop), mas ninguém ouviu.

## Frágil
- **Primeiro Tombo**: quem desce entre 45 e 80 km/h não é arremessado e precisa repetir.
- **Demolição** e **Engavetamento** com o compacto sem melhorias passam com pouca folga.
- Objetivos extras que o robô ainda não cumpriu: Sertão (derrapagem de 40 m, segredo do posto), aro de fogo
  ("Bis") e descida da Serra (derrapagem de 120 m, capotar, terceira estrela). Podem estar difíceis demais.
- Neve e folhas atravessam telhados; água só respinga em superfícies de água.
- O Jolt às vezes avisa "exceeded the maximum number of jobs" nos testes acelerados; em tempo real não apareceu.
- Em aparelho sem Vulkan (GL Compatibility) o jogo roda sem resolução dinâmica, com contraste mais duro e sombra serrilhada nos martelos.
- Multidão, pilhas grandes e 8 ragdolls juntos passam da meta de 250 desenhos.

## Falta (na ordem sugerida)
1. **Base personalizável** (áreas, construções, elevador, bancada, pisos). Não há botão no menu até existir.
2. **Editor de mapas** (terreno, estrada, clima, horário). Hoje o Sandbox salva objetos sobre os 5 mapas prontos.
3. **Mais mapas** dos 10 pedidos: cidade grande, zona industrial, montanha sem neve, parque de obstáculos e
   pista experimental. Já há pista (Campo Aberto), rodovia e deserto (Sertão), neve (Serra) e estádio (Arena).
4. **Mais veículos**: moto, bicicleta, sedã, SUV, van, ônibus, especiais.
5. Personalização visual do carro: adesivos, modelos de roda, acessórios.
6. Trânsito e pedestres com vontade própria.
7. Clima e hora do dia nos mapas prontos.
8. Assinatura de loja (hoje o APK usa chave de teste), ficha e política da Google Play.
