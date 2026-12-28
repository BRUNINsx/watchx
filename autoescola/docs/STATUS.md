# Situação do projeto

"Provado" quer dizer que um teste automático ou o robô ao volante passou. Em celular de verdade só houve o uso relatado na 0.1.0.

## 0.1.1: defeitos relatados no celular

| Defeito | Causa | Prova da correção |
|---|---|---|
| Pedal continuava pisado sem o dedo | Ao segurar, o Android repete o "encostou" do mesmo dedo; o jogo tratava como dedo novo e perdia o dono do pedal | `tests/run.sh dedos` (8 veículos, vários dedos) e toque real no Android 11 emulado |
| "Olhe para os lados" sem retorno | Só existia arrastar o cenário, e a aula não dizia o que faltava | Botões de olhar; a placa mostra "Falta: ..."; primeira aula feita só pelo toque, em carro manual, automático e moto |
| Automático disparava ao engatar D | Acelerador preso, e nada impedia engatar com ele pisado | D e R não entram com o acelerador pisado; o freio vence o acelerador |
| Prova anotada antes de começar | O diário abria enquanto a tela clareava | `tests/run.sh core_processo` |

Na 0.1.1 o robô refez as 50 aulas (todas concluídas; `c_completo` e `e_estreita` só com prazo maior) e 7 exames com trânsito, um ou mais por categoria, todos aprovados.

Última rodada completa: testes automáticos sem falha, 16 exames com trânsito aprovados (ACC, A, B, C, D e E) e as 50 aulas concluídas.
No Android 11 emulado, uma cópia em OpenGL instalou, criou a ficha pelo toque, matriculou, abriu a cidade e ajustou o retrovisor.
A versão em Vulkan, que é a enviada, não abre nesse emulador: ele não mapeia a memória da placa sem aceleração de hardware.

## Pronto e provado

| Área | O que existe | Prova |
|---|---|---|
| Cabine em 1ª pessoa | Banco, espelhos com reflexo, cinto até o clique, chave, câmbio em H, P-R-N-D, freio de mão, setas, faróis, limpador, portas; na moto, capacete, viseira e cavalete. Por dedo, teclado e controle | `tests/run.sh cabine` |
| Física | 27 veículos: embreagem que morre, ladeira, câmbio automático, elétrico com regeneração, moto que inclina e cai, carreta articulada | `tests/run.sh fisica` |
| Aulas | 50 aulas: ACC, A, B, C, D e E, do ajuste da cabine ao percurso completo | `tools/aulas.sh` |
| Exame | Percurso na rua, estacionamento final, pontuação da Res. 1.020/2025, relatório, reteste | `tools/exame.sh` |
| Teoria | Conteúdo, 114 questões com artigo e explicação, prova de 30 com 20 acertos | `tests/run.sh ui` |
| Fiscalização | 110 infrações catalogadas; 75 detectadas ao volante; as outras aparecem na biblioteca e na teoria | `tests/run.sh core` |
| Trânsito | Motoristas com perfis, preferência, troca de faixa, vaga, ré, ambulância, viatura, agente, radares, bicicletas | `tests/run.sh transito` |
| Pedestres | Calçada, faixa, semáforo, grupos, reação e queda por física, sem sangue | `tests/run.sh pessoas` |
| Mapas | Pista de treino, cidade e serra com rodovia, vale e estrada de terra, carregados por região | `tests/run.sh mundo` |
| Clima, hora e som | Dia, noite, amanhecer, entardecer, chuva, neblina, pista molhada; 88 sons próprios; voz do aparelho | `tests/run.sh clima` |
| Desempenho | Regiões, três níveis de detalhe, espelhos leves, resolução dinâmica, controle de calor | `tests/run.sh perf` |
| Telas | Cadastro, matrícula, painel, aulas, prova, simulado, exame, modo livre, sandbox, garagem 3D, histórico, ajustes, botões móveis | `tests/run.sh ui` |

## Diferente do pedido, e por quê

- **Godot no lugar de Unity.** O pedido deixava avaliar a engine. O Godot gera o APK aqui, sem licença nem computador do usuário.
- **Sem falta eliminatória, sem baliza e sem slalom no exame.** A regra nacional mudou em dezembro de 2025 (`LEGISLACAO.md`).
  Esses exercícios continuam nas aulas.
- **Os 12 ambientes pedidos estão em 3 mapas**, não em 12: centro, bairro, avenida, comércio, indústria e zona escolar ficam na
  cidade; rodovia, estrada rural, montanha e cidade pequena, na serra; o circuito de treino, na pista.
- **Infração grave na Permissão só gera aviso** em Documentos: o jogo não cancela a CNH do aluno.
- **O agente de trânsito só aparece no modo livre.** Nas aulas e no exame quem manda são o semáforo e as placas.

## Falta ou não está garantido

- Celular de verdade: quadros por segundo, aquecimento, memória e toque. As metas de 60, 90 e 120 FPS não foram medidas.
  O que se mede aqui (`tools/perf.sh`): 167 a 262 desenhos por quadro no preset médio, em 1ª pessoa com espelhos e trânsito.
- Carro do jogador com 63 a 88 mil triângulos no nível mais detalhado, acima do alvo de 60 mil.
- O APK leva o motor para 32 e 64 bits (25 MB cada). Tirar o de 32 deixa o arquivo menor, mas exclui celulares antigos.
- Volante por inclinação: sentido e sensibilidade só se conferem no aparelho.
- Não confirmado na fonte: se a Res. CONTRAN 36/1998 (triângulo a 30 m) ainda está em vigor.
- Ninguém ouviu os sons; só foram medidos. A voz depende do pacote de português do aparelho.
- Procedimento local: São Paulo conferido; AM, ES e MS em parte; os outros 23 usam a regra nacional, e o jogo avisa.
- Questões teóricas próprias: o Banco Nacional de Questões não estava disponível.
- O motorista-robô às vezes perde 2 pontos com ciclista ou faixa da direita. Isso afeta só os testes.
- PC e controle Bluetooth: os comandos existem e têm teste, mas não houve teste com controle físico.
