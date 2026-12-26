// Dados do jogo: raridades, armas e habilidades. Nada aqui depende de tela, para poder ser testado no Node.
const RAR = [
  // nome, chance por giro (%), cor, multiplicador de dano
  ['Comum', 59.8888989, '#8d8a84', 1], ['Incomum', 25, '#4f9a4c', 1.015], ['Raro', 10, '#2f7fc4', 1.03],
  ['Épico', 4, '#8e4bc0', 1.045], ['Lendário', 1, '#e08a12', 1.06], ['Mítico', .1, '#d62f4b', 1.075],
  ['Divino', .01, '#d9b21c', 1.09], ['Celestial', .001, '#1fa6a6', 1.105], ['Secreto', .0001, '#3a3440', 1.12],
  ['Cósmico', .000001, '#5a35d6', 1.135], ['Absoluto', .0000001, '#111111', 1.15],
].map(([name, p, color, mult], i) => ({ i, name, p, color, mult }));

/* Habilidades são componentes combinados com "+". Cada um aceita opções k=v:
   strike golpe à frente | dash avanço | aoe área em volta | at área no alvo | proj projétil | wave onda no chão
   beam feixe | hook puxa o alvo | goto vai até o alvo | tp surge atrás | zone campo | leap salto | buff bônus
   counter, rewind e rebirth são especiais.
   n golpes, r raio, d distância, st atordoa, root prende, up lança, kb empurra (negativo puxa), sl lentidão,
   dot dano contínuo, gb quebra-defesa, dl aviso, ret volta, home persegue, bn ricocheteia, low dano extra em vida baixa */
// raridade | arma | família | forma | cor 1 | cor 2 | habilidade 1 | dsl | habilidade 2 | dsl | variação | cor | aura
const RAW = `
0|Punho|punhos|none|#e7b98f|#c3272b|Uppercut: lança o inimigo para cima|strike r=8 up=1|Contra-golpe: postura de 3 s que devolve o golpe|counter|Punho Sombrio|#5b2a86|#7a3fb0
0|Bastão de Madeira|haste|staff|#9a6a3a|#d9b06a|Estocada: avanço reto|dash d=14|Giro Triplo: área 360°|aoe n=3 r=9|Bambu Jade|#4f9a5c|#7fd08a
0|Tanto|curta|knife|#dfe5ea|#7a2c2c|Corte Rápido: 3 talhos|strike n=3 r=7|Arremesso: a faca vai e volta|proj ret=1 w=1|Ronin|#8a2a1c|#ff7a3c
0|Bokken|espada|katana|#a8743f|#5d3b1e|Pancada: atordoa 0,5 s|strike st=.5|Ceifar: varre as pernas|strike r=9 ang=200 down=1|Laca Negra|#1d1a22|#55505f
0|Maça de Madeira|pesada|club|#8a5a30|#c79a5b|Rebatida: joga longe|strike kb=34|Golpe Pleno: carregado, quebra-defesa|strike gb=1 r=9 st=.6|Bronze|#a86a2c|#e8b25a
0|Frigideira|pesada|pan|#3b3b40|#7a4a2a|Panelada: tontura breve|strike st=.7|Óleo Quente: poça lenta|zone r=7 sl=.5 at=1|Dourada|#e0a820|#fff0b0
0|Pá|haste|shovel|#9aa0a6|#8a5a30|Terra na Cara: cega 1 s|strike blind=1 r=9|Cavada: surge atrás do alvo|tp up=1|Coveiro|#4a5552|#9fb3ad
0|Tenaz de Ferreiro|exotica|tongs|#4a4a50|#ff7a2c|Aperto: agarra e bate|hook d=11+strike st=.4|Têmpera: 5 golpes em brasa|strike n=5 dot=1|Fornalha|#c2410c|#ffb03a
0|Remo|haste|paddle|#b98a52|#3c8fb0|Remada: empurra em arco|strike ang=170 kb=26|Maré: onda curta|wave d=22 kb=14|Pirata|#6b2f2a|#d8f0f5
0|Vassoura|haste|broom|#a87b45|#e0c060|Varrida: derruba|strike ang=170 down=1|Voo Curto: salto e queda|leap r=8|Bruxa|#3b2a55|#6fe07a
0|Sombrinha Wagasa|exotica|umbrella|#c3272b|#f7efe0|Escudo Aberto: avança protegido|buff def=.5 t=2 +dash d=14|Planada: sobe e mergulha|leap r=8 hi=1|Tempestade|#3a5a8a|#9fc8ff
0|Machadinha|curta|axe|#b9c0c6|#8a5a30|Talho: dano ao longo do tempo|strike dot=1|Giro Lançado: arremesso curvo|proj curve=1 w=1|Gelo|#8fd8f0|#e8fbff
0|Porrete|pesada|club|#6d4a2a|#a08050|Esmagada: área pequena|aoe r=7 fw=5|Rugido: empurra todos|aoe r=11 kb=34|Tribal|#a34a24|#d8b98a
0|Tijolos|dupla|bricks|#b0492f|#d98a6a|Duplo Impacto: bate com os dois|strike n=2 st=.4|Muro: barreira de 3 s|buff wall=3 +strike kb=18|Obsidiana|#241f30|#6a5a90
0|Pavês de Madeira|exotica|shield|#8a5a30|#c3272b|Investida: desliza|dash d=18 kb=12|Levante: ergue o alvo|strike up=1|Heráldico|#2a4a9a|#e0b030
0|Cesto de Couro|punhos|gauntlet|#8a4f2a|#d9a066|Direto: soco longo|strike r=12 ang=50|Metralhadora: 8 socos|strike n=8|Cromado|#cfd8e0|#ffffff
1|Espada de Ferro|espada|sword|#c8d0d6|#6a4a2a|Corte Cruzado: X frontal|strike n=2 r=9|Salto Cortante: queda em área|leap r=8|Cavaleiro Azul|#2f5fc4|#8ab4ff
1|Adaga Gêmea|dupla|knife|#cfd6dc|#3a6a4a|Piscada: dash duplo|dash n=2 d=11|Tesoura: quebra-defesa curta|strike gb=1 r=7|Víbora|#4c9a2a|#a0f050
1|Lança|haste|spear|#c8d0d6|#8a5a30|Perfurar: longo alcance|strike r=16 ang=35|Salto de Vara: cai atrás|tp|Marfim|#f0e6d0|#ffffff
1|Machado de Lenhador|pesada|axe|#b0b8be|#9a3a24|Derrubada: quebra-defesa vertical|strike gb=1 ang=60|Tronco: rola em linha|wave d=34 kb=12 log=1|Outono|#c0601c|#f09030
1|Martelo|pesada|hammer|#7a8088|#8a5a30|Prego: crava no chão|strike root=.8|Tremor: onda de choque|aoe r=11 kb=14|Forja|#d0481c|#ffb050
1|Nunchaku|corrente|nunchaku|#8a3a24|#c8c8c8|Chicotada: 4 batidas|strike n=4|Defesa Giratória: rebate golpes|buff def=.3 t=2 +aoe n=4 r=8|Dragão Verde|#2f8a4a|#70e890
1|Tonfas|dupla|tonfa|#4a3324|#b98a52|Gancho: puxa a guarda|strike gb=1 kb=-8|Pião: avanço girando|dash d=16 n=1 spin=1|Guarda Imperial|#a01c30|#ff6a7a
1|Florete|espada|rapier|#e6ebf0|#d9b04a|Estoque Triplo: 3 pontos|strike n=3 r=11 ang=45|Passo de Duelo: esquiva e fura|dash d=-8+dash d=20|Rosa|#e07a9a|#ffc0d4
1|Foice de Mão|curta|sickle|#c0c8cc|#5a4030|Puxão: traz o alvo|hook d=18|Colheita: cura 8 no acerto|strike heal=8 ang=170|Lua Nova|#2a2540|#8878c0
1|Clava com Pregos|pesada|spiked|#7a5030|#c8c8c8|Rasgo: sangramento|strike dot=1|Giro Pesado: super armadura|buff def=.7 t=1.5 +aoe n=2 r=9|Ossos|#e8e0cc|#b0a898
1|Chicote|corrente|whip|#6a3a24|#c89060|Estalo: alcance médio|strike r=15 ang=40|Laço: prende 1 s|hook d=20 root=1|Cipó|#3a7a34|#90d060
1|Escudo Redondo|exotica|round|#8a9098|#c3272b|Investida: empurra|dash d=15 kb=24|Disco: lança o escudo|proj ret=1 w=1|Solar|#e8a820|#fff0a0
1|Cutelo|curta|cleaver|#b8c0c4|#4a3020|Açougue: 2 cortes fortes|strike n=2 r=8|Fúria: ataque +20% por 5 s|buff atk=1.2 t=5 +strike r=9|Ferrugem|#9a4a24|#ff6a40
1|Bastão Triplo|haste|triple|#a8743f|#c0c0c0|Extensão: alcance repentino|strike r=17 ang=35|Estalido: atordoa|strike st=.9|Pulso|#7a3ac0|#c890ff
2|Katana|espada|katana|#eef2f5|#3a2c58|Saque: corte instantâneo|dash d=20 fast=1|Mil Folhas: cortes atrasados|at n=6 r=7 dl=.5|Sakura|#f090b0|#ffc8dc
2|Alabarda|haste|halberd|#c0c8d0|#8a2a2a|Meia-Lua: arco amplo|strike r=13 ang=200|Estandarte: área que fortalece|buff atk=1.25 t=6 +aoe r=10|Real|#e0b030|#fff0a0
2|Mangual|corrente|flail|#6a7078|#8a5a30|Órbita: bola gira em volta|aoe n=4 r=10|Meteoro: arremesso pesado, quebra-defesa|proj gb=1 z=2.2 w=1|Lava|#d0401c|#ff9030
2|Cimitarra|espada|scimitar|#dfe5e8|#d0902c|Dança: 3 passos cortando|dash n=3 d=8|Miragem: clone confunde|buff invis=1.5 +proj home=1 clone=1|Deserto|#d8a860|#f8e0a0
2|Garras|punhos|claws|#c8d0d8|#5a3a2a|Bote: salta no alvo|leap r=6|Frenesi: 10 arranhões|strike n=10|Lobo|#5a6068|#ff4040
2|Corrente|corrente|chain|#8a9098|#5a6068|Gancho: puxa distante|hook d=30|Jaula: círculo que prende|at r=7 dl=.6 root=1.2|Espectral|#3aa070|#90ffc0
2|Marreta|pesada|hammer|#5a6068|#c3872c|Bate-Estaca: afunda o alvo|strike root=1|Terremoto: fissura em linha|wave d=36 up=1|Cristal|#60b8d8|#c8f4ff
2|Leques de Ferro|dupla|fan|#c0c8d0|#c3272b|Rajada: empurra|wave d=26 kb=28|Tornado: ergue o alvo|proj sp=26 up=1 z=2 tor=1|Pavão|#148a8a|#60e8b0
2|Montante|pesada|great|#c8d0d8|#4a4a5a|Parede de Aço: corta avançando|dash d=16 n=1 kb=10|Julgamento: golpe carregado, quebra-defesa|strike gb=1 r=12 ang=60|Inverno|#b0d8f0|#ffffff
2|Tridente|haste|trident|#8ab0b8|#c89a3c|Fisgada: prende e arremessa|strike r=12 ang=50 root=.4 kb=24|Redemoinho: puxa em área|zone r=11 pull=1|Abissal|#1c4a7a|#60c0ff
2|Chakram|exotica|chakram|#d8c060|#c0c8d0|Disco: ricocheteia|proj bn=3 w=1|Roda: avanço girando|dash d=20 spin=1|Tóxica|#7ab020|#c8ff40
2|Manoplas de Cavaleiro|punhos|gauntlet|#b0b8c0|#c3a03c|Esquiva e Gancho: contra curto|dash d=-7+dash d=15 up=1|Nocaute: soco carregado|strike st=1.2 kb=16 slow=1|Paladino|#f0e0a0|#fff8d0
3|Lâmina Flamejante|espada|sword|#ff8a2c|#c3272b|Trilha de Fogo: dash queima|dash d=20 dot=1|Pilar: erupção sob o alvo|at r=7 up=1 dl=.6|Fogo Azul|#2f7fe8|#80c8ff
3|Machado Glacial|pesada|axe|#90d8f0|#5a80a0|Estilhaço: cone de gelo|proj n=5 spread=.7 d=24 sl=.6|Prisão: congela 1,5 s|at r=6 root=1.5 dl=.5|Aurora|#50d0a0|#b080ff
3|Manoplas Trovão|punhos|gauntlet|#f0d040|#4a5a8a|Raio Direto: soco teleguiado|proj home=1 sp=70|Descarga: área elétrica|aoe r=11 st=.6 n=2|Plasma Rosa|#f060b0|#ffb0e0
3|Foice Sombria|haste|scythe|#5a4a70|#2a2535|Passo Sombrio: teleporte atrás|tp|Ceifa: mais dano em vida baixa|strike r=12 ang=200 low=1|Foice Carmesim|#b01c34|#ff5a6a
3|Arco-Lâmina|dupla|bow|#a0c878|#8a5a30|Corte Arqueado: onda cortante|proj cres=1 z=2 pierce=1|Chuva: lâminas do céu|at n=6 r=9 dl=.7|Élfico|#50b068|#e0ff80
3|Martelo Gravitacional|pesada|hammer|#4a3a80|#a080f0|Atração: junta inimigos|aoe r=16 kb=-30 dl=1|Peso: esmaga e prende|at r=7 root=1.2 dl=.5|Buraco Violeta|#7a20c0|#d080ff
3|Lança de Vento|haste|spear|#b0e8d8|#5a9a90|Furacão: avanço em espiral|dash d=24 spin=1|Corrente de Ar: combo aéreo|strike up=1+strike n=3 r=11|Céu|#90c8f8|#ffffff
3|Kusarigama|corrente|sickle|#c0c8d0|#3a3a44|Fisga: puxa e corta|hook d=26+strike n=2|Ciclone de Corrente: área longa|aoe r=14 n=4 dl=1|Ninja Escarlate|#b01c24|#ff6060
3|Lança de Justa|haste|lance|#e0e4e8|#c3272b|Carga: quebra-defesa em linha|dash gb=1 d=28|Empinar: salta e crava|leap r=8 root=.5|Diamante|#b8f0ff|#ffffff
3|Machado Rúnico|pesada|axe|#6a7a8a|#50c8a0|Runa: onda cortante rasteira|wave d=34|Brado: atordoa em área|aoe r=11 st=.9|Runas Azuis|#3060d0|#70b0ff
4|Excalibra|espada|great|#fff0b0|#d9a92c|Feixe: corte de luz|beam d=45|Juramento: escudo e explosão|buff def=.5 t=2 +aoe r=13 dl=1|Rei Caído|#7a7468|#e0b850
4|Dragão Duplo|dupla|katana|#d04030|#e0b030|Presas: avanço em X|dash n=2 d=13|Serpentes: dois dragões perseguem|proj n=2 home=1 z=1.8 spread=1|Yin-Yang|#f4f4f4|#303038
4|Punhos de Magma|punhos|gauntlet|#d84a1c|#3a2420|Soco Vulcão: lança e queima|strike up=1 dot=1|Erupção: pisão em área|aoe r=12 n=2 dl=.8|Vidro Vulcânico|#201c28|#ff5030
4|Lança Relâmpago|haste|spear|#f8e050|#4a60b0|Arremesso: vai até ela|goto d=36|Tempestade: 5 raios marcados|at n=5 r=8 dl=.7|Raio Negro|#282430|#a060ff
4|Foice da Maré|haste|scythe|#4aa8c8|#e0f0f0|Onda: arrasta inimigos|wave d=32 kb=24|Abismo: poça que puxa|zone r=10 pull=1 sl=.5 at=1|Coral|#f07a60|#ffc0a0
4|Machado Berserker|pesada|axe|#a02c24|#3a2a24|Salto Selvagem: queda, quebra-defesa|leap gb=1 r=8|Ira: dano sobe ao apanhar|buff rage=1 t=5 +strike r=10|Sangue de Gigante|#c83838|#ff9a90
4|Leque Lunar|exotica|fan|#d8dcf0|#5a60a0|Crescente: bumerangue duplo|proj n=2 ret=1 cres=1 spread=.8|Eclipse: escurece e teleporta|buff invis=1 +tp blind=1|Lua de Sangue|#b02030|#ff7070
4|Relógio-Espada|espada|clock|#d9b04a|#4a3a2a|Rebobinar: volta 2 s|rewind+strike r=9|Ponteiro: alvo lento 3 s|proj sl=3 home=1|Ampulheta|#e8c878|#fff0c0
5|Presa do Fênix|espada|scimitar|#ff7a2c|#f0c030|Asa: dash flamejante|dash d=24 dot=1|Renascer: se cair em 5 s, volta com 25|rebirth|Fênix Branca|#fff4e8|#ffd0a0
5|Quebra-Mundos|pesada|hammer|#6a5a50|#70c060|Fenda: racha o chão|wave d=40 up=1|Placa: ergue rocha e arremessa|proj z=3 kb=24 sp=45 rock=1|Núcleo Verde|#30a050|#90ff90
5|Katana do Vazio|espada|katana|#3a2a6a|#b090ff|Corte Dimensional: acerta à distância|at r=6 dl=.3|Domínio: esfera de cortes|aoe r=14 n=6 dl=1|Vazio Branco|#f0f0ff|#ffffff
5|Garras do Kitsune|punhos|claws|#f08a30|#fff0e0|Caudas: 9 golpes|strike n=9 r=10|Fogo-Fátuo: orbes perseguem|proj n=4 home=1 spread=1.6 sp=34|Kitsune Azul|#3a7ae0|#90d0ff
5|Âncora Colossal|corrente|anchor|#4a5a68|#c89a3c|Lançar Âncora: puxa-se até ela|goto d=32|Naufrágio: maremoto|wave d=40 z=7 kb=20|Navio Fantasma|#4a9a88|#a0ffe0
5|Naginata do Dragão|haste|halberd|#d8e0e4|#c3272b|Sopro: lâmina voa e volta|proj ret=1 cres=1 z=2|Escamas: combo acelerado|buff haste=1 t=5 +strike n=4 r=11|Dragão Escarlate|#d0202c|#ffa040
6|Lâmina do Arcanjo|espada|great|#fffbe8|#e8c040|Mergulho Alado: cai do céu|leap r=9 hi=1|Sentença: espadas cercam o alvo|at n=6 r=7 dl=.6 root=.8|Anjo Caído|#2a2430|#8a7aa0
6|Cajado do Rei Macaco|haste|staff|#d03028|#f0c030|Estica: golpe gigante|strike r=22 ang=35|Clones: 3 cópias atacam|proj n=3 home=1 clone=1 spread=1.4 sp=30|Nuvem Dourada|#f0c840|#fff4b0
6|Machado do Trovão|pesada|axe|#8ab0e0|#f0d850|Arremesso: retorna eletrificado|proj ret=1 w=1 st=.4|Ira do Céu: coluna de raios, quebra-defesa|at gb=1 r=9 dl=1|Tempestade Vermelha|#d02838|#ff8080
6|Tridente do Oceano|haste|trident|#3ab0c0|#f0d080|Gêiser: ergue o alvo|at r=7 up=1 dl=.5|Dilúvio: área alagada deixa rivais lentos|zone r=13 sl=.8|Mar Negro|#182838|#4080a0
7|Espada Constelação|espada|sword|#a0b8ff|#fff0a0|Traço Estelar: liga 3 pontos|dash n=3 d=12|Supernova: explosão carregada|aoe r=15 dl=1 kb=20|Nebulosa Rosa|#f080c0|#ffc0f0
7|Lança Solar|haste|spear|#ffd040|#ff8a20|Disparo Solar: feixe reto que perfura|beam d=50|Meio-Dia: clarão cega 1 s em área curta|aoe r=11 blind=1|Eclipse Total|#201820|#ffb040
7|Foices da Aurora|dupla|sickle|#70f0c0|#a080ff|Boomerang Boreal: duas curvas|proj n=2 ret=1 home=1 spread=1.2 w=1|Véu: invisível 2 s e golpe|buff invis=2 +tp|Aurora Austral|#f070a0|#80f0ff
8|Lâmina Amaldiçoada|espada|katana|#4a1c3a|#e03058|Maldição: teleporta em zigue-zague|tp n=3|Grilhão: congela o alvo 1 s|at r=6 root=1 dl=.3 n=2|Alma Presa|#3080e0|#90e0ff
9|Devora-Galáxias|haste|scythe|#2a1a5a|#f0a0ff|Órbita: planetas golpeiam|aoe n=6 r=12|Horizonte: buraco negro, quebra-defesa|zone gb=1 r=12 pull=1 at=1 dl=1|Quasar|#e0f0ff|#ffffff
10|O Primeiro Punho|punhos|gauntlet|#18141c|#e8b830|Gênese: soco abre cratera|aoe r=11 fw=6 up=1|Silêncio: um golpe de 45, aviso de 2 s|strike r=12 ang=90 dl=2 big=45|Fim dos Tempos|#0c0a10|#ffd040`;

const parseAb = (txt, dsl) => {
  const [name, desc] = txt.split(': ');
  const steps = dsl.split('+').map(s => {
    const [k, ...o] = s.trim().split(/\s+/), st = { k };
    o.forEach(x => { const [a, b] = x.split('='); st[a] = +b; });
    return st;
  });
  return { name, desc, steps, gb: steps.some(s => s.gb) };
};
const WPN = RAW.trim().split('\n').map((l, i) => {
  const c = l.split('|');
  return { i, id: c[1].normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z]+/g, '-'), rar: +c[0], name: c[1], fam: c[2], shape: c[3], c1: c[4], c2: c[5],
    ab: [parseAb(c[6], c[7]), parseAb(c[8], c[9])], skin: { name: c[10], c1: c[11], c2: c[12] } };
});
const BY_ID = Object.fromEntries(WPN.map(w => [w.id, w]));
const FIST = WPN[0];
const POOL = RAR.map(r => WPN.filter(w => w.rar === r.i && w !== FIST));

// Sorte multiplica de Épico para cima (máximo 4x) e o excesso sai do Comum.
function odds(luck = 1) {
  luck = Math.min(4, Math.max(1, luck));
  const p = RAR.map((r, i) => i >= 3 ? r.p * luck : r.p);
  p[0] -= p.reduce((a, b) => a + b, 0) - RAR.reduce((a, r) => a + r.p, 0);
  return p;
}
function roll(luck = 1, rnd = Math.random) {
  const p = odds(luck);
  let x = rnd() * p.reduce((a, b) => a + b, 0), r = 0;
  // do mais raro para o mais comum, para não perder as chances minúsculas em arredondamento
  for (r = p.length - 1; r > 0; r--) { if (x < p[r]) break; x -= p[r]; }
  const l = POOL[r];
  return l[Math.floor(rnd() * l.length)];
}
if (typeof module !== 'undefined') module.exports = { RAR, WPN, POOL, odds, roll, FIST };
