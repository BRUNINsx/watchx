# Gera os ícones da interface: python3 art_src/ui/icons.py assets/ui/icons
# Estilo: pictograma de placa, traço 6 em grade 64, pontas redondas, branco.
import sys, os
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
def dot(x, y, r): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" stroke="none"/>'
def ring(x, y, r, w=6): return f'<circle cx="{x}" cy="{y}" r="{r}" stroke-width="{w}"/>'
def p(d, w=None): return f'<path d="{d}"' + (f' stroke-width="{w}"' if w else '') + '/>'
def f(d): return f'<path d="{d}" fill="#fff" stroke-width="3"/>'
def fs(d): return f'<path d="{d}" fill="#fff" stroke="none" fill-rule="evenodd"/>'
def man(hx, hy, *ds): return dot(hx, hy, 6.5) + ''.join(p(d) for d in ds)
STAR = "M32 7 L39.6 23.2 L57.4 25.5 L44.3 37.8 L47.7 55.4 L32 46.7 L16.3 55.4 L19.7 37.8 L6.6 25.5 L24.4 23.2 Z"
CAR = "M9 45 V35 L17 32 L23 20 H43 L49 32 L55 36 V45 Z"
I = {
 # navegação
 'jogar': f("M20 12 L50 32 L20 52 Z"),
 'carreira': p("M17 58 V8") + f("M19 11 H50 L43 21.5 L50 32 H19 Z"),
 'sandbox': f("M9 38 H28 V56 H9 Z") + p("M38 40 H55 V55 H38 Z") + p("M23 14 H41 V29 H23 Z"),
 'garagem': p("M8 26 L32 10 L56 26 V55 H8 Z") + p("M20 55 V38 H44 V55 M20 46 H44", 5),
 'loja': p("M12 24 H52 L49 56 H15 Z") + p("M23 30 V18 a9 9 0 0 1 18 0 V30", 5),
 'personagem': man(32, 12, "M17 39 L22 26 H42 L47 39", "M32 27 V40 M32 40 L25 57 M32 40 L39 57"),
 'config': ring(32, 32, 14, 9) + p("M32 7 V16 M32 48 V57 M7 32 H16 M48 32 H57 M14.3 14.3 L20.7 20.7 M43.3 43.3 L49.7 49.7 M49.7 14.3 L43.3 20.7 M20.7 43.3 L14.3 49.7", 9),
 'estatisticas': p("M14 52 V36 M32 52 V14 M50 52 V26", 9),
 'voltar': p("M39 12 L19 32 L39 52", 8),
 'avancar': p("M25 12 L45 32 L25 52", 8),
 'fechar': p("M15 15 L49 49 M49 15 L15 49", 8),
 'ok': p("M11 34 L26 49 L53 17", 8),
 'cadeado': f("M13 30 H51 V56 H13 Z") + p("M21 29 V20 a11 11 0 0 1 22 0 V29"),
 'estrela': f'<path d="{STAR}" fill="#fff" stroke-width="4"/>',
 'estrela_vazia': f'<path d="{STAR}" stroke-width="4.5"/>',
 'moeda': ring(32, 32, 22, 6) + p("M23 24 H41 M32 24 V43", 6.5),
 'alvo': ring(32, 32, 23, 5) + fs("M32 13 A19 19 0 0 1 51 32 H32 Z M32 51 A19 19 0 0 1 13 32 H32 Z"),
 'mais': p("M32 12 V52 M12 32 H52", 8),
 # ações do personagem
 'pular': man(37, 11, "M35 22 L30 37", "M20 20 L35 23 L48 13", "M30 37 L42 42 L38 53", "M30 37 L20 43 L10 38") + p("M20 60 H46", 4),
 'correr': man(41, 11, "M37 22 L30 36", "M18 31 L25 22 L37 22 L45 31 L54 28", "M30 36 L41 42 L38 57", "M30 36 L23 47 L9 47"),
 'agachar': man(43, 22, "M38 32 L25 41", "M37 33 L47 43", "M25 41 L41 45 L36 58 H44", "M25 41 L17 53 L22 58 H26"),
 'parkour': man(45, 13, "M39 21 L23 26", "M38 22 L36 39", "M23 26 L9 21", "M23 26 L10 34") + f("M25 44 H54 V58 H25 Z"),
 'ragdoll': man(18, 45, "M23 37 L37 26", "M25 36 L13 26", "M26 36 L39 46", "M37 26 L51 30 L56 19", "M37 26 L36 11 L48 7"),
 'levantar': man(40, 14, "M36 24 L28 38", "M36 25 L46 36", "M28 38 L42 42 V57", "M28 38 L20 52 L10 56") + p("M12 32 V10 M5 17 L12 9 L19 17", 5),
 'interagir': fs("M24 38 V13 a5.5 5.5 0 0 1 11 0 V27 l14 3 a6 6 0 0 1 4.6 7 l-3 15 a8 8 0 0 1 -7.800 6 H31 a10 10 0 0 1 -7.500 -3.500 L10 42 a4.900 4.900 0 0 1 7.200 -6.500 Z") ,
 'pegar': p("M20 33 V19 M29 31 V12 M38 31 V14 M47 34 V22", 7) + fs("M16.5 31 H50.5 V42 a16 16 0 0 1 -16 16 H32 a16 16 0 0 1 -12 -5.500 L8.500 40 a4.200 4.200 0 0 1 6 -5.500 L16.500 36.500 Z"),
 'emotes': man(33, 11, "M33 22 L31 37", "M12 14 L20 25 L33 23 L44 28 L53 17", "M31 37 L43 43 L41 57", "M31 37 L20 44 L25 57"),
 # emotes por tipo
 'danca': p("M23 48 V14 L50 9 V43", 6) + dot(17, 49, 8) + dot(44, 44, 8),
 'gesto': man(28, 14, "M14 42 L18 29 H38 L48 12", "M28 30 V41 M28 41 L22 57 M28 41 L35 57") + p("M53 20 L56 24 M42 6 L39 3", 4),
 'pose': man(32, 11, "M32 25 L17 31 L27 40 M32 25 L47 31 L37 40", "M32 26 V40 M32 40 L22 57 M32 40 L42 57"),
 'reacao': ring(32, 32, 23, 5) + p("M22 24 L28 28 M42 24 L36 28", 5) + dot(32, 42, 7),
 # veículo
 'acelerar': p("M14 35 L32 17 L50 35 M14 53 L32 35 L50 53", 8),
 'frear': p("M14 11 L32 29 L50 11 M14 29 L32 47 L50 29", 8),
 'freio_mao': ring(32, 32, 15, 5) + p("M28 40 V24 H33 a4.800 4.800 0 0 1 0 9.600 H28", 5) + p("M12 14 a26 26 0 0 0 0 36 M52 14 a26 26 0 0 1 0 36", 5),
 'ejetar': p("M32 26 V7 M22 16 L32 6 L42 16", 7) + p("M19 27 L23 46 H42 V57 M23 46 V57", 7),
 'sair': p("M35 10 H12 V54 H35") + p("M26 32 H54 M44 21 L55 32 L44 43"),
 'entrar': p("M29 10 H52 V54 H29") + p("M9 32 H37 M27 21 L38 32 L27 43"),
 'esquerda': p("M50 32 H14 M28 16 L12 32 L28 48", 8),
 'direita': p("M14 32 H50 M36 16 L52 32 L36 48", 8),
 'subir': p("M32 54 V14 M16 28 L32 12 L48 28", 8),
 'descer': p("M32 10 V50 M16 36 L32 52 L48 36", 8),
 'desvirar': p("M10 30 a22 22 0 0 1 39 -11", 6) + p("M51 7 V20 H38", 6) + '<g transform="translate(9 26) scale(.72)">' + f(CAR) + dot(20, 47, 8) + dot(44, 47, 8) + '</g>',
 'camera': p("M8 20 H20 L25 12 H39 L44 20 H56 V52 H8 Z") + ring(32, 35, 9, 6),
 'pausa': p("M22 13 V51 M42 13 V51", 10),
 'reiniciar': p("M50 20 A21 21 0 1 0 53 34", 7) + p("M52 7 V21 H38", 7),
 'carro': fs("M7 45 V35 L16 31.500 L22 19 H43 L50 31 L57 35 V45 Z M25 24 L21.500 31 H31 V24 Z M35 24 V31 H44 L40.500 24 Z") + dot(20, 46, 7.5) + dot(45, 46, 7.5),
 # arquivos e edição
 'editar': p("M13 51 L16 39 L42 13 L51 22 L25 48 Z", 5.5) + p("M36 19 L45 28", 5),
 'copiar': p("M22 22 H52 V54 H22 Z", 5.5) + p("M12 42 V10 H42", 5.5),
 'lixeira': p("M10 18 H54 M24 17 V9 H40 V17 M16 19 L19 55 H45 L48 19 M27 28 V46 M37 28 V46", 5.5),
 'mapa': p("M8 16 L24 9 L40 16 L56 9 V48 L40 55 L24 48 L8 55 Z M24 9 V48 M40 16 V55", 5),
 'pintura': f("M12 9 H46 V24 H12 Z") + p("M47 16 H55 V32 H32 V40", 5) + p("M32 43 V56", 9),
 'maior': ring(27, 27, 17) + p("M40 40 L55 55 M27 19 V35 M19 27 H35", 6),
 'menor': ring(27, 27, 17) + p("M40 40 L55 55 M19 27 H35", 6),
 # peças
 'motor': p("M14 24 H40 L48 32 H55 V48 H46 L42 54 H20 L14 48 Z M21 24 V13 H36 V24 M8 30 V44", 5.5),
 'turbo': p("M32 32 a5 5 0 0 1 6 5 a10 10 0 0 1 -18 3 a17 17 0 0 1 17 -25 H56 V28 H46 a20 20 0 1 1 -34 3", 5.5),
 'pneus': ring(32, 32, 23, 8) + ring(32, 32, 9, 5) + p("M32 9 V23 M32 41 V55 M9 32 H23 M41 32 H55", 3.5),
 'suspensao': p("M18 9 H46 M18 55 H46 M20 17 L44 22 L20 29 L44 35 L20 42 L44 48", 5.5),
 'freios': ring(30, 32, 21, 6) + dot(30, 32, 6) + p("M52 17 A27 27 0 0 1 52 47", 9),
 'parachoque': p("M8 24 H56 V40 L50 46 H14 L8 40 Z M20 46 V53 M44 46 V53 M18 33 H46", 5.5),
 'aerofolio': p("M8 12 V30 M56 12 V30", 7) + p("M8 19 H56 M8 25 H56", 6) + p("M23 26 L26 45 M41 26 L38 45", 5.5) + p("M9 54 C18 45 46 45 55 54", 6),
 'blindagem': f'<path d="M32 7 L53 15 V31 C53 44 44 53 32 58 C20 53 11 44 11 31 V15 Z" stroke-width="6"/>' + fs("M32 15 V49 C24 45 19 39 19 31 V20 Z"),
 'gaiola': p("M10 54 V30 L20 12 H44 L54 30 V54 M10 30 H54 M20 12 L44 54 M44 12 L20 54", 5),
 # configurações e aparência
 'grafico': p("M8 12 H56 V44 H8 Z M22 55 H42 M32 45 V54"),
 'som': f("M9 25 H19 L32 13 V51 L19 39 H9 Z") + p("M42 23 a13 13 0 0 1 0 18 M49 15 a24 24 0 0 1 0 34", 5.5),
 'controle': p("M20 18 H44 a13 13 0 0 1 12 14 L58 45 a6 6 0 0 1 -11 4 L42 42 H22 L17 49 a6 6 0 0 1 -11 -4 L8 32 a13 13 0 0 1 12 -14 Z M21 25 V35 M16 30 H26", 5) + dot(43, 30, 4),
 'pele': fs("M32 7 a14 17 0 0 1 14 17 v6 a14 14 0 0 1 -8 13 v4 l16 7 v5 H10 v-5 l16 -7 v-4 a14 14 0 0 1 -8 -13 v-6 a14 17 0 0 1 14 -17 Z"),
 'cabelo': fs("M12 35 C9 15 20 7 33 7 C47 7 55 17 52 35 L47 35 C47 28 44 24 40 21 C35 26 25 28 18 26 C17 29 17 32 17 35 Z") + p("M17 36 C17 48 24 55 32 55 C40 55 47 48 47 36", 5.5),
 'chapeu': f("M18 38 C18 22 22 15 32 15 C42 15 46 22 46 38 Z") + p("M7 43 C20 49 44 49 57 43", 7),
 'rosto': ring(18, 33, 10, 5.5) + ring(46, 33, 10, 5.5) + p("M28 32 C30 29 34 29 36 32 M8 30 L6 24 M56 30 L58 24", 5),
 'camisa': fs("M22 9 C25 16 39 16 42 9 L58 19 L52 31 L46 28 V56 H18 V28 L12 31 L6 19 Z"),
 'calca': fs("M18 8 H46 L51 57 H37 L32 27 L27 57 H13 Z"),
 'calcado': fs("M9 20 L23 17 C26 27 34 32 47 34 C54 35 57 39 57 45 H9 Z M9 49 H57 V55 H9 Z"),
 'corpo': man(24, 13, "M12 37 L16 26 H32 L36 37", "M24 27 V40 M24 40 L18 56 M24 40 L30 56") + p("M50 11 V54 M44 17 L50 10 L56 17 M44 48 L50 55 L56 48", 5),
 'recorde': p("M19 9 H45 V25 a13 13 0 0 1 -26 0 Z M19 14 H9 c0 10 4 14 11 15 M45 14 H55 c0 10 -4 14 -11 15 M32 39 V50 M20 54 H44", 5.5),
}
for n, body in I.items():
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 64 64" fill="none" stroke="#fff" '
           f'stroke-width="6" stroke-linecap="round" stroke-linejoin="round">{body}</svg>\n')
    open(os.path.join(out, n + '.svg'), 'w').write(svg)
print(len(I))
