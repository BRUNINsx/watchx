# Equipe de agentes

| Papel do pedido | Agente | Pastas |
|---|---|---|
| 1 Game Director, 2 Physics (ragdoll), 4 Character | diretor (sessão principal) | `src/core`, `src/character` (menos `model/`) |
| 3 Vehicle Engineer + 9 arte de veículos | `veiculos` | `src/vehicles`, `assets/vehicles`, `art_src/vehicles`, `data/vehicles.json` |
| 9 3D Artist (personagem) | `arte-personagem` | `src/character/model`, `assets/characters`, `art_src/character`, `data/cosmetics.json`, `data/emotes.json` |
| 7 World Designer + 9 cenário | `mundo` | `src/world`, `assets/props`, `assets/textures`, `art_src/world`, `data/props.json`, `data/maps.json` |
| 8 UI/UX | `interface` | `src/ui`, `assets/ui` |
| 6 Sandbox Engineer | `sandbox` | `src/sandbox` |
| 5 Gameplay Designer + áudio e efeitos | `carreira-audio` | `src/career`, `src/audio`, `src/fx`, `assets/audio`, `art_src/audio`, `data/levels.json`, `data/upgrades.json`, `data/sounds.json` |
| 10 Mobile Optimization, 11 QA | `otimizacao`, `qa` | revisão do conjunto, depois da integração |

## Regras de trabalho

1. Leia `docs/ARQUITETURA.md` e os autoloads em `src/core/` antes de escrever. A API ali é o contrato.
2. Escreva só nas suas pastas (e em `tests/test_<área>*.gd`). Precisa mudar algo de outro dono? Não
   mude: descreva no relatório final o que falta e por quê. Fontes, `docs/CREDITOS.md`: só acrescente linhas.
3. Nada de botão falso, conteúdo provisório passando por pronto ou recurso "implementado" sem teste.
   O que não der para fazer bem fica de fora e entra no relatório como pendente.
4. Scripts pequenos (até ~300 linhas), GDScript tipado, comentários curtos em português explicando o porquê.
5. Teste: crie `tests/test_<área>.gd` estendendo `TestBase` e rode `tests/run.sh <filtro>`. Olhe o que
   desenha: `tools/shot.sh` e abra o PNG. `RENDER=gl_compatibility` é bem mais rápido; confira o final no
   padrão (`mobile`). Criou `class_name` ou asset novo? Rode `godot --headless --path . --import`.
6. A máquina tem 4 núcleos divididos por todos: uma captura por vez, sem laços longos, sem processo esquecido.
7. É celular: poucos draw calls, poucos materiais, pooling, sem alocar por quadro, sem `get_node` por quadro.
8. Faça commits pequenos no seu próprio branch. Não dê push, não crie PR, não mexa em outro branch.
9. Skills de referência (verificadas no Godot 4.8) em
   `/home/user/gamedev-skills/awesome-gamedev-agent-skills/skills/{godot,disciplines}/<nome>/SKILL.md`.
10. Relatório final curto: o que funciona (e qual teste prova), o que ficou pendente, o que os outros
    precisam saber para integrar.
