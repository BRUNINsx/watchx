# Luminote — Licenciamento de músicas e conteúdo (Agente 1)

> **Aviso:** este documento é uma pesquisa prática, **não é parecer jurídico**. Antes de distribuir qualquer música de terceiros (principalmente comercial), consulte um advogado de direito autoral/entretenimento. Itens **(a verificar)** não foram confirmados em fonte primária.
> Regra do projeto (já em `types.ts`): **só sai no app música com `license.verified === true`.**

## 0. Conceitos rápidos

Uma música gravada tem **dois direitos diferentes**, e um jogo precisa dos dois:

| Direito | Quem detém | Licença necessária para o jogo |
|---|---|---|
| **Obra musical** (melodia + letra) | Compositor/letrista, normalmente administrado por uma **editora** (*publisher*) | Sincronização/reprodução da obra |
| **Fonograma / master** (a gravação) | **Gravadora** (*label*) ou o próprio artista independente; intérpretes têm direitos conexos | Uso do master |

- Um jogo de ritmo **sincroniza** a música com imagens e cria um **chart** a partir dela. Isso é adaptação/sincronização, não simples execução.
- No Brasil (Lei 9.610/98), cada modalidade de uso depende de **autorização prévia e expressa** (art. 29), e contratos de direito autoral **se interpretam restritivamente** (art. 4). O que não estiver escrito **não está autorizado**. [Lei 9.610/98](https://www.planalto.gov.br/ccivil_03/leis/l9610.htm)
- Direitos morais (crédito, integridade) são inalienáveis no Brasil (arts. 24–27): sempre creditar e não deformar a obra.

---

## 1. osu! Featured Artists (FA)

**O que é:** programa da ppy (osu!) que licencia faixas de artistas para uso **dentro do osu!**. Fontes: [Featured Artists](https://osu.ppy.sh/wiki/en/Featured_Artists), [Licensing](https://osu.ppy.sh/help/wiki/Licensing), [Usage permissions](https://osu.ppy.sh/wiki/en/Usage_permissions).

- As faixas listadas na página de cada artista são aprovadas **para criar beatmaps do osu!**. A licença cobre o jogo, o site e vídeos ligados ao osu!.
- Licenças **não exclusivas**, em geral perpétuas, com pagamento único negociado com a ppy (contato: music@ppy.sh).
- Faixas do mesmo artista que **não** estão na listagem **não** são licenciadas. Alguns artistas têm restrições extras (ex.: só faixas colaborativas, ou uso não comercial fora da listagem).

**Um jogo de terceiros pode usar faixas FA? Não.**
- O acordo é entre a ppy e o artista, para uso no osu!. Não há sublicença para outros jogos. Ser "Featured Artist" não torna a faixa livre.
- Beatmaps do osu! (charts) também têm autores (mappers). Importar ou converter `.osz` para o catálogo exige permissão do mapper **e** dos donos da música.
- **Caminho correto:** como as licenças FA são não exclusivas, o artista continua livre para licenciar a mesma faixa para o Luminote. **Contatar o artista ou o selo diretamente** e assinar um acordo próprio (§3). Alguns artistas publicam termos próprios mais abertos. Ler e arquivar esses termos.
- **Ação:** remover `"osu-featured-artist"` dos exemplos de `LicenseInfo.type` em `types.ts` (ou marcá-lo como **não aceito**) e usar `"artist-agreement"`.

---

## 2. Free Music Archive (FMA) e Creative Commons (CC)

O [FMA](https://freemusicarchive.org/) hospeda faixas com **licenças diferentes por faixa** (CC variadas e termos próprios do site) **(a verificar os termos atuais do FMA)**. A licença vale por faixa: conferir sempre na página da faixa e arquivar uma captura.

| Licença | Serve para o Luminote? | Observações |
|---|---|---|
| **CC0** | ✔ Sim | Sem condições. Creditar mesmo assim (boa prática). |
| **CC BY 4.0** | ✔ Sim (preferida) | Exige atribuição correta e indicar alterações. |
| **CC BY-SA 4.0** | ⚠ Com cuidado | O material adaptado (áudio editado + sincronização + provavelmente o chart) deve sair sob BY-SA. Publicar o chart sob CC BY-SA. Se isso "contamina" o app é discutível: consultar advogado **(a verificar)**. |
| **CC BY-NC (-SA/-ND)** | ✘ Não (sem acordo extra) | "NC" proíbe uso voltado a vantagem comercial. Anúncios, compras no app ou app pago já tornam o uso comercial. Mesmo grátis, o risco é alto. Só com licença comercial à parte do artista. |
| **CC BY-ND / BY-NC-ND** | ✘ Não | A CC trata **sincronizar música com imagem em movimento como adaptação**, o que o ND proíbe ([CC — Legal music for videos](https://creativecommons.org/legalmusicforvideos)). Um chart sincronizado entra nesse caso. Cortar e editar a faixa também. |
| CC 3.0/2.5 e portadas | ⚠ | Aceitáveis (CC0/BY/BY-SA), mas preferir 4.0. Registrar a versão exata. |

**Armadilhas comuns em CC:**
- **Quem publicou é mesmo o dono?** A licença CC só vale se quem licenciou tinha os direitos. Verificar o canal oficial do artista e se há samples não liberados.
- **Membros de sociedades de gestão** (ECAD/ABRAMUS/UBC, JASRAC, ASCAP etc.) podem ter cedido direitos que impedem uma licença CC válida para certos usos **(a verificar caso a caso)**.
- **Content ID:** faixas CC distribuídas por agregadores (DistroKid etc.) podem gerar reclamações automáticas em vídeos de gameplay. Pedir ao artista para liberar (*whitelist*) o canal ou confirmar que a faixa não está no Content ID.

**Formato de atribuição (TASL: Título, Autor, Fonte, Licença + alterações).** Exibir na tela de detalhes da música e nos créditos:
```
"Título da Faixa" — Nome do Artista (https://link-da-fonte)
Licença: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/)
Alterações: corte, normalização de volume e chart de jogo criados por Luminote.
```
Referência: [CC — Recommended practices for attribution](https://wiki.creativecommons.org/wiki/Recommended_practices_for_attribution).

---

## 3. Artistas independentes — checklist do acordo

Use um contrato simples, por escrito e assinado (assinatura eletrônica serve). Itens:

1. **Partes e cadeia de direitos:** quem é titular da **obra** (compositores/letristas, % de cada um) e do **master**. Há editora ou gravadora? Há samples (liberados)? O artista é filiado a alguma sociedade (ECAD/ABRAMUS/UBC, JASRAC, NexTone)? Se for, a editora ou a sociedade pode precisar assinar também.
2. **Objeto:** faixas exatas (título, versão, duração, ISRC/ISWC se houver) e arquivos entregues (stems são opcionais).
3. **Usos autorizados, listados um a um** (a lei brasileira interpreta restritivamente):
   - inclusão e redistribuição **dentro do app** (embutida no APK e/ou baixada depois);
   - **edição** (corte, fade, loop, normalização, versão curta), **sincronização** com imagens e efeitos e **criação de charts** (obras derivadas: de quem é o chart?);
   - **prévia** na seleção de músicas e uso como música de menu;
   - **marketing:** trailers, capturas, loja (Google Play), redes sociais, streams oficiais;
   - permissão para **jogadores** gravarem e transmitirem gameplay (e compromisso de não reclamar via Content ID).
4. **Uso comercial:** o app pode ter anúncios, compras ou ser pago?
5. **Território:** mundial (recomendado).
6. **Prazo:** perpétuo (ideal) ou prazo fixo com renovação. Definir o que acontece no fim: remoção do catálogo em X dias, manutenção para quem já baixou ou não.
7. **Exclusividade:** não exclusiva (padrão; o artista continua livre).
8. **Remuneração:** gratuita com crédito, valor fixo único ou participação na receita (base de cálculo, periodicidade, relatórios).
9. **Crédito:** forma exata do nome, links e onde aparece.
10. **Garantias e indenização:** o artista garante que tem os direitos e que não há samples sem liberação.
11. **Retirada (takedown) e rescisão:** canal de contato, prazos e o que acontece com recordes de jogadores (manter o histórico e esconder a música).
12. **Materiais extras:** capa/arte (mesmos termos?) e foto/nome do artista para divulgação.
13. **Lei aplicável e foro.**
14. **Assinatura**, data e cópia arquivada (§6.4).

---

## 4. Música comercial — caminhos realistas

> Resumo: **nada de música comercial sem contrato com editora + gravadora** (ou editora + regravação própria). É caro, lento e quase sempre tem prazo. Para o protótipo e a primeira versão, ficar em **músicas originais** (já é o caso) e em **artistas independentes/CC BY**.

| Categoria | Obra (composição) | Master (gravação) | Observações |
|---|---|---|---|
| **Anime OP/ED** | Editora (muitas vezes ligada ao comitê de produção) e/ou JASRAC/NexTone | Gravadora (Aniplex, Lantis, Sony Music, Pony Canyon, avex etc.) | A música **não** inclui imagens do anime, logos, personagens nem o nome do anime como marca: isso exige licença à parte do **comitê de produção**. A "TV size" é uma edição da gravadora. |
| **J-pop** | Editora; muitas obras são administradas pela **JASRAC** ou **NexTone**, que podem licenciar alguns usos em jogos para obras sob sua gestão **(a verificar categorias e exceções por obra)** | Gravadora | Caminho comum em jogos: **regravação (cover) própria** + licença da obra. Evita o master original, mas exige a obra. |
| **Vocaloid** | O **produtor (ボカロP)** é o dono da música (às vezes registrada na JASRAC/NexTone) | O produtor (ou o selo dele) | A **personagem** (Hatsune Miku etc.) é da **Crypton**. A licença PCL/piapro cobre só uso **não comercial** de ilustrações ([piapro — para criadores](https://piapro.net/intl/en_for_creators.html), [piapro license](https://piapro.net/license)). Usar nome ou imagem da personagem num jogo comercial exige licença da Crypton. Para usar só a **música**, licenciar com o produtor, sem imagem ou nome da personagem como chamariz **(a verificar EULA do voicebank)**. |
| **Pop internacional** | Grandes editoras (UMPG, Sony Music Publishing, Warner Chappell…) | Grandes gravadoras (UMG, Sony, Warner) | Valores altos, prazo fixo (1–3 anos é comum **(a verificar)**) e aprovação de uso. Prever remoção ao vencer (`expiresAt`). |
| **Pop brasileiro** | Editora (autores associados a ABRAMUS, UBC etc.) | Gravadora ou artista | O **ECAD** arrecada **execução pública**. Ele **não** concede licença de sincronização para jogo: isso se negocia com a editora. Se o ECAD cobraria algo pelo uso dentro do app é incerto **(a verificar com advogado)**. [ECAD](https://www4.ecad.org.br/?p=97), [Conjur — música em jogos](https://www.conjur.com.br/?p=847307) |
| **Rock (nacional ou internacional)** | Igual ao pop. Bandas independentes costumam ter edição própria | Selo ou a própria banda | Bandas independentes = negociação direta mais fácil (§3). |

**NÃO é permitido sem acordo (lista não exaustiva):**
- Extrair áudio do YouTube, Spotify, CD ou outros jogos, mesmo um trecho de 30 s. "Só um pedacinho" **não** é exceção legal. O art. 46 da Lei 9.610/98 (pequenos trechos para estudo, crítica etc.) não cobre entretenimento distribuído. O *fair use* dos EUA também não deve ser contado como proteção.
- Usar covers ou remixes feitos por outras pessoas (há direitos da obra **e** do novo master).
- Usar charts feitos pela comunidade de outros jogos (osu!, Sonolus, simuladores de SEKAI etc.).
- Capas de álbum, logos, cenas, personagens ou nomes de artistas como chamariz/endosso.
- Distribuir músicas enviadas por usuários sem verificação (§6).

**Outros ativos (não só música):**
- **Fontes OFL:** podem ser embutidas, mas é preciso **incluir o texto da licença OFL** no app (tela de créditos/licenças) e respeitar os *Reserved Font Names* se a fonte for modificada.
- SFX e texturas de terceiros: mesma lógica de licença (CC0/BY ok, NC/ND não).
- **Nome "Luminote":** fazer busca de marca (INPI e Google Play) antes de publicar **(a verificar)**.

---

## 5. Situação atual do catálogo

As nove músicas e o tema do menu são **composições originais sintetizadas por código** (`tools/musicgen`), artista exibido "NoteX Sound Lab":
- Onda 1: Yozakura Signal, Hyperlane 2099, Hoshizora Orbit e o tema do menu.
- Onda 3: Mirage Boss Rush (chiptune), Akatsuki Drive (J-rock de abertura), Prism Diva (electro-pop estilo Vocaloid, cantora
  sintética sem palavras), Aurora Bloom (future bass), Maré Dourada (samba-pop) e Horizon Crown (orquestral).
  Compostas do zero: só o gênero e a energia foram inspirados nos pedidos (ex.: "Megalovania", aberturas de anime); nenhuma
  melodia, riff, progressão-gancho ou letra de obra existente foi usada. Sem samples (todo som é oscilador, ruído e filtro).
- Músicas protegidas que o usuário já tem ficam no recurso "Importar minha música" (`category: "personal"`, só no aparelho
  dele), fora do catálogo e do APK.
- `license = { type: "original", holder: "<titular do projeto>", terms: "Composição original do projeto Luminote; todos os direitos reservados ao titular", verified: true }`.
- Confirmar que o sintetizador **não usa samples de terceiros** (se usar, registrar a licença de cada um).

---

## 6. Processo do Luminote

### 6.1 Duas categorias de catálogo (`SongMeta.category`)

| Categoria na UI | Valor | Entra aqui | Tipos de licença aceitos (`license.type`) |
|---|---|---|---|
| **Licenciadas oficialmente** | `"official"` | Originais do projeto e músicas com **contrato assinado** com os titulares | `"original"`, `"artist-agreement"`, `"label-agreement"`, `"publisher+label-agreement"` |
| **Comunidade com direitos verificados** | `"community"` | Faixas de licença aberta compatível, ou enviadas pelo próprio artista com declaração assinada | `"CC0-1.0"`, `"CC-BY-4.0"`, `"CC-BY-3.0"`, `"CC-BY-SA-4.0"` (com chart BY-SA), `"artist-declaration"` |

Tipos **recusados** pelo validador: qualquer `NC`, qualquer `ND`, `"osu-featured-artist"`, `"unknown"`, `"fair-use"`.

### 6.2 Metadados

Campos existentes em `LicenseInfo` (`game/src/core/types.ts`) e como preencher:

| Campo | Conteúdo |
|---|---|
| `type` | Identificador da tabela §6.1 (padrão SPDX para CC) |
| `holder` | Titular(es): "Artista X (obra e master)" ou "Editora Y (obra); Selo Z (master)" |
| `url` | Link para o texto da licença (CC) ou para o registro interno do acordo (não público) |
| `terms` | Resumo do que é permitido: "app (embutido e download), edição, charts, prévia, marketing; mundial; perpétuo; comercial" |
| `verified` | `true` só depois do checklist §6.3 com **dois revisores** |
| `attribution` | Texto exato a exibir (TASL, §2) |

**Campos sugeridos para uma versão futura do contrato** (mudança coordenada em `types.ts`. Até lá, guardar no registro de direitos §6.4):
`sourceUrl`, `licenseVersion`, `composer`, `lyricist`, `performer`, `publisher`, `masterOwner`, `isrc`, `iswc`, `allowsCommercial`, `allowsDerivatives`, `territories`, `expiresAt` (ISO; o app esconde a música depois dessa data), `chartLicense` (ex.: `"CC-BY-SA-4.0"` ou `"proprietary"`), `chartAuthor`, `evidenceId`, `verifiedBy[]`, `verifiedAt`, `contentId` (`"none" | "whitelisted" | "unknown"`).

### 6.3 Checklist de verificação (por música)

1. [ ] Titulares da **obra** e do **master** identificados (nomes, %, editora/selo, sociedade).
2. [ ] Identidade de quem licencia confirmada: link a partir do site ou rede **oficial** do artista, ou e-mail de domínio oficial.
3. [ ] Licença compatível (§6.1). Versão exata registrada.
4. [ ] Usos cobertos: app, edição, sincronização/chart, prévia, marketing, comercial, território, prazo.
5. [ ] Samples: ausentes ou liberados (declaração do artista).
6. [ ] Content ID verificado (ou canal oficial liberado).
7. [ ] Texto de atribuição pronto e conferido com o artista (quando houver acordo).
8. [ ] Evidências arquivadas (§6.4) com hash.
9. [ ] Revisor 1 e revisor 2 (pessoas diferentes) aprovaram → `verified: true`.
10. [ ] O build passa no validador de licenças (Agente 4/5): falha se `verified !== true`, se o `type` não estiver na lista permitida ou se `attribution` estiver vazio em CC-BY/BY-SA.

### 6.4 Guarda de evidências
- **Registro de direitos** (`rights/registry.json`, fora do APK e fora de `public/`) com uma entrada por música: `songId`, todos os campos de §6.2, lista de evidências (nome do arquivo + **sha256** + data).
- Evidências: contrato assinado (PDF), e-mails trocados, captura de tela **datada** da página da licença e do perfil do artista, link no Wayback Machine (archive.org), declaração de samples.
- **Contratos e dados pessoais não vão para o repositório público.** Guardar num armazenamento privado com backup. No repositório, só o hash e um identificador.
- Guardar por todo o tempo em que a música estiver no app **mais** o prazo de prescrição aplicável **(a verificar com advogado)**.

### 6.5 Procedimento de retirada (takedown)
1. **Canal público:** e-mail de direitos autorais na tela de Créditos e na página da loja.
2. **Recebimento:** registrar data, reclamante, obra, prova de titularidade e URL/ID da música no app. Confirmar o recebimento em até 2 dias úteis (meta interna).
3. **Análise:** comparar com o registro de direitos (§6.4). Se a reclamação parecer fundada, ou se não houver evidência suficiente, **retirar por precaução**.
4. **Retirada:** remover a música do catálogo (`index.json`), gerar um novo build/APK e publicar a atualização. Como o app é offline, a remoção chega com a próxima versão. *Futuro:* uma lista de bloqueio remota opcional (JSON assinado) para esconder a música sem esperar atualização.
5. **Dados do jogador:** recordes ficam guardados, mas a música some da biblioteca (aparece como "indisponível" em Recordes).
6. **Resposta:** informar o reclamante e, se for o caso, o artista que enviou a faixa (contranotificação se houver contrato válido).
7. **Registro:** manter um histórico de todas as reclamações e decisões. Rever o processo de verificação se a falha foi nossa.
8. Seguir também os procedimentos de propriedade intelectual do Google Play quando a reclamação chegar por lá.

---

## Fontes
- osu!: [Featured Artists](https://osu.ppy.sh/wiki/en/Featured_Artists) · [Licensing](https://osu.ppy.sh/help/wiki/Licensing) · [Usage permissions](https://osu.ppy.sh/wiki/en/Usage_permissions)
- Creative Commons: [Legal music for videos (sincronização = adaptação)](https://creativecommons.org/legalmusicforvideos) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) · [Boas práticas de atribuição](https://wiki.creativecommons.org/wiki/Recommended_practices_for_attribution)
- Crypton/piapro: [For creators](https://piapro.net/intl/en_for_creators.html) · [License](https://piapro.net/license)
- Brasil: [Lei 9.610/98](https://www.planalto.gov.br/ccivil_03/leis/l9610.htm) · [ECAD](https://www4.ecad.org.br/?p=97) · [Conjur — música em jogos](https://www.conjur.com.br/?p=847307)
- Japão: [JASRAC](https://www.jasrac.or.jp/) · [NexTone](https://www.nex-tone.co.jp/) (termos para jogos **a verificar**)
- [Free Music Archive](https://freemusicarchive.org/)
