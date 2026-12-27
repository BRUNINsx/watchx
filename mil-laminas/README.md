# Mil Lâminas

Jogo de luta 3D para Android, feito em Godot 4.8. Gire, ganhe uma arma e lute: 75 armas mais o Punho, 152 habilidades, 152 finalizações, 4 modos.

- `src/luta/cena.gd` e `atos.gd` cenas de finalização: o diretor (câmera, palco, tempo) e o roteiro de cada uma das 152
- `src/arte/ragdoll.gd` corpo mole de quem foi derrotado; `src/arte/pecas.gd` dragões, ondas, raposas e outras peças das cenas
- `src/arte/corpo.gd` animação do corpo: clipes, pés plantados, molas de impacto, olhar e rosto; `poses.gd` golpes, floreios e saque
- `src/arte/marcas.gd`, `rastro.gd` e `efeitos.gd` marcas no chão, rastro da lâmina, poeira e faíscas
- `src/luta` regras do combate, habilidades, finalizações, adversários, modos e câmera
- `src/arte` corpo, armas, cenário e efeitos, todos construídos por código
- `src/ui` botões de toque e menus
- `data/armas.json` as armas, habilidades e chances
- `tools/` gera as malhas do cenário, os ícones das armas e as fotos; `arte/` gera sons, texturas e a marca
- `tests/rodar.sh` roda os testes; `exportar.sh` gera o APK assinado

Créditos em [CREDITOS.md](CREDITOS.md).
