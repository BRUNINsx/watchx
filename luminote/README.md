# NoteX

**NoteX** é um jogo de ritmo para celular, em modo horizontal: as notas descem pelas faixas até a linha de acerto e você toca a faixa certa no tempo da música. Android primeiro, com a arquitetura pronta para uma versão de PC.

> Estado: **protótipo jogável (v0.1.0)**. Ainda não é o produto final. Veja os problemas conhecidos nos relatórios de teste em `docs/`.

## Destaques

- 4 ou 6 faixas, definidas por chart, e 5 dificuldades: Fácil, Normal, Difícil, Expert e Master.
- Tipos de nota: círculo (tap), quadrado (alt), pequena (sequências rápidas), grande (vale o dobro) e barra luminosa (hold). Os formatos podem ser personalizados.
- Julgamentos Perfect, Great, Good, Bad e Miss, com efeitos, partículas e vibração opcional.
- Pontuação até 1 000 000, precisão, combo, ranks de D a SSS, estrelas e recordes salvos no aparelho.
- O relógio de áudio é a fonte de verdade da sincronização. A velocidade de rolagem é do jogador e não depende do BPM. Há calibração de áudio e de vídeo.
- Cenários animados em WebGL2 (cidade japonesa à noite, grade futurista, cosmos, aurora), menus com transições e música própria.
- Desempenho: modos Bateria, Equilibrado e Máximo, alvo de FPS de até 180 Hz (o modo de tela segue o alvo), qualidade adaptativa e painel de diagnóstico.
- Todas as músicas são originais e sintetizadas por código, com licença verificada (`docs/LICENSING.md`).

## Jogar no navegador (desenvolvimento)

Requer Node 20 ou superior.

```bash
cd luminote/game
npm install
npm run dev        # http://localhost:5173 (use a janela na horizontal)
```

Outros comandos:

| Comando | O que faz |
|---|---|
| `npm run build` | Verifica os tipos e gera `game/dist/` (base relativa). |
| `npm run preview` | Serve o `dist/` em http://localhost:4173. |
| `npm test` | Testes unitários (Vitest). |
| `npm run smoke` | Build, Chromium (Playwright), navegação pelas telas e capturas em `game/e2e/out/`. |
| `npm run e2e` | Suíte de ponta a ponta (Agente 5). |

## Gerar e instalar o APK (Android)

```bash
cd luminote/android
./build-apk.sh             # release: R8 e assinatura com a chave local
./build-apk.sh debug       # debug: com.luminote.game.debug, instala lado a lado
adb install -r ../dist/NoteX-0.1.0.apk
```

O script faz o build web, copia `game/dist` para `app/src/main/assets/game/`, cria `local.properties` e a chave de release (`android/keystore/`, fora do git) e roda o Gradle. Depois copia o APK para `luminote/dist/` e mostra a verificação (`aapt2`, `apksigner`). O APK pede Android 8.0 (API 26) ou superior. Detalhes e solução de problemas estão em [`docs/BUILD.md`](docs/BUILD.md).

## Controles

| Ação | Toque | Teclado (PC/navegador) |
|---|---|---|
| Tocar nota | tocar na faixa | 4 faixas: `D` `F` `J` `K` · 6 faixas: `S` `D` `F` `J` `K` `L` |
| Segurar (hold) | manter o dedo na faixa | manter a tecla |
| Pausar / voltar | botão voltar do Android | `Esc` |

Na tela inicial, pressione voltar duas vezes para sair.

## Estrutura

```
luminote/
  game/                 jogo (Vite + TypeScript, sem dependências de runtime)
    index.html          DOM base: #stage (WebGL), #screens, #overlay, #diag
    src/contracts.ts    contratos entre módulos
    src/core/           regras: chart, tempo, julgamento, pontuação (sem DOM)
    src/audio/          motor Web Audio e relógio da música
    src/game/           PlayController (áudio + sessão + entrada)
    src/render/         WebGL2: cenários, pista, notas, partículas
    src/ui/             telas, componentes, CSS, transições, textos
    src/app/            app: roteador, loop, configurações, recordes, biblioteca, plataforma, desempenho
    public/songs/       músicas, charts e capas
    e2e/, tests/        testes
  android/              casca Android (Kotlin, WebView, Gradle próprio)
  design/               arte de marca e capas
  tools/                gerador de músicas e charts
  docs/                 arquitetura, build, pesquisa, licenças, notas entre agentes
  dist/                 APKs gerados (fora do git)
```

## Documentação

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md): tecnologia, contratos, sincronização, pontuação e desempenho.
- [`docs/BUILD.md`](docs/BUILD.md): ferramentas, build, assinatura, solução de problemas e plano para Windows.
- [`docs/RESEARCH.md`](docs/RESEARCH.md): referências e decisões de design.
- [`docs/LICENSING.md`](docs/LICENSING.md): licenças de músicas, fontes e arte.
- [`docs/NOTES.md`](docs/NOTES.md): pedidos e convenções entre módulos.
- [`docs/DELIVERY.md`](docs/DELIVERY.md): entrega 0.1.0 — instalar, funcionalidades, desempenho, problemas conhecidos.
- [`docs/TEST_REPORT.md`](docs/TEST_REPORT.md) e [`docs/REVIEW.md`](docs/REVIEW.md): testes (Agente 5) e revisão independente (Agente 6).
