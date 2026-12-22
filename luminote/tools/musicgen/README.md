# Luminote Sound Lab — músicas e charts gerados por código

Todas as faixas do catálogo inicial são **composições originais** escritas em Python (notas, acordes,
baterias) e sintetizadas do zero pelo `lumisynth` (numpy/scipy/numba). Nada de samples, loops ou
trechos de terceiros. Tudo é determinístico: a mesma versão do código gera o mesmo áudio.

## Regenerar tudo (um comando)

```bash
bash luminote/tools/musicgen/regen.sh          # ~12 min: 9 músicas + tema do menu, charts, song.json, index.json, validação
bash luminote/tools/musicgen/regen.sh menu     # só alguns ids de áudio (charts e metadados são sempre refeitos)
```

Etapas (podem ser rodadas sozinhas):

| Comando | Faz |
|---|---|
| `python3 tools/musicgen/build.py [ids…]` | compõe → renderiza → masteriza → `public/songs/<id>/audio.ogg` (Vorbis q5, 44,1 kHz, estéreo) e `public/songs/menu/theme.ogg`; decodifica de volta e mede LUFS, true peak, DC, cliques e alinhamento; grava `.build/<id>/events.json` e `report.json` |
| `python3 tools/charts/generate.py [ids…]` | gera `public/songs/<id>/<dificuldade>.lnchart`, `song.json` e `public/songs/index.json` a partir dos eventos (com ids: só essas músicas; o `index.json` é sempre reescrito) |
| `node tools/charts/validate.mjs` | valida catálogo, metadados e charts; imprime a tabela de estatísticas; código ≠ 0 se houver erro |
| `python3 tools/charts/align_check.py [ids…]` | no OGG decodificado: onsets (fluxo espectral) × notas de todos os charts (média/mediana do desvio), clipping, maior silêncio, tempo até a 1ª nota |
| `NODE_PATH=/opt/node-tools/node_modules node tools/covers/make-covers.mjs [ids…]` | capas 1024² WebP (cena real + tipografia de `game/dev/render/cover.*`); sem ids, todas |

Dependências: `pip install -r tools/musicgen/requirements.txt` (numpy, scipy, numba), `ffmpeg` com libvorbis, Node 22.
`.build/` (WAV master, eventos, relatórios) fica fora do git.

> Os charts ficam na raiz da pasta da música (`<id>/easy.lnchart`), como em `docs/CHART_FORMAT.md` e no
> teste `game/tests/songs.test.ts` (que procura `public/songs/*/*.lnchart`). As capas (`cover.webp`) são de outro agente.

## Estrutura do código

```
lumisynth/   dsp (osciladores PolyBLEP, SVF, Karplus-Strong), instruments (bumbo, caixa, palmas, chimbal,
             baixos, supersaw, acordes "chop", piano elétrico FM, lead, sinos FM, vox chop por formantes,
             risers), fx (reverb por convolução, delay, chorus, sidechain, compressor), master (BS.1770,
             limitador true-peak sem latência), render, score, theory, analysis
songs/       common.py (progressões, linhas de baixo, padrões), uma composição por arquivo
build.py     pipeline de áudio e verificação          regen.sh   tudo de uma vez
```

Nada no caminho do som atrasa o sinal seco (filtros de master com fase zero, limitador com look-ahead
compensado), então o beat 0 fica exatamente em `offsetMs` e o grid é exato em amostras.

## Estruturas das músicas

| Música | Tom / BPM | Forma (compassos) | Ideia |
|---|---|---|---|
| **Yozakura Signal** 夜桜シグナル (J-pop / future funk) | Fá maior → Sol maior, 128 | intro 0–4 · verso 4–12 · pré 12–20 · refrão 20–28 · pós-refrão (vox chop) 28–36 · break 36–40 · build 40–44 · refrão 44–52 · refrão +2 semitons 52–60 · outro 60–64 | baixo funk com slap, acordes picotados com filtro, gancho do refrão em Bbmaj7–C7–Am7–Dm7–Gm7–C7–Fmaj7–A7, modulação final |
| **Hyperlane 2099** (EDM / electro) | Fá# menor, 150 | intro 0–8 · verso 8–16 · build 16–20 · drop 20–36 · break 36–44 · build 44–48 · drop 48–64 · outro 64–72 | supersaws com sidechain, sub + reese, gancho F#m–D–A–E, arpejo de onda quadrada, sino no break |
| **Hoshizora Orbit** 星空オービット (chill electronic) | Lá maior, 100 | intro 0–4 · verso 4–12 · build 12–16 · refrão 16–24 · break 24–28 · verso 28–32 · build 32–36 · refrão 36–44 (contracanto de sinos) · pós (vox) 44–48 · outro 48–52 | piano elétrico, pluck Karplus-Strong no verso, lead suave no refrão Dmaj7–E6–C#m7–F#m7 |
| **Luminote Theme** (menu, ambient) | Ré maior (lídio), 90 | laço de 32 compassos: A 0–8 pad + motivo de vidro · B 8–16 pulso + arpejo · C 16–24 melodia · D 24–32 esvazia e volta para A | o ciclo é renderizado 3× e o arquivo é o ciclo do meio, que já contém as caudas do ciclo anterior: fim → início sem emenda |

## Relatório de análise (OGG decodificado)

Medido por `build.py` no arquivo final decodificado (`ffmpeg ebur128`, true peak 4×). Alinhamento:
filtro casado com o ataque do próprio bumbo em cada tempo forte (downbeat) com bumbo, interpolação parabólica.

| Arquivo | Duração | BPM | offsetMs | LUFS integrado | True peak | Tamanho | Alinhamento dos downbeats (n · média · máx.) | Cliques | Sub < 60 Hz |
|---|---|---|---|---|---|---|---|---|---|
| yozakura-signal/audio.ogg | 2:04,0 | 128 | 500 | −14,1 | −1,3 dBTP | 2,27 MB (146 kbps) | 58 · −0,53 ms · 0,73 ms (100 % ≤ 2 ms) | 0 | 10 % |
| hyperlane-2099/audio.ogg | 1:59,0 | 150 | 320 | −14,1 | −1,2 dBTP | 2,21 MB (148 kbps) | 60 · −0,38 ms · 0,49 ms (100 %) | 0 | 24 % |
| hoshizora-orbit/audio.ogg | 2:09,2 | 100 | 400 | −14,1 | −1,3 dBTP | 2,34 MB (145 kbps) | 41 · −0,55 ms · 0,92 ms (100 %) | 0 | 13 % |
| menu/theme.ogg | 1:25,3 (laço inteiro) | 90 | 0 | −16,0 (de propósito, fica sob a interface) | −1,7 dBTP | 1,50 MB | 16 · −0,84 ms · 1,07 ms (100 %) | 0 | 9 % |

- Decodificado e WAV master têm o mesmo número de amostras e correlação cruzada com atraso 0 (o Vorbis não desloca o grid).
- DC: < 2·10⁻⁵ em todos. Final de cada música: fade de 2,5–3 s sobre a cauda.
- Laço do menu: `loopStartMs 0`, `loopEndMs 85333,333` (= 128 beats exatos). Salto na emenda decodificada 0,0013 contra
  0,118 de variação típica entre amostras (p99,9): continuidade de forma de onda.
- Contraste de loudness por seção (LUFS): Yozakura verso −15,6 → refrão −13,1/−12,8; Hyperlane verso −15,1 → drop −12,9/−12,7;
  Hoshizora verso −14,4 → refrão −12,8/−12,5.

## Charts

Gerados de forma determinística a partir dos eventos da própria composição (`tools/charts/generate.py`):

1. Cada ataque das trilhas com `chart=True` vira candidato no grid de 1/16. Saliência = peso do papel
   (melodia 1,0 · caixa/palmas 0,6 · bumbo 0,55 · sino 0,55 · baixo 0,42 · acordes 0,38 · arpejo 0,22 · chimbal 0,12) × velocidade
   + bônus métrico (tempo forte > tempo > colcheia > semicolcheia).
2. Por compasso ficam os K candidatos mais salientes, K proporcional à energia da seção (expoente por dificuldade);
   uma escala global é resolvida por bisseção para atingir a densidade alvo. Intervalo mínimo: fácil 1 tempo,
   normal 1/8, difícil+ 1/16 (semicolcheias só em sequências salientes).
3. Faixas: o contorno da melodia move a nota (subiu → direita), misturado com a altura relativa da nota na frase;
   bumbo na mão esquerda, caixa/palmas na direita, sequências rápidas alternam os polegares, acordes sempre um em cada mão.
4. Tipos: `hold` em notas longas da melodia (fácil: poucas, ≤ 2 tempos e nada durante), `big` no início de refrão/drop
   (no máx. 1 a cada 4 compassos), `small` em semicolcheias (difícil+), `alt` em contratempos e segundo instrumento, `tap` no resto.
5. Regras garantidas e conferidas pelo validador: nada nos primeiros 1,5 s; nenhuma repetição na mesma faixa mais rápida
   que 1/8 (todas as dificuldades); nada dentro de hold; mão que segura um hold não recebe outra nota; simultâneas ≤ limite
   (na prática no máximo 2, uma por polegar); níveis e `speedMultiplier` pela convenção do projeto.

### Estatísticas (saída de `node tools/charts/validate.mjs`)

| Música | Dif. | Faixas | Nível | Notas | Notas/s | Pico 4 s | ★ (`rateChart`) | tap | alt | small | big | hold |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| yozakura-signal | easy | 4 | 3 | 146 | 1,27 | 1,75 | 1,6 | 134 | 2 | 0 | 4 | 6 |
| yozakura-signal | normal | 4 | 5 | 275 | 2,39 | 3,75 | 3,4 | 228 | 27 | 0 | 6 | 14 |
| yozakura-signal | hard | 4 | 8 | 458 | 3,98 | 6,75 | 6,0 | 260 | 95 | 72 | 7 | 24 |
| yozakura-signal | expert | 4 | 12 | 664 | 5,77 | 10,00 | 9,0 | 269 | 205 | 153 | 7 | 30 |
| hyperlane-2099 | normal | 4 | 5 | 269 | 2,38 | 4,25 | 3,6 | 236 | 24 | 0 | 7 | 2 |
| hyperlane-2099 | hard | 6 | 9 | 475 | 4,20 | 7,75 | 7,8 | 282 | 111 | 65 | 8 | 9 |
| hyperlane-2099 | expert | 6 | 12 | 678 | 5,97 | 11,00 | 11,2 | 292 | 199 | 170 | 8 | 9 |
| hyperlane-2099 | master | 6 | 14 | 912 | 8,03 | 12,50 | 13,5 | 298 | 292 | 305 | 8 | 9 |
| hoshizora-orbit | easy | 4 | 2 | 150 | 1,24 | 1,75 | 1,6 | 131 | 10 | 0 | 3 | 6 |
| hoshizora-orbit | normal | 4 | 6 | 293 | 2,42 | 4,50 | 3,8 | 183 | 90 | 0 | 6 | 14 |
| hoshizora-orbit | hard | 6 | 9 | 484 | 3,99 | 8,00 | 8,0 | 184 | 143 | 129 | 4 | 24 |

Validador: **OK, 11 charts válidos**. O teste do motor (`cd game && npx vitest run tests/songs.test.ts`) também passa
(esquema, coerência song.json ↔ chart, estrelas e autoplay com 1 000 000).

## Limitações conhecidas

- Sem ouvido humano: a mixagem foi ajustada por medidas (bandas, LUFS por seção). Hyperlane ainda tem bastante sub (24 %, normal no gênero).
- Os charts são algorítmicos; valem uma passada humana no editor, principalmente expert/master (picos de 10–12,5 notas/s em 4 s).
- O tema do menu está em −16 LUFS (mais baixo que as músicas, −14) para ficar por baixo da interface.

## Onda 3 — seis músicas novas (originais)

Pedido: mais músicas nos gêneros do pedido original (chiptune de chefão, abertura de anime, Vocaloid, EDM,
pop brasileiro, orquestral). **Tudo é composição original**: nenhuma melodia, progressão-gancho ou riff de música
existente (Megalovania, aberturas de anime, hits de Vocaloid etc.) foi citado ou parafraseado; só o gênero e a energia.
Músicas protegidas do usuário entram pelo recurso "Importar minha música", não por aqui.

Código novo (as três músicas antigas não usam nada disso, então o áudio e os charts delas não mudam):

- `lumisynth/instruments_ext.py`: `Chip` (pulso 12,5/25/50 % e triângulo de 4 bits, arpejo de tracker), `ChipNoise`,
  `DistGuitar` (power chords com palm mute, amp + caixa, dobra L/R), `GuitarLead`, `VocalSynth` (cantora virtual sem
  palavras: 4 formantes por vogal, consoantes k t s n r h, scoop e vibrato), `Choir`, `Strings` (legato e spiccato), `Brass`,
  `Taiko` (com `template()` para o alinhamento), `Timpani`, `Surdo`, `Tamborim`, `Flute`, `FutureChord` (supersaw com LFO sincronizado).
- `songs/wave3.py`: `lines`, `harmonize`, `power`, `chip_chords`, `roots`, `drum_fill`, `toms`, `syllables`.
- `META["ogg_q"]` (padrão 5): as novas usam Vorbis q4 (~120 kbps, < 2,2 MB cada).
- `META["chart_style"]` em `tools/charts/generate.py` (opcional; sem ele nada muda): `holds_scale`, `role_w`, `rules`
  por dificuldade. Mirage/Horizon dão mais peso ao arpejo (streams), Aurora/Horizon têm mais holds,
  Maré Dourada dá mais peso à percussão (tamborim/surdo).

| Música | Gênero / tom / BPM | Forma (compassos) | Cena |
|---|---|---|---|
| **Mirage Boss Rush** | chiptune de chefão (`electronic`), Mi menor harmônico → Fá# menor, 175 | intro 0–4 · tema A 4–12 · A2 com 2ª voz 12–20 · ponte meio-tempo 20–28 · build 28–32 · clímax em semicolcheias 32–48 · break 48–56 · build 56–60 · final +2 60–76 · coda 76–84 | `sahara-dusk` |
| **Akatsuki Drive** 暁ドライブ | J-rock de abertura (`anime-op`), Ré → Mi♭, 180 | riff 0–8 · verso 8–24 · pré 24–32 · refrão 32–48 · interlúdio 48–52 · solo de guitarra 52–60 · piano 60–64 · build 64–68 · refrão +1 68–84 · outro 84–90 | `fuji-dawn` |
| **Prism Diva** プリズムディーヴァ | electro-pop estilo Vocaloid (`vocaloid`), Mi maior, 150 | intro 0–4 · verso 4–12 · pré 12–16 · refrão 16–24 · pós (chops) 24–28 · verso 28–36 · pré 36–40 · refrão 40–48 · ponte 48–56 · build de sílabas rápidas 56–60 · refrão final 60–68 · pós 68–72 · outro 72–76 | `aegean-coast` |
| **Aurora Bloom** | future bass (`edm`), Lá♭ maior, 140 | intro 0–8 · verso 8–16 · build 16–20 · drop meio-tempo 20–36 · break 36–44 · build 44–48 · drop 48–64 · outro 64–72 | `aurora-fjord` |
| **Maré Dourada** | samba-pop (`pop-br`), Lá maior, 128 | intro 0–4 · verso 4–12 · pré 12–16 · refrão 16–24 · batucada 24–28 · verso 28–36 · refrão 36–44 · ponte 44–48 · refrão + tag 48–60 · outro 60–64 | `rio-bay` |
| **Horizon Crown** | épico orquestral (`orchestral`), Ré menor → Mi menor, 140 | intro 0–4 · tema A 4–12 · A2 tutti 12–20 · lírico 20–28 · build 28–32 · clímax 32–48 · trompa solo 48–52 · build 52–56 · final +2 56–68 · coda 68–72 | `savanna-sunset` |

### Relatório (OGG decodificado)

| Arquivo | Duração | offsetMs | LUFS | True peak | Tamanho | Downbeats (n · média · máx.) | Onsets × notas (align_check: encontradas · mediana) | Cliques |
|---|---|---|---|---|---|---|---|---|
| mirage-boss-rush | 1:58,6 | 350 | −14,1 | −1,3 dBTP | 1,82 MB | 74 · −0,34 ms · 0,55 ms | 99,8 % · −1,7 ms | 0 |
| akatsuki-drive | 2:03,4 | 400 | −14,1 | −1,8 dBTP | 1,80 MB | 86 · −0,58 ms · 1,90 ms | 98,0 % · −0,5 ms | 0 |
| prism-diva | 2:04,9 | 300 | −14,1 | −1,2 dBTP | 1,92 MB | 71 · −0,32 ms · 5,99 ms (98,6 % ≤ 2 ms) | 96,1 % · −1,4 ms | 0 |
| aurora-bloom | 2:07,3 | 400 | −14,1 | −1,2 dBTP | 1,94 MB | 54 · −0,39 ms · 0,55 ms | 93,3 % · −1,6 ms | 0 |
| mare-dourada | 2:03,5 | 450 | −14,1 | −1,3 dBTP | 1,78 MB | 57 · −0,60 ms · 1,05 ms | 99,9 % · +2,9 ms | 0 |
| horizon-crown | 2:07,8 | 400 | −14,1 | −1,3 dBTP | 2,11 MB | 68 · −0,91 ms · 2,05 ms | 97,7 % · +1,6 ms | 0 |

As três antigas no mesmo `align_check`: 99,8–100 % encontradas, mediana −0,9 a −1,8 ms (o viés do detector).
Nenhuma amostra clipada, maior silêncio ≤ 0,45 s, primeira nota entre 1,50 e 1,60 s em todas.
Aurora tem menos onsets "achados" porque o sidechain em todo tempo do drop mascara ataques suaves (arpejos de sino);
mesmo assim 97 % das notas encontradas ficam a ≤ 10 ms da mediana.

### Charts (saída de `node tools/charts/validate.mjs`)

| Música | easy | normal | hard | expert | master |
|---|---|---|---|---|---|
| mirage-boss-rush | 4 · 144 · 1,30 | 4 · 272 · 2,42 | 4 · 462 · 4,15 | **6** · 639 · 5,74 | **6** · 889 · 7,99 |
| akatsuki-drive | 4 · 143 · 1,23 | 4 · 252 · 2,17 | 4 · 491 · 4,23 | **6** · 670 · 5,77 | **6** · 902 · 7,76 |
| prism-diva | 4 · 159 · 1,34 | 4 · 283 · 2,39 | 4 · 474 · 3,99 | 4 · 685 · 5,77 | **6** · 947 · 7,98 |
| aurora-bloom | 4 · 148 · 1,23 | 4 · 278 · 2,29 | 4 · 513 · 4,23 | 4 · 702 · 5,76 | 4 · 928 · 7,60 |
| mare-dourada | 4 · 146 · 1,27 | 4 · 269 · 2,34 | 4 · 450 · 3,91 | 4 · 672 · 5,83 | 4 · 918 · 7,97 |
| horizon-crown | 4 · 125 · 1,05 | 4 · 295 · 2,48 | 4 · 488 · 4,11 | 4 · 675 · 5,68 | **6** · 955 · 8,04 |

(faixas · notas · notas/s). Validador: **OK, 41 charts válidos**; os 11 charts antigos são idênticos byte a byte.
Capas: `game/dev/render/cover.ts` / `cover.html` (cena real + tipografia grande + "NOTEX SOUND LAB · BPM"), geradas com
`make-covers.mjs <ids>` quando as cenas novas já existiam (se a cena mudar depois, basta rodar de novo para essa capa).
