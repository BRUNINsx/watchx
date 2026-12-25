# O que aprendi nos 8 vídeos

Todos são Reels/TikToks verticais (576×1024, 30 fps, 15–75 s) sobre ferramentas do Claude Code.

## Conteúdo (ferramentas citadas)

| Vídeo | Assunto | Ferramentas |
|---|---|---|
| 1 (@allysoncodes) | Top 5 skills do Claude Code | **Find Skills** (`npx skills find …` / `npx skills add …`, vercel-labs/skills), **Superpowers** (obra/superpowers: plano → worktree → teste falhando → código → revisão por subagente), **Claude-Mem** (thedotmack/claude-mem: memória entre sessões), **Impeccable** (pbakaus/impeccable: regras anti-"slop" de design), **Task Observer** (rebelytics/one-skill-to-rule-them-all: aprende com seu jeito de trabalhar) |
| 2 (@sant.wesley) | "Não é o seu plano": economizar limite/tokens | **RTK** (Rust Token Killer: filtra saída do terminal, 60–90% menos tokens), **Context Mode** (servidor MCP: só puxa trechos), **Headroom** (comprime JSON/logs, até 95%) |
| 3 (@matheusfonseca.ia) | Skills de marketing | skills como /chief-of-staff, /marketing-psychology (+50 princípios: aversão à perda, ancoragem de preço), /teach (monta aulas), /last30days (pesquisa o que estão comentando nas redes) |
| 4 (@mateus.curta.ia) | Skills de game dev | repositório **awesome-gamedev-agent-skills**: 79 skills para 12 motores (Unity, Unreal, Godot, Roblox/Luau…) |
| 5 (@visualizemy_hq) | 9 estilos de animação feitos com Claude | paper cutout, chalkboard, claymation, isometric, collage, low-poly 3D, anime, flat motion, kinetic type (cada um com o seu prompt) |
| 6 (@joaogurunas) | 5 instalações para o Claude Code | **OmniRoute** (gateway com 150+ provedores e fallback grátis), **Claude Mem**, **Headroom**, **Claude Code Setup** (plugin oficial que analisa o repositório e recomenda hooks/skills/MCP), **Task Observer** |
| 7 (@skillpedia.ai) | Fazer vídeo sem curso de edição | **hyperframes** (HeyGen): o Claude escreve HTML com `data-start`/`data-duration`, anima com GSAP e `npx hyperframes render` gera o MP4. Catálogo de skills: useskillpedia.com |
| 8 (@xzelogos) | "This took Claude just 30 minutes" | Demonstração de produto: UI animada na TV num quarto escuro |

## Padrões de edição que se repetem

- **Gancho no frame 0**: um número grande ("78.256 skills"), uma pergunta ("Seu Claude bate o limite antes do almoço?") ou o resultado já na tela.
- **Legenda palavra a palavra**, sincronizada com a fala, com 1 palavra de destaque colorida ou em itálico serifado (mesmo truque nos vídeos 1, 4 e 6).
- **Numeração de capítulos** (01–05, "1º, 2º…") e um cartão de repositório (dono/nome, ⭐ estrelas, licença), com o terminal mostrando o comando de instalação.
- **Paleta fixa por criador**: preto+laranja (2), off-white+vermelho (4), roxo neon (6). Uma única cor de destaque, que carrega significado.
- **CTA do tipo "comenta PALAVRA que eu te mando o passo a passo"** no fim (vídeos 2, 3, 4 e 6).
- Ritmo: um beat novo a cada 1–3 s; transições por desfoque/escala, nunca slide genérico.

## O estilo do vídeo 8 (o que você pediu)

1. **Mockup "filmado"**: um quarto escuro com parede ripada de madeira, a TV mostrando a interface, um notebook na mesa e um abajur-orbe brilhando na cor da marca. A luz da tela pinta a parede.
2. **Na tela, a interface "se usando"**: uma pílula de aba desliza, um cartão "amigos ao vivo" cresce, uma lista se expande com reações, alguém digita um comentário e aperta enviar. A câmera dá zoom e pan *dentro* da tela.
3. **Texto cinético** em 3 linhas curtas ("Veja o que seus [avatares] assistem." / "E reaja junto" / "Em tempo real"), palavra por palavra com desfoque → nítido, com 1 palavra na cor de destaque.
4. **Revelação do logo**: o ícone entra com mola e depois a palavra se abre por trás dele.
5. **Legenda fixa de gancho** no meio da tela ("Isso levou só 30 minutos com o Claude 😳").
6. A música entra no próprio TikTok (som em alta). O vídeo sai mudo de propósito.

## Como refazer

```bash
cd videos/watchx-promo
npx hyperframes preview      # abre o editor no navegador
npx hyperframes check        # valida
npx hyperframes render -o watchx-promo.mp4
```

Para trocar a legenda de gancho, edite a variável `hook` no `index.html`. Os tempos de cada cena estão comentados no `<script>`.

## Ferramentas instaladas e como usar em outros chats

- **HyperFrames** (vídeo com código) e **RTK** (corta 60–90% da saída de comandos, `rtk gain` mostra a economia): são reinstalados em toda sessão nova pelo setup script do ambiente "watchx".
- As skills do HyperFrames e a skill `reels-estilo-tv` (a receita do estilo "app na TV") ficam em `.claude/skills/`, no repositório. Qualquer sessão do Claude Code neste repositório já as carrega.
- **Claude-Mem** e **Headroom** são para rodar no seu computador, não na nuvem: a memória do Claude-Mem fica em `~/.claude-mem`, que se perde quando a sessão na nuvem acaba, e o Headroom precisa abrir o `claude` através do proxy dele. No seu PC:
  ```bash
  npx claude-mem install                        # abre o navegador para você escolher as opções
  npx claude-mem telemetry disable              # opcional: desliga a coleta anônima
  uv tool install --python 3.13 "headroom-ai[all]"
  headroom wrap claude                          # desfazer: headroom unwrap claude
  ```
  Nas sessões na nuvem, o papel do Claude-Mem já é feito pela memória do próprio Claude Code.
