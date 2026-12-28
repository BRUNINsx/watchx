# Legislação usada e como atualizar

Conferida em 27/12/2026. Tudo o que é regra legal está em `data/lei/`; o código só lê.

## Fontes

| Fonte | Uso no jogo |
|---|---|
| [Resolução CONTRAN 1.020, de 1º/12/2025](https://www.in.gov.br/web/dou/-/resolucao-contran-n-1.020-de-1-de-dezembro-de-2025-674131330) | Etapas do processo, exame teórico, carga mínima, pontuação e limite do exame, requisitos de C, D e E |
| Manual Brasileiro de Exames de Direção Veicular (MBEDV) v1.0, Senatran, jan/2026 (gov.br/transportes) | Conduta do examinador, percurso, estacionamento final e as 82 fichas de infração |
| [Código de Trânsito Brasileiro compilado](http://www.planalto.gov.br/ccivil_03/leis/l9503compilado.htm) | Gravidade, multa (art. 258), pontos na CNH (art. 259), regras de circulação |
| [Resolução CONTRAN 798/2020](https://www.normasbrasil.com.br/norma/resolucao-798-2020_401145.html) | Radares: distância da R-19 (anexo IV), placa junto do medidor e dos dois lados (arts. 10 e 11) |
| [Resolução CONTRAN 913/2022](https://www.normasbrasil.com.br/norma/resolucao-913-2022_429689.html), art. 4º | Sulco mínimo do pneu, 1,6 mm |
| Resolução CONTRAN 36/1998 | Triângulo a 30 m da traseira. O texto foi visto em busca, e a vigência não foi conferida na fonte oficial |
| Lei 15.153/2025 | Exame toxicológico também na primeira habilitação A e B (CTB, art. 148-A, § 10) |

## O que a regra atual diz e o que mudou

- Exame de direção: começa em **zero** e soma leve 1, média 2, grave 4, gravíssima 6. Passa quem termina com **até 10** (arts. 45 e 47).
- **Não existe mais falta eliminatória.** A Resolução 789/2020, que tinha faltas eliminatórias, foi revogada. O campo
  `eliminatory` existe no perfil caso a regra mude.
- Passar de 10 pontos **não encerra** a prova: o candidato segue até o fim. A comissão só interrompe por imperícia
  reiterada ou instabilidade (art. 46), e aí o resultado é "não concluído", sem nota.
- **Baliza com estacas e pista fechada de moto saíram do exame.** O exame é em via pública para todas as categorias e termina
  com um estacionamento comum. No jogo, baliza, slalom, prancha e rampa são exercícios de **aula**.
- Processos (`process` em `perfis.json`; a matrícula guarda qual vale para o aluno):
  - `first`, primeira habilitação A ou B, com toxicológico. A e B feitas juntas aproveitam os exames uma da outra.
  - `acc`, ciclomotor: sem toxicológico, porque o art. 148-A, § 10, do CTB só cita A e B. A ACC sozinha não é CNH.
  - `add`, quem já tem A ou B e quer a outra: aptidão física, prática e exame (arts. 62 a 65), sem curso nem prova teórica.
  - `change`, para C, D e E: toxicológico, aptidão física, prática e exame (arts. 52 a 61). Já sai como CNH.
- O exame médico válido é aproveitado. A validade é a do CTB, art. 147, § 2º: 10, 5 ou 3 anos, conforme a idade (`medical_years`).
- A categoria somada durante a Permissão herda a validade dela (art. 65, § 3º).
- Tentativas ilimitadas; a segunda é gratuita e pode ser no mesmo dia.
- Mínimo de 2 h de aula prática para A e B, dispensada para ACC, e curso especializado de 10 h para C, D e E.
- Teórico: 30 questões de 4 alternativas, 20 acertos, no mínimo 1 hora.

## Diferenças entre estados

`data/lei/perfis.json` tem os 27 perfis. São Paulo foi conferido; AM, ES e MS em parte; os outros seguem o padrão nacional e o
jogo avisa que o procedimento local não foi conferido. Para mudar um estado, acrescente `"overrides": {"practical": {...}}`.

## Simplificações do jogo

- O tempo de aula é simulado: cada aula vale um número de minutos do curso (campo `minutes` em `data/lessons.json`).
- Biometria, avaliação psicológica, exame médico e toxicológico são etapas de balcão, sem conteúdo clínico.
- As taxas são valores do jogo, não a tabela de um DETRAN.
- Infração grave, gravíssima ou média repetida durante a Permissão custa a CNH (arts. 49 e 51). O jogo só avisa, em Documentos.
- Se o aparelho fechar o jogo no meio do exame, quem já passou do limite reprova; os outros remarcam sem contar tentativa.
- Quem reprova precisa treinar antes de remarcar. É uma regra do jogo, não da lei, que permite tentar de novo no mesmo dia.
- As questões teóricas são próprias, com o artigo citado. O Banco Nacional de Questões não foi importado: o arquivo oficial não
  estava disponível em canal acessível.

## Critérios que são do jogo

A regra oficial usa termos abertos ("imperícia reiterada", "instabilidade"). O jogo precisou de números, que não são da lei:

- O motor morrer 8 vezes conta como imperícia reiterada e interrompe a prova.
- Colisão acima de 4 km/h e qualquer contato com pedestre interrompem a prova: resultado "não concluído", sem nota.
- Desistir no meio com mais de 10 pontos já anotados conta como reprovação.
- Desobedecer ao agente (art. 195) só conta 3 s depois de ele mandar parar, para quem já não conseguia frear.
- Moto estaciona perpendicular à guia (CTB, art. 48, § 2º). A lei não dá tolerância de ângulo; o jogo aceita 30°.
- Vaga torta: mais de 12° para carro e pesados.
- Espelho e banco: o jogo confere pela geometria (pé no fundo do pedal com o joelho dobrado; lateral do carro ocupando uma
  faixa fina do espelho). O MBEDV pede o ajuste, sem medida.

## Atualizar sem mexer em código

Edite `data/lei/infracoes.json` e `perfis.json`. O jogo também lê uma cópia em `user://lei/`, que substitui a de dentro do APK.
Depois rode `tests/run.sh lei`.
