# roblox-teste

Jogo teste para Roblox, feito com [Rojo](https://rojo.space) 7.7.1: o código fica em
arquivos `.luau` e o Rojo gera o arquivo do jogo que o Roblox Studio abre.

O que tem: um chão, um ponto de nascimento e 15 moedas amarelas. Encostar numa moeda
soma 1 no placar "Moedas" (canto superior direito) e ela reaparece em outro lugar.

## Abrir no Roblox Studio

1. Instale o Roblox Studio (Windows ou Mac): https://create.roblox.com
2. Gere o arquivo do jogo (ou use o `roblox-teste.rbxlx` que o Claude enviou):

   ```bash
   rojo build -o roblox-teste.rbxlx
   ```

3. Abra o `roblox-teste.rbxlx` no Studio e clique em **Play**.

## Editar com sincronização ao vivo (opcional)

Com o Rojo e o plugin do Rojo instalados no seu computador, rode `rojo serve` nesta
pasta e clique em **Connect** no plugin dentro do Studio: cada arquivo salvo em `src/`
aparece no Studio na hora.

## Onde fica cada coisa

- `src/server/` roda no servidor (as moedas e o placar)
- `src/client/` roda no jogador
- `src/shared/` é visto pelos dois
- `default.project.json` diz onde cada pasta entra no jogo
