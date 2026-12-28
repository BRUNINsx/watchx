# Autoescola 3D

Simulador brasileiro de formação de condutores para Android, em primeira pessoa. O aluno começa sem habilitação:
matrícula, curso teórico, prova, aulas práticas, simulado e exame de direção na rua, para ACC, A, B, C, D e E.

- **Motor:** Godot 4.8, GDScript, física Jolt.
- **Regras:** Resolução CONTRAN 1.020/2025, MBEDV e CTB, guardadas como dado em `data/lei/`. Veja `docs/LEGISLACAO.md`.
- **Situação:** `docs/STATUS.md` diz o que está pronto, o que falta e o que não foi testado.

## Rodar

```
godot --path .                 # jogo
tests/run.sh                   # testes (tests/run.sh cabine roda só os da cabine)
tools/aulas.sh                 # um robô faz as 50 aulas pelos pedais
tools/exame.sh --cat=B         # um robô faz o exame e mostra o relatório
tools/apk.sh                   # gera o APK assinado em build/
```

A chave de assinatura fica em `keystore/`, fora do Git.

## Pastas

`src/cabin` cabine que se usa com o dedo · `src/vehicles` física · `src/law` fiscalização · `src/exam` exame ·
`src/school` aulas · `src/traffic` e `src/people` trânsito e pedestres · `src/world` cenário · `src/ui` telas e HUD ·
`src/env` clima · `src/audio` som · `art` geradores de malhas, texturas e sons · `docs/ARQUITETURA.md` contratos entre sistemas
