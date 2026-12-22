# Onda 3 — pedidos do usuário e divisão do trabalho

Pedidos (feedback após jogar a 0.1.0):

1. Sons de toque e do sistema soam "feitos por IA". Quer SFX **bonitos e suaves** para todo o menu (e toques no jogo).
2. Mais músicas, nos gêneros do pedido original (anime OP/ED, J-pop, Vocaloid, pop internacional, pop brasileiro, rock, eletrônica, EDM, instrumental, orquestral). Pediu coisas como Megalovania e aberturas de anime.
   - Jogo é só para uso pessoal dele. Mesmo assim **não baixamos nem embutimos áudio protegido**. Solução: (a) músicas **originais** novas nesses estilos; (b) **Importar minha música**: ele coloca no celular os arquivos que já tem e o jogo gera os charts automaticamente.
3. Menus mais bonitos.
4. Menu com **tema fixo**: em Personalização ele muda **só a cor** (destaque); o menu continua o mesmo, recolorido ao vivo.
5. Cenário do menu: **paisagens do mundo inteiro** (o menu viaja entre paisagens).
6. Uma **personagem de anime original**: garota idol/DJ, no menu ao lado dos botões, viva (pisca, respira, cabelo, reage à batida). Não pode parecer com o usuário nem com personagens existentes.

## Donos de arquivos (não edite o que não é seu; contracts.ts só por acréscimo)

| Agente | Área | Arquivos |
|---|---|---|
| SFX | sons de menu e de toque | `src/audio/sfx.ts`, `public/sfx/**`, `tools/sfx/**` |
| Música | 6 músicas originais + charts + capas | `tools/musicgen/**`, `tools/charts/**`, `tools/covers/**`, `dev/render/cover.*`, `public/songs/<novas>/`, `public/songs/index.json` |
| Cenários | paisagens do mundo + recolor | `src/render/**` |
| Interface | menus, tema fixo, cor | `src/ui/**` exceto `src/ui/character/**` e `src/ui/views/import.ts`; `src/app/settings.ts` |
| Personagem | idol/DJ animada | `src/ui/character/**`, `design/character/**` |
| Importar | músicas do usuário + chart automático | `src/app/user-songs.ts`, `src/app/autochart.ts`, `src/app/library.ts`, `src/ui/views/import.ts`, registro de rota, `android/**/MainActivity.kt` (seletor de arquivo) |

## Contratos combinados

- **Cor de destaque**: configuração `accentColor` (hex `#rrggbb`) em `app/settings.ts`. A UI aplica em CSS (`--lm-accent` e derivadas) e chama `renderer.setAccent([r,g,b])` (0..1). O renderer passa `uAccent` (vec3) a todas as cenas; cada cena usa `uAccent` para tingir luzes/neon/céu de forma bonita.
- **Cenas novas** (ids): `fuji-dawn` (Japão, montanha nevada e lago ao amanhecer), `sahara-dusk` (dunas ao pôr do sol), `aurora-fjord` (Islândia, aurora), `rio-bay` (baía tropical à noite, morros), `alpine-lake` (Alpes, lago espelhado), `aegean-coast` (casas brancas, mar azul, entardecer), `savanna-sunset` (acácias, sol enorme), `amazon-mist` (floresta tropical com névoa). Mais a cena `world-tour`: viaja entre elas (≈20–30 s cada, transição suave). O menu usa `world-tour`.
- **Personagem**: `src/ui/character/index.ts` exporta `createIdol(opts?: { size?: "home" | "title" }): IdolHandle` com `{ el: HTMLElement; setBeat(beatPhase01: number, bpm: number): void; react(kind: "hover" | "select" | "back" | "celebrate"): void; setAccent(hex: string): void; destroy(): void }`. A UI posiciona e chama.
- **SFX**: nomes existentes em `SfxName` continuam funcionando; nomes novos só por acréscimo.
- **Importar**: rota `"import"`. `app/library.ts` junta as músicas do usuário ao catálogo com `category: "personal"` ("Minhas músicas"). A UI só precisa de um botão que navega para `"import"`.
- **Músicas novas**: `song.json` usa um id de cena da lista acima.
