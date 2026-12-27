# Equipe de agentes

Os 12 papéis do pedido, agrupados em agentes que são donos de pastas (tabela em `ARQUITETURA.md`).

| Papel do pedido | Agente |
|---|---|
| 1 Game Director, 6 Lei de trânsito, 7 Exames | direção (sessão principal) |
| 2 Carros, 3 Motos, 4 Pesados | `fisica` |
| 4 e 9, arte dos veículos | `arte-veiculos` |
| 9 Mundo | `mundo` |
| 5 Trânsito, 8 Pedestres e ragdoll | `transito` |
| 10 UI/UX | `interface` |
| Clima, iluminação e som | `clima-som` |
| 11 Otimização, 12 QA, revisão da lei | revisão cruzada depois da integração |

## Regras de trabalho

1. Leia `docs/ARQUITETURA.md` e o código em `src/core`, `src/school`, `src/world/road_*.gd` e
   `src/vehicles/sim_vehicle.gd`. Ali estão os contratos.
2. Todos trabalham na MESMA pasta ao mesmo tempo. Escreva só nas suas pastas e em
   `tests/test_<área>_*.gd`. Precisa mudar algo de outro dono? Não mude: diga no relatório.
   Em `docs/CREDITOS.md` só acrescente linhas suas.
3. Nada de botão falso, peça provisória passando por pronta ou recurso dito feito sem teste. O que não
   der para fazer bem fica de fora e entra no relatório como pendente.
4. Scripts de até ~300 linhas, GDScript tipado, comentários curtos em português com o porquê.
   Texto na tela em português do Brasil, com acentos.
5. Nunca invente regra de trânsito: gravidade, pontos e limites vêm de `Law`; dúvida legal vai no relatório.
6. Teste com `tests/run.sh <filtro>` (arquivo `tests/test_<área>_x.gd` estendendo `TestBase`). Veja o que
   desenha com `tools/shot.sh` e abra o PNG; `RENDER=gl_compatibility` é mais rápido, confira o final em `mobile`.
   Classe ou asset novo: `godot --headless --path . --import`. Se a importação falhar por arquivo de outro
   agente em andamento, espere um pouco e repita.
7. São 4 núcleos para todos: uma captura por vez, sem laços longos, comandos de no máximo ~2 minutos,
   sem processo esquecido. Não mate processo que não é seu.
8. É celular: poucos draw calls e materiais, pooling, nada de alocar ou procurar nó por quadro.
9. Commits pequenos, só dos seus caminhos (`git add <suas pastas>`; se o índice estiver travado, tente de novo),
   sem push, sem PR, sem trocar de branch, sem stash. Mensagem termina com as duas linhas de atribuição
   passadas na sua tarefa.
10. Relatório final curto: o que funciona e qual teste prova, o que ficou pendente, o que os outros precisam
    saber para integrar.
