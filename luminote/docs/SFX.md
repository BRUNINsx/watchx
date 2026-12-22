# Sons do NoteX (SFX) — Onda 3

Pedido: os sons de toque e do menu soavam "feitos por IA" (bipes de onda pura). O conjunto novo
foi desenhado como um pequeno conjunto acústico: kalimba, marimba, piano de feltro, vidro/sino,
batidas de madeira e sopros de ar. Tudo curto, baixo, com passa-baixa e uma salinha discreta.

## Como é feito

- **Síntese no próprio jogo** (`game/src/audio/sfx.ts`), sem arquivos de áudio: nada para baixar
  nem decodificar, e o APK não cresce.
- **Síntese modal**: cada instrumento é uma soma de modos (senoides que decaem) com as razões
  de frequência reais do objeto (barra presa-livre da kalimba 1 : 6,27; marimba afinada
  1 : 4 : 10; vidro 1 : 2,32 : 4,25 : 6,63; piano com harmônicos levemente esticados e duas
  cordas desafinadas ±0,8 cent). Um modelo de baqueta (subida suave + filtro de dureza) decide o
  quão "macio" é o golpe. Ruído filtrado faz o contato (dedo, feltro, madeira) e o ar.
- **Sala**: rede de atrasos com realimentação (4 linhas, mistura Householder, amortecimento) com
  3 all-pass de difusão na entrada. Só o sinal molhado passa pela sala; o ataque seco fica intacto.
- **Acabamento**: passa-altas de 20 Hz (sem degrau), passa-baixa (≈ 4,2 kHz no menu), fade de
  entrada/saída (nenhum clique), normalização no pico de cada som (`SFX_PEAK`).
- **Carregamento**: o motor sintetiza os sons de toque e o metrônomo na hora (poucos ms) e os sons
  de menu, mais longos, um por tarefa logo em seguida (`setTimeout`), sem travar a abertura.
  Se um som for pedido antes, ele é sintetizado na hora.
- **Variação por toque** (`sfxVariation`): cada execução muda um pouco a afinação e o volume
  (toques ±3 cents e ±0,4 dB; menu ±7 cents e ±0,8 dB; metrônomo e contagem exatos).
  `ui-tap` e `ui-hover` andam pela escala pentatônica (passo para a nota vizinha), então tocar
  ou passar o dedo várias vezes vira uma pequena melodia em vez de "metralhadora".

## Tonalidade

A música do menu (`public/songs/menu/theme.ogg`, 90 BPM) está em **Ré maior** (análise de
croma: Ré maior / Si menor relativo; confirmado em `tools/musicgen/songs/menu_theme.py`, acordes
Dmaj9 – Bm11 – Gmaj9 – A6). Todos os sons do menu usam **Ré maior pentatônica: Ré Mi Fá# Lá Si**
(mais Dó# só no acorde Dmaj9 do rank), então combinam com a música em qualquer compasso.

## Níveis

| grupo | pico no buffer | com o volume SFX padrão (0,7 → −6 dB) |
|---|---|---|
| toques (`hit-*`) | −5,5 a −8 dBFS | ≈ −12 a −14 dBFS |
| menu (`ui-*`) | −11 a −20 dBFS | ≈ −17 a −26 dBFS |
| resultados | −8 / −14 dBFS | ≈ −14 / −20 dBFS |

As músicas ficam em −14 LUFS (menu −16 LUFS) com picos de −1 dBFS: os sons do menu ficam bem
abaixo da música; os toques ficam audíveis por cima dela sem estourar. O volume "Efeitos" das
configurações continua valendo para todos (barramento `sfxBus`).

## Lista de sons

### Jogo (toques) — ataque no sample 0, sem pré-atraso, < 1,5 ms até o pico útil

| nome | som | onde |
|---|---|---|
| `hit-soft` | baqueta de feltro numa caixinha de madeira: "toc" redondo com clique leve | toque padrão ("Suave") |
| `hit-clap` | palma/estalo macio: 3 rajadas de ruído quente + corpo curto | toque "Palma" |
| `hit-crystal` | "tim" de vidro pequeno em Lá6, claro mas arredondado | toque "Cristal" |
| `hit-big` | taiko de feltro (150 → 62 Hz) + sininho Ré6/Lá6 + sopro de sala | nota grande (qualquer conjunto) |
| `hit-release` | toquinho de kalimba Lá6 | **novo**: fim limpo de nota longa (ainda não ligado no controlador) |
| `click-hi` / `click-lo` | bloco de madeira seco, 1600 / 1180 Hz | metrônomo da calibração |

### Menu

| nome | som | onde (hoje) / sugestão |
|---|---|---|
| `ui-tap` | uma nota de kalimba (Lá5, anda entre Fá#5, Lá5, Si5) | botões em geral (`feedback("tap")`), +/− com repetição |
| `ui-hover` | sussurro de vidro (Ré6, anda entre Lá5 e Fá#6) | **novo**: foco/hover, mover seleção na lista |
| `ui-select` | quarta subindo Lá5 → Ré6, kalimba + marimba | escolher opção, aba, música, dificuldade, chips, sliders (`change`) |
| `ui-confirm` | piano de feltro em Ré maior dedilhado + vidro Ré6 | "Jogar" na home, toque na tela de título |
| `ui-back` | quarta descendo Ré6 → Lá5, mais escuro | voltar, pausa |
| `ui-swipe` | ar subindo, bem baixo | troca de página/carrossel (`feedback("swipe")`) |
| `ui-toggle-on` / `ui-toggle-off` | marimba Fá#5 → Lá5 / Lá5 → Fá#5 | **novo**: interruptores liga/desliga |
| `ui-tick` | tique de madeira minúsculo | **novo**: passo de slider, detentes de rolagem |
| `ui-open` / `ui-close` | ar subindo até vidro Lá5 / ar descendo + kalimba Mi5 | **novo**: abrir/fechar painel, folha, modal |
| `ui-error` | duas notas abafadas de marimba Lá4 → Fá#4 ("uh-uh" gentil) | **novo**: ação não permitida, falha ao importar |
| `ui-start` | escala pentatônica de kalimba sobre acorde de piano + ar + vidro | **novo**: começar a música (seleção → jogo) |
| `count` | marimba Lá5 + bloco de madeira | contagem 3-2-1 |
| `result-reveal` | arpejo de vidro subindo (Lá5 Si5 Ré6 Mi6 Fá#6) com ar | **novo**: revelação da pontuação nos resultados |
| `result-rank` | tambor de feltro + acorde Dmaj9 (piano + vidro) com cauda | carimbo do rank, faixa "Full Combo/All Perfect" |

Nomes **novos** foram só acrescentados a `SfxName` em `contracts.ts`; os antigos continuam
iguais. A interface usa `sfx("ui-open")` etc. de `ui/components/feedback.ts`.

## Ouvir e medir

```sh
cd luminote/game
npx vite-node ../tools/sfx/render.ts          # WAV de cada som em tools/sfx/.out + design/sfx-preview.wav
python3 ../tools/sfx/analyze.py ../tools/sfx/.out   # pico, RMS, centróide, energia > 4 kHz, ataque, cliques
ffmpeg -i ../design/sfx-preview.wav -c:a libvorbis -q:a 5 ../design/sfx-preview.ogg
```

`design/sfx-preview.ogg` toca tudo em sequência: hover ×6 e toque ×6 (mostrando a caminhada
pentatônica), select, back, swipe, toggles, ticks, open/close, erro, confirm, start, contagem,
os quatro toques de jogo em colcheias a 180 BPM, release, metrônomo, revelação e rank.

Medições (48 kHz): toques com ataque < 1,5 ms até −6 dB do pico; sons de menu com centróide
entre 0,35 e 1,8 kHz e ≈ 0 % de energia acima de 4 kHz; primeiro e último sample = 0 em todos.
Testes: `tests/sfx.test.ts` (ataque dos toques, níveis do menu, brilho, variação e escala) e
`tests/audio-clock.test.ts` (picos, bordas, determinismo).
