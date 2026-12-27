class_name Atos
extends RefCounted
## O golpe final de cada arma nas cenas de finalização. LISTA: arma -> [normal, variação], cada uma "ato|peça|quantidade|fundo".
## Fundos: 0 velocidade, 1 noite, 2 fogo, 3 mar, 4 tempestade, 5 poente, 6 tinta, 7 luz, 8 aurora, 9 vazio.
## Cada ato recebe o instante em que começa e devolve o instante em que acaba.

const LISTA := {
	"punho": ["ceu||1|5", "buraco||0|9"], "bastao-de-madeira": ["giro||0|5", "brotar|bambu|9|8"], "tanto": ["iai||3|6", "iai|brasa|5|2"], "bokken": ["queda|arma|1|0", "clones||3|9"],
	"maca-de-madeira": ["longe||0|5", "estatua|gongo|1|7"], "frigideira": ["queda|arma|2|5", "estatua||0|7"], "pa": ["afundar||0|5", "afundar|lapide|0|9"], "tenaz-de-ferreiro": ["ergue||1|2", "estatua|brasa|1|2"],
	"remo": ["longe||1|3", "onda|navio|1|3"], "vassoura": ["giro||1|5", "giro|alma|10|1"], "sombrinha-wagasa": ["giro|arma|4|6", "raio||2|4"], "machadinha": ["volta||1|5", "gelo||6|8"],
	"porrete": ["queda|arma|3|5", "gigante|tambor|4|2"], "tijolos": ["palmas|arma|2|0", "brotar|cristal|7|9"], "paves-de-madeira": ["atropela||0|0", "bandeira||1|5"], "cesto-de-couro": ["giro|eu|0|0", "espelho||5|7"],
	"espada-de-ferro": ["mergulho||0|5", "bandeira||6|7"], "adaga-gemea": ["iai||2|9", "dragao|vibora|1|8"], "lanca": ["ergue||0|5", "giro|nuvem|8|7"], "machado-de-lenhador": ["queda|tora|2|5", "petalas|folha|0|5"],
	"martelo": ["afundar|prego|3|0", "fogo|metal|0|2"], "nunchaku": ["rajada||12|0", "dragao||1|8"], "tonfas": ["ceu||2|0", "feixe|talisma|6|7"], "florete": ["rajada|ponta|14|6", "petalas|rosa|1|5"],
	"foice-de-mao": ["ergue||2|5", "lua||1|1"], "clava-com-pregos": ["longe||2|4", "brotar|costela|8|9"], "chicote": ["ergue|corda|1|5", "tentaculos|cipo|6|8"], "escudo-redondo": ["volta||3|0", "planetas|sol|1|2"],
	"cutelo": ["iai||4|0", "iai|brasa|9|2"], "bastao-triplo": ["rajada||10|5", "ceu||0|1"], "katana": ["iai|bainha|14|6", "petalas|cerejeira|2|8"], "alabarda": ["longe|corte|0|5", "queda|bandeira|1|7"],
	"mangual": ["giro|arma|3|0", "queda|magma|3|2"], "cimitarra": ["iai||6|5", "giro|areia|12|5"], "garras": ["ceu|garra|3|4", "clones|lobo|7|1"], "corrente": ["ergue|corda|3|0", "tentaculos|mao|7|8"],
	"marreta": ["afundar|racha|1|5", "gelo||9|7"], "leques-de-ferro": ["giro||2|5", "asas|pavao|9|8"], "montante": ["mergulho||1|7", "gelo|neve|7|8"], "tridente": ["ergue||3|3", "bando|bolha|22|3"],
	"chakram": ["volta||2|5", "afundar|poca|0|8"], "manoplas-de-cavaleiro": ["ceu||3|0", "feixe|luz|0|7"], "lamina-flamejante": ["fogo||0|2", "dragao|fogo|1|2"], "machado-glacial": ["gelo||7|8", "estatua|aurora|0|8"],
	"manoplas-trovao": ["raio|punho|2|4", "planetas|plasma|1|1"], "foice-sombria": ["ceifa||1|9", "bando|passaro|14|5"], "arco-lamina": ["laminas||10|5", "bando|brilho|26|1"], "martelo-gravitacional": ["queda|arma|4|1", "buraco||1|1"],
	"lanca-de-vento": ["giro|nuvem|12|7", "ave|nuvem|0|7"], "kusarigama": ["ergue|corda|4|9", "ceifa|fumaca|3|5"], "lanca-de-justa": ["atropela||1|5", "espelho|diamante|7|8"], "machado-runico": ["feixe|runa|5|8", "laminas|talisma|9|1"],
	"excalibra": ["julgamento||0|7", "queda|coroa|1|5"], "dragao-duplo": ["dragao||2|2", "planetas|yin|2|6"], "punhos-de-magma": ["fogo|vulcao|1|2", "estatua|vidro|1|2"], "lanca-relampago": ["raio|crava|4|4", "raio|negro|8|9"],
	"foice-da-mare": ["onda||0|3", "bando|peixe|20|3"], "machado-berserker": ["mergulho|urro|2|2", "gigante|vapor|0|5"], "leque-lunar": ["lua||2|1", "lua|sangue|3|9"], "relogio-espada": ["relogio||10|6", "petalas|areia|3|5"],
	"presa-do-fenix": ["ave|fogo|1|2", "asas|branca|0|7"], "quebra-mundos": ["brotar|coluna|3|5", "planetas|nucleo|6|8"], "katana-do-vazio": ["fenda||0|9", "buraco|branco|2|7"], "garras-do-kitsune": ["raposa|cauda|9|2", "raposa||0|1"],
	"ancora-colossal": ["queda|arma|5|3", "onda|navio|2|8"], "naginata-do-dragao": ["dragao|sobe|1|4", "fogo|dragao|2|2"], "lamina-do-arcanjo": ["laminas|luz|14|7", "asas|negra|0|9"], "cajado-do-rei-macaco": ["queda|arma|6|5", "clones|nuvem|9|7"],
	"machado-do-trovao": ["raio|eu|5|4", "raio|punho|10|2"], "tridente-do-oceano": ["fogo|geiser|3|3", "tentaculos|tentaculo|7|3"], "espada-constelacao": ["estrelas||9|1", "buraco|nebulosa|3|1"], "lanca-solar": ["planetas|sol|2|2", "lua|eclipse|4|5"],
	"foices-da-aurora": ["lua|dupla|2|8", "feixe|aurora|0|8"], "lamina-amaldicoada": ["afundar|selo|2|9", "bando|alma|16|1"], "devora-galaxias": ["planetas||8|1", "feixe|quasar|1|1"], "o-primeiro-punho": ["universo||0|1", "universo|ouro|1|9"]}
var S: Cena

func _o(v: Vector3) -> Vector3: return Cena.P0 + v
func _faisca(v: Vector3, c: Color, n := 12, vel := 16.0, tam := 0.7, vida := 0.7, g := 26.0) -> void: S.L.fx.faiscas(_o(v), c, n, vel, tam, vida, g)
func _anel(x: float, z: float, r: float, c: Color, vida := 0.5) -> void: S.L.fx.anel(Cena.P0.x + x, z, r, c, vida)
func _pilar(x: float, z: float, r: float, h: float, c: Color, vida := 0.6) -> void: S.L.fx.pilar(Cena.P0.x + x, z, r, h, c, vida)
func _boom(q: float, x := 3.0, z := 0.0, r := 16.0) -> void:
	S.em(q, func(): _anel(x, z, r, S.c); _anel(x, z, r * 0.6, Color.WHITE, 0.35); _faisca(Vector3(x, 0.6, z), Color("d9bd88"), 26, 26, 1.1, 0.9); _faisca(Vector3(x, 1.5, z), S.c, 20, 24, 0.8, 0.8); S.L.fx.clarao(_o(Vector3(x, 2, z)), S.c, 12, 0.35); S.treme(1.1))
## O último golpe: quem ataca acerta de verdade e o quadro de impacto vem junto.
func _bate(q: float, g: String, som := "impacto") -> void: S.golpe(q, g, true, false); S.impacto(q, som)
func _dir(de: Vector3, para: Vector3) -> Basis: var v := para - de; return Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT, true) if v.length() > 0.001 else Basis.IDENTITY


# ---------- lançar ----------
func _ceu(i: float, p: String, n: int) -> float:  # gancho que leva ao céu
	S.plano(i, 0.5, Vector3(1.0, 1.0, 6.5), Vector3(0.4, 0.8, 5.6), "M", 52, 46, -0.12); S.anda(i, 0.25, Vector3(0.4, 0, 0)); _bate(i + 0.34, "upper")
	S.leva(i + 0.47, 0.8, Vector3(3, 27, 0), 0.5, 0, Vector3(3, 2, 15)); S.em(i + 0.47, func(): _pilar(3, 0, 3, 50, S.c, 0.8); _anel(3, 0, 14, S.c); S.linhas = 0.8)
	S.plano(i + 0.47, 0.8, Vector3(2.0, 1.0, 5.0), Vector3(1, 14, 14), "V", 60, 50, 0.2)
	for k in maxi(1, n): var q := i + 1.15 + k * 0.16; S.some(q, Vector3.ZERO); S.em(q + 0.1, func(): var g := k * 2.4; S.pa = S.pv + Vector3(sin(g) * 2.8, 0.5 - 3.4, cos(g) * 2.8); S.olha()); S.golpe(q + 0.13, "slR" if k % 2 else "hook")
	var f := i + 1.3 + maxi(1, n) * 0.16; S.plano(i + 1.15, f - i, Vector3(-2, 30, 9), Vector3(4, 25, 8), "V", 52, 44, -0.15)
	if n == 0: # some como uma estrela no céu
		S.leva(f, 0.5, Vector3(12, 36, -20), 1.6, 0, Vector3(9, 0, 9)); S.em(f + 0.45, func(): S.v.no.visible = false; S.L.fx.estrela(_o(S.pv), Color.WHITE, 12, 0.5); Som.toca("ganhou")); S.plano(f, 0.9, Vector3(-6, 10, 18), Vector3(-6, 9, 18), Vector3(12, 32, -20), 50, 40); return f + 1.05
	S.some(f, Vector3(3, 27, 0)); S.golpe(f + 0.22, "chop", true); S.leva(f + 0.24, 0.24, Vector3(3, 1.0, 0), 1.8); S.plano(f + 0.24, 0.8, Vector3(-4, 1.2, 9), Vector3(-5, 1.6, 10), Vector3(3, 3, 0), 56, 50, 0.1)
	if p == "garra": for k in 3: S.em(f + 0.46, func(): S.L.fx.corte(_o(Vector3(3, 3 + k * 1.2, 0)), PI, 12, S.c if k % 2 else Color.WHITE, 0.6, 1, 0.45))
	S.impacto(f + 0.48); _boom(f + 0.5); S.em(f + 0.5, func(): S.solta(Vector3(3, 14, 2))); return f + 1.3


func _longe(i: float, p: String, n: int) -> float:  # rebatida
	S.plano(i, 0.55, Vector3(-6.5, 3.5, 3.5), Vector3(-6.0, 3.2, 2.6), Vector3(1, 3.2, 0), 48, 40, 0.1); S.em(i, func(): S.fixa_a = "carga"); S.anda(i + 0.3, 0.2, Vector3(0.3, 0, 0)); _bate(i + 0.52, "slR")
	if p == "corte": for k in 3: S.em(i + 0.6 + k * 0.05, func(): S.L.fx.corte(_o(Vector3(2.5, 3.2, 0)), PI / 2, 14 + k * 3, Color.WHITE if k == 1 else S.c, k * 0.3 - 0.3, 1, 0.4))
	S.em(i + 0.65, func(): S.linhas = 1.0; Som.toca("dash")); S.leva(i + 0.65, 0.45, Vector3(9, 6, 14), 1.0, 1.5, Vector3(14, 3, 9)); S.plano(i + 0.65, 0.45, Vector3(9.5, 5.0, 19), Vector3(10, 5.5, 20), "V", 60, 70, 0.3)
	S.em(i + 1.1, func(): S.linhas = 0.0; S.clarao = 0.5); S.plano(i + 1.1, 1.0, Vector3(-9, 2.0, 5), Vector3(-9.5, 2.4, 6), Vector3(8, 8, -4), 46, 42)
	S.leva(i + 1.1, 0.7, Vector3(26, 13 + n * 2, -14), 0.8, 7, Vector3(16, 0, 9)); S.em(i + 1.78, func(): S.v.no.visible = false; S.L.fx.estrela(_o(S.pv), Color.WHITE, 9, 0.45); Som.toca("ganhou")); return i + 2.2


func _giro(i: float, p: String, n: int) -> float:  # tufão
	var f := i + 1.5; S.plano(i, 1.5, Vector3(-2, 1.2, 12), Vector3(5, 5.0, 13.5), Vector3(2, 5.5, 0), 56, 50, 0.12); S.em(i, func(): S.fixa_a = "giro"; Som.toca("vento"); S.linhas = 0.3)
	if p == "eu": S.anda(i, 0.3, Vector3(3, 0, 0))
	S.faz(i, 1.4, func(k: float): S.rot_a.y = k * 40)
	S.leva(i + 0.15, 1.25, Vector3(3, 10, 0), 0.8, 0, Vector3(0, 17, 0)); var cor := Color("e8cf98") if p == "areia" else (Color("f4fbff") if p == "nuvem" else S.c)
	for k in 13:
		var h := k / 12.0; var m := S.de_luz(S.peca("chao"), cor if k % 3 else Color.WHITE, 0.8, 0.45, 5 if p in ["areia", "nuvem"] else 2)
		S.faz(i + h * 0.25, f - i - h * 0.25, func(u: float): var r := (1.6 + h * 5.0) * minf(1, u * 4); m.position = Vector3(3 + sin(u * 9 + h * 4) * h * 1.2, 0.3 + h * 12, cos(u * 8 + h * 4) * h * 1.0); m.rotation = Vector3(sin(u * 11 + k) * 0.12, u * 20, 0); m.scale = Vector3.ONE * r; (m.material_override as ShaderMaterial).set_shader_parameter("k", 0.25)); S.tira(f, m)
	for k in n:
		var m := S.copia_arma() if p == "arma" else S.peca("bola" if p in ["areia", "nuvem"] else ("alma" if p == "alma" else "cone")); if p != "arma": S.de_luz(m, cor, 0.85, 0.3)
		S.faz(i + 0.1, f - i - 0.1, func(u: float): var g := k * TAU / n + u * 15; var h := fposmod(k * 0.37 + u * 0.6, 1.0); var r := 3.2 + h * 3.4; m.position = Vector3(3 + cos(g) * r, 1 + h * 11, sin(g) * r); m.rotation = Vector3(0, -g + PI, sin(u * 20) * 0.4); m.scale = Vector3.ONE * minf(1, u * 6) * (4.0 if p == "arma" else 0.8)); S.tira(f, m)
	for k in 5: S.em(i + 0.3 + k * 0.22, func(): S.acerto(); S.L.fx.corte(_o(S.pv), k * 1.4, 7, S.c, k * 0.5))
	S.some(f - 0.22, Vector3(3, 12.5, 0)); S.plano(f - 0.2, 0.5, Vector3(-3, 9, 8), Vector3(-2, 9.5, 7), "V", 52, 44, -0.2); S.em(f - 0.1, func(): S.rot_a.y = 0.0); _bate(f + 0.05, "chop"); S.leva(f + 0.2, 0.2, Vector3(4, 1, 0), 1.6); _boom(f + 0.4, 4); S.em(f + 0.4, func(): S.solta(Vector3(5, 12, 3)); Som.toca("explosao")); S.plano(f + 0.22, 0.8, Vector3(-3, 1.4, 11), Vector3(-4, 2, 12), Vector3(3, 3, 0), 54, 50); return f + 1.1


func _ergue(i: float, p: String, n: int) -> float:  # fisga, ergue e crava no chão
	S.plano(i, 0.9, Vector3(0, 2.0, 8.5), Vector3(-1.5, 1.4, 8.0), Vector3(-0.5, 5.0, 0), 50, 52, -0.1); S.golpe(i + 0.22, "thr")
	if p == "corda": S.em(i + 0.2, func(): var m := S.de_luz(S.peca("tubo"), S.c, 0.9, 0.3); S.faz(i + 0.2, 1.5, func(_u: float): var de := S.pa + Vector3(0.4, 4.0, 0); var at := S.pv + (Vector3(0, 3.2, 0) if S.modo == "pe" else Vector3.ZERO); var w := at - de; m.transform = Transform3D(Basis(Quaternion(Vector3.UP, w.normalized())) * Basis.from_scale(Vector3(0.07, w.length(), 0.07)), (de + at) * 0.5)); S.tira(i + 1.7, m))
	S.em(i + 0.4, func(): S.a.corpo.atacar("upper", 0.9, 0.25); Som.toca("vento"))
	S.leva(i + 0.45, 0.35, Vector3(-2.5, 10.5, 0), 0.6, 0, Vector3(0, 0, 4))
	for k in n: # voltas por cima da cabeça
		var q := i + 0.8 + k * 0.2; S.faz(q, 0.2, func(u: float): S.pendura(Vector3(0, 12, 0)); var g := (k + u) * TAU; S.pv = Vector3(-3 + sin(g) * 5.5, 9.0, cos(g) * 5.5)); S.em(q, func(): Som.toca("vento"))
	var f := i + 0.95 + n * 0.2; S.plano(f - 0.1, 0.5, Vector3(-8, 6, 9), Vector3(-6, 2, 9), "M", 54, 48, 0.15); S.em(f - 0.05, func(): S.a.corpo.atacar("chop", 0.7, 0.2)); S.leva(f, 0.2, Vector3(4, 0.9, 0), 1.8, 3); S.impacto(f + 0.2); _boom(f + 0.22, 4); S.em(f + 0.22, func(): S.solta(Vector3(4, 17, 1), Vector3(0, 0, -6)); Som.toca("explosao"))
	S.plano(f + 0.33, 0.7, Vector3(7, 1.2, 9), Vector3(8, 1.6, 10), Vector3(2, 3, 0), 52, 48, -0.08); return f + 1.05


# ---------- cortes ----------
func _iai(i: float, p: String, n: int) -> float:  # passa, silêncio, e os cortes explodem
	S.em(i, func(): S.marcas(4.5); S.fixa_a = "contra"; S.clipe_v = "Reacao_Tontura"); S.plano(i, 0.5, Vector3(3.4, 2.2, 2.6), Vector3(3.0, 2.0, 2.2), "A", 38, 30, 0.1); S.em(i + 0.1, func(): Som.toca("tique"))
	var q := i + 0.55; S.plano(q, 0.4, Vector3(0, 3.4, 13), Vector3(0, 3.4, 12), Vector3(0, 3.2, 0), 46, 44); S.em(q, func(): S._silhueta(Color.WHITE, Color("120a14")); S.vulto(); S.a.corpo.atacar("slR", 0.6, 0.05); Som.toca("corte"); Som.toca("dash"); S.L.fx.linha(_o(Vector3(-6, 3.2, 0)), PI / 2, 16, Color("120a14"), 0.3, 0.35)); S.anda(q, 0.09, Vector3(8.5, 0, 0)); S.em(q + 0.16, func(): S._volta_cor(); S._pinta())
	S.em(q + 0.3, func(): S.fixa_a = ""; S.a.corpo.golpe = ""; S.clipe_a = "Gesto_Reverencia" if p == "bainha" else ""; S.ritmo_a = 1.4; S.clipe_v = "Hit_Head"; S.ritmo_v = 0.0); S.plano(q + 0.3, 0.55, Vector3(12.5, 3.0, 3.4), Vector3(12.0, 3.0, 2.8), Vector3(7.0, 3.6, -0.4), 40, 34, -0.06); S.em(q + 0.75, func(): Som.toca("parry", 0.6))
	var f := q + 0.9; S.plano(f, 1.0, Vector3(1.0, 3.6, 7.5), Vector3(2.0, 3.4, 9.5), Vector3(4.5, 3.2, 0), 46, 50, 0.1)
	for k in n: S.em(f + k * 0.42 / n, func(): S.L.fx.corte(_o(Vector3(4.5, randf_range(2.2, 4.6), 0)), randf() * TAU, 9.5, Color.WHITE if k % 2 else S.c, randf_range(-1.4, 1.4), 1.0 if k % 2 else -1.0, 0.4); S.acerto())
	S.impacto(f + 0.48, "impacto", S.c.lerp(Color.WHITE, 0.6)); S.em(f + 0.5, func(): S.solta(Vector3(-4, 15, 5), Vector3(4, 0, 6)); _faisca(Vector3(4.5, 3.2, 0), S.c, 40, 30, 0.9, 0.9)); if p == "brasa": S.em(f + 0.5, func(): _pilar(4.5, 0, 3, 30, S.c, 0.8); Som.toca("fogo"); S.tinge(S.v, Color("2a1a18"), 0.75); _faisca(Vector3(4.5, 1, 0), Color("ffb050"), 40, 12, 0.6, 1.4, -9))
	return f + 1.25


func _mergulho(i: float, p: String, n: int) -> float:  # salto e corte de cima a baixo
	S.plano(i, 0.45, Vector3(3.0, 1.0, 3.5), Vector3(2.4, 0.8, 3.0), "A", 50, 44, 0.12)
	if p == "urro": S.em(i, func(): S.fixa_a = "carga"; S.linhas = 1.0; Som.toca("explosao", 0.7); _anel(-3, 0, 14, S.c); S.treme(0.9); S.tinge(S.a, S.c, 0.35))
	else: S.em(i, func(): S.fixa_a = "contra")
	S.em(i + 0.45, func(): S.fixa_a = "salto"; S.vulto(); Som.toca("dash"); _anel(-3, 0, 8, S.c)); S.anda(i + 0.45, 0.55, Vector3(-1.0, 17, 0), 0.5); S.plano(i + 0.45, 0.6, Vector3(6, 1.2, 5), Vector3(5.5, 1.0, 4.4), "A", 56, 44, -0.1, true)
	var m := S.copia_arma() if n else null; if m: S.de_luz(m, S.c, 0.7, 0.5); S.faz(i + 0.6, 0.75, func(k: float): m.position = S.pa + Vector3(0.6, 4.5, 0); m.rotation = Vector3(-PI / 2 + smoothstep(0.55, 0.95, k) * 2.6, PI / 2, 0); m.scale = Vector3.ONE * (4 + 7 * minf(1, k * 3))); S.tira(i + 1.4, m)
	var f := i + 1.25; S.plano(i + 1.05, 0.35, Vector3(10, 2.2, 5), Vector3(9, 2.0, 5), "M", 56, 50, 0.16); S.em(i + 1.0, func(): S.fixa_a = ""; S.a.corpo.atacar("chop", 0.7, 0.24)); S.anda(i + 1.05, 0.2, Vector3(0.6, 0, 0), 1.8); S.impacto(f); _boom(f + 0.02)
	S.em(f + 0.02, func(): S.L.fx.corte(_o(Vector3(1, 3, 0)), PI / 2, 15, Color.WHITE, PI / 2, 1, 0.4); S.solta(Vector3(9, 13, 0), Vector3(0, 0, -7)); Som.toca("explosao"))
	for k in 9: S.em(f + 0.04 + k * 0.035, func(): var x := 3.0 + k * 2.6; _pilar(x, 0, 1.3, 14 + k, S.c, 0.5); _faisca(Vector3(x, 0.4, 0), Color("cbb58c"), 5, 16, 1.0, 0.7))
	S.plano(f + 0.14, 0.9, Vector3(-6, 3.4, 5), Vector3(-7, 4.4, 6.5), Vector3(5, 2.6, 0), 52, 50, -0.06); return f + 1.05


func _rajada(i: float, p: String, n: int) -> float:  # golpes demais para contar
	S.em(i, func(): S.linhas = 0.9); S.anda(i, 0.12, Vector3(0.2, 0, 0)); var g := ["slR", "slL", "jabR", "jabL"] if p == "" else ["thr"]
	for k in n:
		var q := i + 0.18 + k * 0.075; S.em(q - 0.05, func(): S.a.corpo.atacar(g[k % g.size()], 0.16, 0.05)); S.em(q, func(): S.acerto(); S.pv.x = 3.0; if p == "": S.L.fx.corte(_o(Vector3(2, 3.3, 0)), PI / 2, 7, S.c, randf_range(-1.3, 1.3), 1 if k % 2 else -1) else: S.L.fx.linha(_o(Vector3(0.5, 3.3 + randf_range(-0.8, 0.8), randf_range(-0.8, 0.8))), PI / 2, 9, S.c if k % 2 else Color.WHITE, 0.3, 0.2))
		if k % 3 == 1 and k < n - 1: S.em(q, func(): var h := k * 1.3; S.pa = Vector3(3 - cos(h) * 2.8, 0, sin(h) * 2.8); S.olha(); S.vulto(0.2))
	S.plano(i, n * 0.0375, Vector3(-2.5, 3.2, 6), Vector3(0, 3.0, 6.5), Vector3(2.5, 3.4, 0), 46, 40, 0.1); S.plano(i + 0.1 + n * 0.04, n * 0.04, Vector3(5.5, 5.4, 5.0), Vector3(6.0, 2.0, 5.0), Vector3(2.5, 3.2, 0), 50, 42, -0.12)
	var f := i + 0.42 + n * 0.075; S.em(f - 0.22, func(): S.pa = Vector3(0.0, 0, 0); S.olha(); S.fixa_a = "contra"; S.linhas = 0.0); S.plano(f - 0.2, 0.2, Vector3(3.2, 3.0, 2.5), Vector3(3.0, 3.0, 2.2), "A", 34, 30); _bate(f + 0.05, "thr" if p != "" else "hook"); S.em(f + 0.07, func(): S.solta(Vector3(26, 13, 0), Vector3(0, 0, -9)); S.L.fx.linha(_o(Vector3(0, 3.3, 0)), PI / 2, 30, S.c, 1.4, 0.5); _faisca(S.pv, S.c, 34, 30, 0.8))
	S.plano(f + 0.18, 0.9, Vector3(-5.5, 2.4, 3.0), Vector3(-6, 2.6, 4.0), Vector3(3.5, 3.4, 0), 48, 42, 0.06); if p != "": S.em(f + 0.5, func(): S.clipe_a = "Gesto_Reverencia"; S.ritmo_a = 1.8)
	return f + 1.1


func _ceifa(i: float, p: String, n: int) -> float:  # some no escuro e aparece atrás
	S.plano(i, 0.5, Vector3(-1, 4, 7), Vector3(-1, 4, 6.4), "A", 46, 42); S.em(i + 0.12, func(): _faisca(Vector3(-3, 3, 0), S.c, 40, 9, 1.6, 0.9, -2); S.L.fx.clarao(_o(Vector3(-3, 3, 0)), S.c, 10, 0.5); S.a.no.visible = false; Som.toca("dash"))
	S.em(i + 0.5, func(): S.clipe_v = "Reacao_Tontura"); S.plano(i + 0.45, 0.9, Vector3(-1.8, 4.0, 3.0), Vector3(-1.2, 4.0, 2.6), Vector3(4.0, 4.3, 0.5), 46, 38, 0.05)
	S.em(i + 0.75, func(): S.pa = Vector3(5.6, 0, 1.3); S.a.no.visible = true; S.ya = -PI / 2 - 0.35; S.fixa_a = "carga"; S.tinge(S.a, Color("0b0710"), 0.95); Som.toca("tensao", 0.7); for z in [-0.17, 0.17]: S.L.fx.novo(Efeitos.F.placa, Color("ff3b30"), 0.6, func(m: Node3D, _k, _s): m.position = _o(Vector3(5.12, 4.75, 1.15 + z * S.a.tam)); m.scale = Vector3.ONE * 0.22, 8))
	var f := i + 1.45; S.plano(f - 0.12, 0.4, Vector3(3, 3.2, 11), Vector3(3, 3.2, 10), Vector3(3.5, 3.2, 0), 48, 46, 0.12); S.em(f - 0.14, func(): S.fixa_a = ""; S.a.corpo.atacar("slR", 0.6, 0.14)); S.impacto(f, "corte", S.c); S.em(f - 0.06, func(): S.ya = -PI / 2; S.pa.z = 0.0); S.anda(f - 0.04, 0.08, Vector3(-3, 0, 0))
	for k in maxi(1, n): S.em(f + 0.02 + k * 0.06, func(): S.L.fx.corte(_o(Vector3(3, 3.2, 0)), -PI / 2 + k, 16 - k * 2, S.c if k else Color.WHITE, k * 0.9 - 0.2, 1, 0.55); S.acerto())
	S.em(f + 0.3, func(): Som.toca("impacto"); S._volta_cor(); S.tinge(S.a, S.c, 0.0); S.solta(Vector3(3, 9, 2), Vector3(0, 5, 0)); _faisca(Vector3(3, 3.2, 0), S.c, 36, 24, 0.9, 0.9)); if p == "fumaca": S.em(f + 0.3, func(): for k in 3: _faisca(Vector3(-3, 1 + k, 0), S.c, 16, 6, 2.2, 1.2, -3))
	S.plano(f + 0.3, 0.9, Vector3(-7.5, 3.0, 3.6), Vector3(-7.0, 3.0, 3.0), Vector3(-1, 3.4, 0), 44, 40, -0.08); return f + 1.2


func _fenda(i: float, _p: String, _n: int) -> float:  # corta a tela ao meio
	S.em(i, func(): S.fixa_a = "contra"); S.plano(i, 0.7, Vector3(2.4, 4.2, 1.8), Vector3(1.9, 4.4, 1.2), "A", 36, 26, 0.06); S.em(i + 0.7, func(): S.a.corpo.atacar("slR", 0.6, 0.06); S.fixa_a = ""; Som.toca("corte"); S.vulto()); S.anda(i + 0.74, 0.07, Vector3(8, 0, 0))
	var f := i + 0.76; S.plano(f, 1.4, Vector3(2, 3.6, 12), Vector3(2, 3.6, 11.4), Vector3(2, 3.4, 0), 48, 46); S.em(f, func(): S.fenda = 0.0; S.ritmo_v = 0.0; S.clipe_v = "Hit_Head"; S.fundo(S.t, 10, Color("08060e")); S.tinge(S.v, Color.WHITE); S.tinge(S.a, S.c)); S.faz(f + 0.05, 0.75, func(k: float): S.fenda = k); S.em(f + 0.35, func(): Som.toca("parry", 0.5))
	S.em(f + 0.95, func(): S.fenda = -1.0); S.impacto(f + 0.95, "quebra", S.c); S.fundo(f + 1.09, 9); S.em(f + 1.0, func(): S._tinta.clear(); S._volta_cor(); Som.toca("impacto"); S.solta(Vector3(-3, 12, 6), Vector3(5, 2, 0)); for k in 5: S.L.fx.corte(_o(Vector3(3, 3.2, 0)), k * 1.2, 14, S.c if k % 2 else Color.WHITE, 0.5, 1, 0.5)); return f + 1.9


func _espelho(i: float, p: String, n: int) -> float:  # cercado de reflexos
	var cor := Color("dff4ff") if p == "diamante" else Color("f4f8fc"); S.plano(i, 1.1, Vector3(-4, 9, 11), Vector3(4, 6, 12), Vector3(3, 3.2, 0), 52, 48, 0.1); var l: Array = []
	for k in n: var g := (k + 0.5) * TAU / n; var m := S.peca("espelho", S.c.lerp(Color.WHITE, 0.3), cor); l.append(m); S.em(i + k * 0.07, func(): Som.toca("gelo", 0.4)); S.faz(i + k * 0.07, 0.18, func(u: float): m.position = Vector3(3 + sin(g) * 6.5, -7 * (1 - u), cos(g) * 6.5); m.rotation = Vector3(0, g + PI, 0); m.scale = Vector3.ONE * maxf(0.01, u))
	for k in n: var q := i + 0.65 + k * 0.1; S.em(q, func(): var g := (k * 2 + 0.5) * TAU / n; S.pa = Vector3(3 + sin(g) * 3, 0, cos(g) * 3); S.olha(); S.a.corpo.atacar("slR" if k % 2 else "slL", 0.2, 0.04); S.vulto(0.4); S.L.fx.corte(_o(Vector3(3, 3.2, 0)), g, 9, S.c if k % 2 else Color.WHITE, randf_range(-1, 1)); S.acerto(); S.pv = Vector3(3, 0, 0))
	var f := i + 0.8 + n * 0.1; S.plano(f - 0.1, 0.3, Vector3(0, 2, 8), Vector3(0.6, 2, 7), Vector3(2.5, 3.4, 0), 50, 44, -0.12); S.em(f - 0.1, func(): S.pa = Vector3(0, 0, 0); S.olha()); _bate(f + 0.08, "upper", "quebra"); S.em(f + 0.1, func():
		Som.toca("impacto"); for m in l: _faisca(m.position + Vector3(0, 3, 0), cor, 14, 22, 1.2, 0.9); m.hide()
		S.solta(Vector3(5, 24, 0), Vector3(3, 6, 0)); _pilar(3, 0, 3, 40, S.c)); S.plano(f + 0.2, 0.9, Vector3(-3, 1.4, 12), Vector3(-4, 2, 13), Vector3(3, 5, 0), 56, 52); return f + 1.15


# ---------- cair em cima, prender, transformar ----------
func _queda(i: float, p: String, n: int) -> float:  # algo enorme cai do céu
	S.em(i, func(): S.fixa_a = "conjura"; S.aura(S.t, 0.5)); S.plano(i, 0.6, Vector3(2.8, 1.2, 3.4), Vector3(2.4, 0.9, 3.0), "A", 50, 46, 0.1); var f := i + 1.25; var m: MeshInstance3D; var e := 12.0; var rot := Vector3(PI / 2, 0, 0); var chao := 0.0
	match p:
		"arma": m = S.copia_arma(); e = 9.0 + n * 1.2; rot = Vector3(PI / 2, PI / 2, 0) if n < 6 else Vector3(0.1, PI / 2, 0); var cx: AABB = m.mesh.get_aabb(); chao = cx.end.z * e if n < 6 else 0.8
		"tora": m = S.peca("tora"); e = 3.0; rot = Vector3(0, 0.3, 0); chao = 2.6
		"bandeira": m = S.peca("lapide", S.c, S.c); m.mesh = _pano(); e = 0.9; rot = Vector3(0, -0.4, 0)
		"magma": m = S.de_luz(S.peca("bola"), S.c, 1.0, 0.0); e = 4.2; rot = Vector3.ZERO; chao = 3.0
		"coroa": m = S.peca("coroa", Color("e0b850"), Color("d03a3a")); e = 2.0; rot = Vector3.ZERO; chao = 0.6
	S.em(i + 0.6, func(): S.clipe_v = "Reacao_Tontura"; Som.toca("tensao", 0.8)); S.plano(i + 0.6, 0.5, Vector3(1.5, 0.8, 5.5), Vector3(1.2, 0.8, 5.0), Vector3(3, 9, 0), 62, 58, -0.12); S.plano(f - 0.15, 0.4, Vector3(-7, 5, 13), Vector3(-6, 3, 12), Vector3(2.5, 4, 0), 56, 50, 0.1)
	S.faz(i + 0.55, f - i - 0.55, func(k: float): m.position = Vector3(3, chao + 34 * (1 - k * k), 0); m.rotation = rot + Vector3(0, k * 3 if p in ["magma", "coroa"] else 0.0, 0); m.scale = Vector3.ONE * e); S.faz(i + 0.5, f - i - 0.5, func(k: float): S.L.fx.novo(Efeitos.F.chao, Color("180a10"), 0.05, func(w: Node3D, _k, _s): w.position = _o(Vector3(3, 0.08, 0)); w.scale = Vector3.ONE * (1 + k * 5), 8, 0.9, 0.0))
	S.em(f - 0.12, func(): S.fixa_a = ""; S.a.corpo.atacar("chop", 0.6, 0.12)); S.impacto(f); _boom(f + 0.02, 3, 0, 22); S.em(f + 0.02, func(): Som.toca("explosao"); S.solta(Vector3(7, 16, 7), Vector3(6, 2, -5)))
	for k in 8: var w := S.peca("pedra"); var g := k * TAU / 8 + 0.3; S.faz(f, 0.7, func(u: float): w.position = Vector3(3 + cos(g) * (2 + u * 9), 0.2 + sin(u * PI) * (3 + k % 3), sin(g) * (2 + u * 9)); w.rotation = Vector3(u * 7, g, u * 5); w.scale = Vector3.ONE * (0.7 + (k % 3) * 0.3) * (1.01 - u * u))
	if p == "magma": S.em(f, func(): m.visible = false; S.tinge(S.v, Color("2a1410"), 0.8); _faisca(Vector3(3, 2, 0), S.c, 40, 26, 1.3, 1.1); Som.toca("fogo"))
	if p == "arma" and n in [2]: S.em(f, func(): Som.toca("gongo"))
	S.plano(f + 0.14, 1.0, Vector3(-5, 2.0, 11), Vector3(-7, 3.4, 14), Vector3(3, 4.0, 0), 54, 50, -0.06); return f + 1.15

func _pano() -> ArrayMesh:
	return Malha.new().torno([Vector2(0.2, 0), Vector2(0.18, 13)], Malha.em(0, 0, 0, -PI / 2), Color("5d3b2a"), 8).caixa(Vector3(4, 6.5, 0.14), Malha.em(2.1, 9, 0), S.c, 0.1).caixa(Vector3(1.8, 1.8, 0.2), Malha.em(2.1, 9.6, 0, 0, 0, PI / 4), Color("fbf1de"), 0.2).torno([Vector2(0.35, 0), Vector2(0, 1.4)], Malha.em(0, 13, 0, -PI / 2), S.d, 6).pronta()


func _palmas(i: float, _p: String, n: int) -> float:  # esmagado dos dois lados
	S.em(i, func(): S.fixa_a = "conjura"); S.plano(i, 0.5, Vector3(3, 2.4, 3.4), Vector3(2.6, 2.4, 3.0), "A", 46, 40, 0.1); var f := i
	for k in n:
		f = i + 0.95 + k * 0.4
		for l in [-1, 1]: var m := S.copia_arma(); S.faz(f - 0.4, 0.4, func(u: float): m.position = Vector3(3, 3.0, l * (12 - 10.2 * u * u * u)); m.rotation = Vector3(0, PI if l > 0 else 0.0, 0); m.scale = Vector3.ONE * 15 * minf(1, u * 5)); S.tira(f + 0.16 if k < n - 1 else f + 0.5, m)
		S.em(f - 0.1, func(): S.fixa_a = ""; S.a.corpo.atacar("dbl", 0.35, 0.1)); if k < n - 1: S.em(f, func(): S.acerto(true); S.pv = Vector3(3, 0, 0))
	S.plano(i + 0.5, 0.9, Vector3(12, 5, 3), Vector3(12, 4, 0.6), Vector3(3, 3.2, 0), 56, 48, 0.08); S.impacto(f); _boom(f + 0.02); S.em(f + 0.02, func(): S.solta(Vector3(4, 22, 0), Vector3(0, 9, 4)); Som.toca("explosao")); S.plano(f + 0.14, 0.9, Vector3(-4, 1.6, 10), Vector3(-5, 2.4, 12), Vector3(3, 4.6, 0), 54, 50); return f + 1.1


func _estatua(i: float, p: String, n: int) -> float:  # vira estátua
	var cor: Color = {"vidro": Color("1d1822"), "aurora": Color("8ff0d8"), "gongo": Color("c98a3a")}.get(p, S.c); S.em(i, func(): S.clipe_v = "Hit_Head"; S.ritmo_v = 0.0; S.fixa_a = "conjura"; Som.toca("carga")); S.plano(i, 0.95, Vector3(-1.4, 1.8, 5.2), Vector3(-0.8, 4.6, 4.8), Vector3(3, 3.6, 0), 52, 48, 0.08)
	var disco := S.de_luz(S.peca("chao"), cor, 1.0, 0.6, 2); S.faz(i + 0.1, 0.8, func(k: float): disco.position = Vector3(3, k * 5.6, 0); disco.scale = Vector3.ONE * 2.6; S.tinge(S.v, cor, k); _faisca(Vector3(3 + randf_range(-1, 1), k * 5.4, randf_range(-1, 1)), cor.lightened(0.4), 1, 4, 0.4, 0.6)); S.tira(i + 0.95, disco)
	S.em(i + 0.95, func(): S.L.fx.estrela(_o(Vector3(3.6, 4.8, 1)), Color.WHITE, 7, 0.4); Som.toca("raro" if n == 0 else "gelo", 0.7)); var f := i + 1.75; S.em(i + 1.0, func(): S.fixa_a = ""; S.clipe_a = "Walk_Loop"; S.ritmo_a = 1.3); S.anda(i + 1.0, 0.6, Vector3(1.1, 0, 0)); S.plano(i + 0.98, 0.7, Vector3(8, 2.2, 5.5), Vector3(7.4, 2.4, 5.0), "M", 48, 42, -0.08)
	if p == "aurora": S.em(i + 1.0, func(): for k in 4: _pilar(3, 0, 5 - k, 60, [Color("70f0c0"), Color("b080ff"), Color("90d0ff"), Color.WHITE][k], 1.4))
	_bate(f, "jabR" if S.a.a.fam == "punhos" else "thr", "gongo" if p == "gongo" else "quebra"); S.em(f + 0.02, func(): Som.toca("impacto"); _faisca(Vector3(3, 3, 0), cor, 48, 26, 1.3, 1.0); _faisca(Vector3(3, 3, 0), Color.WHITE, 12, 18, 0.6))
	if n == 0: S.em(f + 0.02, func(): S.solta(Vector3(9, 7, 0), Vector3(0, 0, -5)))
	else:
		S.em(f + 0.02, func(): S._tinta.erase(S.v); S.solta(Vector3(12, 13, 2), Vector3(0, 3, -8)))
		for k in 10: var w := S.peca("cristal", cor, cor.lightened(0.4)); var g := k * 2.4; S.faz(f + 0.02, 0.9, func(u: float): w.position = Vector3(3 + cos(g) * u * 11, 3 + sin(u * PI) * 3 - u * 3 + (k % 4) * 0.6 * (1 - u), sin(g) * u * 11); w.rotation = Vector3(u * 9, g, u * 7); w.scale = Vector3.ONE * 0.42 * (1.01 - u * u))
	if p == "brasa": S.em(f + 0.02, func(): _pilar(3, 0, 3.5, 30, S.c, 0.9); Som.toca("fogo"))
	S.plano(f + 0.14, 0.9, Vector3(-4.5, 2.4, 6), Vector3(-5.5, 2.8, 7.5), Vector3(4, 3, 0), 50, 46, 0.06); return f + 1.1


func _gelo(i: float, p: String, n: int) -> float:  # congela e estilhaça
	var cor := S.c.lerp(Color("d8f4ff"), 0.45); S.em(i, func(): S.fixa_a = "carga"; if p == "neve": S.fundo(S.t, 8, Color.WHITE)); S.golpe(i + 0.4, "chop", true, false); S.plano(i, 0.4, Vector3(-6, 2.6, 5), Vector3(-5, 2.0, 5), Vector3(0, 3, 0), 50, 46); var l: Array = []
	for k in n:
		var u0 := float(k) / maxf(1, n - 1); var m := S.peca("cristal", cor, Color.WHITE); l.append(m); var pos := Vector3(-1.6 + u0 * 3.4, 0, sin(k * 2.3) * 0.8) if k < n - 5 else Vector3(3 + cos(k * 1.257) * 1.5, 0, sin(k * 1.257) * 1.5); var e := 0.7 + u0 * 0.7
		S.em(i + 0.42 + k * 0.05, func(): Som.toca("gelo", 0.5); _faisca(pos, Color.WHITE, 4, 9, 0.5)); S.faz(i + 0.42 + k * 0.05, 0.14, func(u: float): m.position = pos + Vector3(0, -2 * (1 - u), 0); m.rotation = Vector3(sin(k * 1.9) * 0.4, k, cos(k * 1.3) * 0.4); m.scale = Vector3.ONE * e * maxf(0.01, u))
	var g := i + 0.5 + n * 0.05; var bl := S.de_luz(S.peca("pedra"), cor, 0.62, 0.2); S.faz(g, 0.18, func(u: float): bl.position = Vector3(3, 2.9, 0); bl.scale = Vector3(2.5, 3.5, 2.4) * maxf(0.01, u)); S.em(g, func(): S.tinge(S.v, cor, 0.75); S.clipe_v = "Hit_Head"; S.ritmo_v = 0.0; Som.toca("gelo")); S.plano(i + 0.45, g - i, Vector3(5, 1.0, 7), Vector3(5.6, 2.6, 5.4), Vector3(2.6, 3, 0), 52, 42, -0.1)
	if p == "neve": for k in 14: S.em(i + 0.2 + k * 0.08, func(): _faisca(Vector3(randf_range(-6, 10), 12, randf_range(-5, 5)), Color.WHITE, 5, 6, 0.45, 1.6, 7))
	S.em(g + 0.3, func(): S.fixa_a = "contra"); S.plano(g + 0.3, 0.35, Vector3(2.2, 3.4, 2.4), Vector3(1.8, 3.6, 2.0), "A", 36, 30); var f := g + 0.8; S.anda(f - 0.12, 0.1, Vector3(0.3, 0, 0)); S.plano(f - 0.12, 0.3, Vector3(2, 3, 10), Vector3(2, 3, 9), "M", 50, 46, 0.1); _bate(f, "slR", "quebra")
	S.em(f + 0.02, func(): Som.toca("impacto"); bl.hide(); for m in l: m.hide(); S._tinta.erase(S.v); S.solta(Vector3(14, 12, 0), Vector3(0, 2, -9)); for k in 4: _faisca(Vector3(3, 1 + k * 1.3, 0), cor if k % 2 else Color.WHITE, 18, 28, 1.5, 1.0))
	for k in 12: var w := S.peca("cristal", cor, Color.WHITE); var h := k * 2.4; S.faz(f + 0.02, 1.0, func(u: float): w.position = Vector3(3 + cos(h) * u * 13, 3 + sin(u * PI * 0.8) * 4 - u * 3, sin(h) * u * 13); w.rotation = Vector3(u * 11, h, u * 8); w.scale = Vector3.ONE * 0.5 * (1.01 - u))
	S.plano(f + 0.14, 0.95, Vector3(-4, 2.2, 8), Vector3(-5, 3, 9.5), Vector3(3.5, 3, 0), 52, 48, -0.06); return f + 1.1


func _afundar(i: float, p: String, n: int) -> float:  # engolido pelo chão
	var escuro := S.c if p in ["poca", "selo"] else Color("1a1016"); var f := i + 0.5
	if p == "selo" or p == "poca": S.em(i, func(): S.fixa_a = "conjura"); S.plano(i, 0.5, Vector3(3, 1.4, 3), Vector3(2.4, 1.2, 2.6), "A", 48, 42, 0.12)
	else:
		S.plano(i, 0.5 + n * 0.25, Vector3(-3, 6, 8), Vector3(0, 2.4, 7.5), "M", 52, 46, 0.1); S.anda(i, 0.2, Vector3(0.2, 0, 0))
		for k in maxi(1, n): f = i + 0.4 + k * 0.28; S.golpe(f, "chop", true); S.em(f, func(): S.pv = Vector3(3, -0.5 * (k + 1), 0); _anel(3, 0, 8 + k * 3, S.c); _faisca(Vector3(3, 0.3, 0), Color("c8ab78"), 14, 16, 1.0, 0.6))
	var m := S.de_luz(S.peca("chao"), escuro, 1.0, 0.0 if p != "selo" else 0.4, 5); S.faz(f, 1.7, func(k: float): m.position = Vector3(3, 0.06, 0); m.scale = Vector3.ONE * 5.4 * minf(1, k * 6) * minf(1, (1 - k) * 8 + 0.01)); S.em(f, func(): S.clipe_v = "Reacao_Tontura"; Som.toca("quebra", 0.6))
	S.faz(f + 0.1, 1.0, func(k: float): S.pv = Vector3(3 + sin(k * 30) * 0.12, minf(S.pv.y, 0) - 0.0 + lerpf(0, -0.16, k), 0) if S.modo == "pe" else S.pv)
	for k in 6 if p in ["lapide", "poca", "selo"] else 0:
		var w := S.peca("mao", S.c.darkened(0.45), S.c); var g := k * TAU / 6 + 0.4
		S.faz(f + 0.1 + k * 0.05, 1.0, func(u: float): var h := sin(minf(1, u * 1.15) * PI); w.position = Vector3(3 + cos(g) * 1.9, -2.6 + h * 2.9, sin(g) * 1.9); w.rotation = Vector3(0, -g - PI / 2, 0); w.scale = Vector3.ONE * 0.6); S.tira(f + 1.5, w)
	if p == "racha": for k in 7: var w := S.peca("pedra"); var g := k * TAU / 7; S.faz(f, 0.25, func(u: float): w.position = Vector3(3 + cos(g) * 4.6, -1 + u * 1.3, sin(g) * 4.6); w.rotation = Vector3(cos(g) * 0.6, g, sin(g) * 0.6); w.scale = Vector3(1.0, 2.0, 1.0) * maxf(0.01, u))
	S.plano(f + 0.05, 0.8, Vector3(5.5, 1.6, 5.0), Vector3(5.0, 1.2, 4.2), Vector3(3, 1.6, 0), 50, 42, -0.1); var z := f + 1.15
	S.em(z - 0.05, func(): S.v.no.visible = false; Som.toca("queda", 0.7)); S.plano(z - 0.1, 0.9, Vector3(-4, 2, 10), Vector3(-3, 2.4, 9), Vector3(2, 3.4, 0), 50, 46, 0.05)
	if p == "lapide": var l := S.peca("lapide", S.c, S.c); S.faz(z, 0.22, func(u: float): l.position = Vector3(3, 20 * (1 - u * u), 0); l.rotation = Vector3(0, -0.35, 0.05); l.scale = Vector3.ONE); S.impacto(z + 0.22, "gongo"); _boom(z + 0.24, 3, 0, 10); S.em(z + 0.3, func(): for k in 4: _faisca(Vector3(k * 2, 0.5, 2), Color("b8c8c4"), 8, 5, 2.0, 1.4, -1)); return z + 1.25
	S.em(z + 0.05, func(): S.L.fx.pilar(Cena.P0.x + 3, 0, 4, 46, S.c, 0.7)); S.impacto(z + 0.05); _boom(z + 0.07); S.em(z + 0.07, func(): S.v.no.visible = true; S.em_pe(); S.pv = Vector3(3, 0, 0); S.solta(Vector3(3, 34, 3), Vector3(6, 3, 4))); return z + 0.95


func _brotar(i: float, p: String, n: int) -> float:  # o chão se levanta
	S.golpe(i + 0.4, "chop", true, false); S.plano(i, 0.4, Vector3(0.5, 1.0, 5), Vector3(0.2, 0.8, 4.4), "A", 50, 46, 0.1); S.em(i + 0.4, func(): S.treme(0.9); _anel(-1, 0, 9, S.c); Som.toca("explosao", 0.8)); var c1 := S.c; var c2 := S.d; if p == "coluna": c1 = Color("8d7f74"); c2 = S.c
	elif p == "costela": c1 = Color("efe6d0"); c2 = c1
	for k in n:
		var u0 := (k + 1.0) / n; var m := S.peca(p, c1, c2); var ult := k == n - 1; var g := k * 2.3; var pos := Vector3(3, 0, 0) if ult else Vector3(lerpf(-0.6, 5.0, u0), 0, sin(g) * 2.6); var e: float = {"bambu": 0.62 + u0 * 0.3, "coluna": 0.55 + u0 * 0.35, "costela": 1.0 + u0 * 0.3, "cristal": 1.2 + u0 * 1.4}[p]; var alt := 12.0 if p == "coluna" else 8.0
		var q := i + 0.42 + k * (0.55 / n); S.em(q, func(): _faisca(pos + Vector3(0, 0.3, 0), Color("c8ab78"), 7, 13, 0.9, 0.5); Som.toca("pancada", 0.6)); S.faz(q, 0.16, func(u: float): m.position = pos + Vector3(0, -alt * e * (1 - u) + (6 * e if p == "coluna" else 0.0), 0); m.rotation = Vector3(sin(g) * 0.28, g if p != "costela" else (0.0 if sin(g) < 0 else PI), 0.0 if ult else cos(g) * 0.22); m.scale = Vector3.ONE * e)
		S.em(i + 2.1, func(): if is_instance_valid(m): _faisca(m.position + Vector3(0, 3, 0), c1, 9, 18, 1.2, 0.8); m.hide())
	var f := i + 1.0; S.plano(i + 0.42, 0.55, Vector3(-3, 1.2, 7), Vector3(2, 1.0, 8), Vector3(2.5, 3, 0), 54, 52, -0.12); S.leva(f - 0.05, 0.25, Vector3(3, 12, 0), 0.5, 0, Vector3(5, 0, 6)); S.impacto(f); S.plano(f + 0.13, 0.75, Vector3(-3, 2, 12), Vector3(0, 9, 13), "V", 56, 50, 0.1)
	S.some(f + 0.5, Vector3(0.6, 11, 0)); S.em(f + 0.62, func(): S.pa = S.pv + Vector3(-2.4, -2.6, 0); S.olha()); _bate(f + 0.95, "slR"); S.em(f + 0.97, func(): S.solta(Vector3(24, -8, 0), Vector3(0, 0, -9)); S.anda(S.t, 0.5, Vector3(0, 0, 0), 1.6)); S.em(f + 1.1, func(): Som.toca("explosao")); S.plano(f + 1.08, 0.8, Vector3(-6, 2.0, 9), Vector3(-6.5, 2.4, 10), Vector3(4, 4, 0), 54, 50, -0.08); return f + 1.85


# ---------- bichos ----------
func _bando(i: float, p: String, n: int) -> float:  # enxame que carrega o alvo
	var bola := p in ["bolha", "brilho"]; S.em(i, func(): S.fixa_a = "conjura"; Som.toca("carga")); S.aura(i, 0.6); S.plano(i, 0.7, Vector3(5, 1.4, 3), Vector3(4, 1.6, 2.4), "A", 52, 46, 0.1); var f := i + 1.9
	for k in n:
		var m := S.peca("bola" if bola else p, S.c, S.d if p != "alma" else Color.WHITE); if bola or p == "alma": S.de_luz(m, S.c.lerp(Color.WHITE, 0.4 * (k % 3)), 0.75, 0.45, 8 if p == "brilho" else 0); if p == "brilho": m.mesh = Efeitos.F.placa
		var ini := i + 0.35 + (k % 9) * 0.07; var h0 := 2.0 + (k * 1.7 - floorf(k * 1.7 / 5.0) * 5.0); var z0 := sin(k * 2.1) * 5; var e: float = {"passaro": 0.75, "peixe": 1.3, "alma": 0.9, "bolha": 0.3 + (k % 4) * 0.22, "brilho": 0.5}[p]; var fase := k * 0.71; var ant := [Vector3(-12, h0, z0)]
		S.faz(ini, f + 0.5 - ini, func(u: float):
			var w := u * (f + 0.5 - ini); var x: Vector3
			if w < 0.45: x = Vector3(-14, h0 + 1, z0).lerp(Vector3(3, 3.2, z0 * 0.3), w / 0.45)
			else: var g := fase + (w - 0.45) * 8.5; var r := 3.0 + sin(fase * 3) * 1.1; x = Vector3(3 + cos(g) * r, S.pv.y + (3.2 if S.modo == "pe" else 0.0) + sin(fase * 5 + w * 3) * 2.2, sin(g) * r)
			if x.distance_to(ant[0]) > 0.01: m.basis = _dir(ant[0], x)
			ant[0] = x; m.position = x; m.scale = Vector3.ONE * e * minf(1, u * 8) * minf(1, (1 - u) * 8 + 0.01)
			if p == "passaro": m.rotation.z = sin(w * 26 + fase) * 0.5)
	for k in 8: S.em(i + 0.85 + k * 0.1, func(): S.acerto(); S.pv.x = 3.0 if S.modo == "pe" else S.pv.x; _faisca(S.pv + Vector3(0, 2, 0), S.c, 5, 12, 0.6))
	S.plano(i + 0.7, 0.8, Vector3(-3, 3, 10), Vector3(2, 2, 10.5), Vector3(3, 3.4, 0), 52, 48, -0.1); S.leva(i + 1.15, 0.85, Vector3(3, 13, 0), 0.9, 0, Vector3(1, 6, 0)); S.plano(i + 1.45, 0.6, Vector3(-3, 2, 12), Vector3(-1, 7, 14), "V", 56, 52, 0.1)
	S.some(f - 0.05, Vector3(0.4, 11, 0)); S.em(f + 0.06, func(): S.pa = S.pv + Vector3(-2.5, -3, 0); S.olha()); _bate(f + 0.25, "slL"); S.em(f + 0.27, func(): _faisca(S.pv, S.c, 44, 26, 0.9, 1.1); S.L.fx.clarao(_o(S.pv), Color.WHITE, 12, 0.4); S.solta(Vector3(12, -12, 3), Vector3(4, 0, -6)); S.anda(S.t, 0.4, Vector3(0, 0, 0), 1.6)); S.plano(f + 0.38, 0.8, Vector3(-5, 2, 11), Vector3(-6, 2.6, 12), Vector3(3, 5, 0), 54, 50); return f + 1.2


func _ave(i: float, p: String, _n: int) -> float:  # pássaro gigante mergulha e leva o alvo
	var cor := Color("f4fbff") if p == "nuvem" else S.c; var m := S.peca("passaro", cor, S.d if p == "fogo" else S.c); if p == "fogo": S.de_luz(m, S.c, 1.0, 0.25)
	S.em(i, func(): S.fixa_a = "conjura"); S.aura(i, 0.7); S.plano(i, 0.75, Vector3(3.2, 1.0, 3.6), Vector3(3.6, 0.7, 4.2), Vector3(-4, 5.5, 0), 56, 60, -0.1); S.em(i + 0.35, func(): Som.toca("fogo" if p == "fogo" else "vento")); S.faz(i + 0.25, 0.5, func(u: float): m.position = Vector3(-9, 2 + u * 10, -3 + u * 3); m.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, -0.5); m.scale = Vector3.ONE * 3.0 * minf(1, u * 2))
	S.faz(i + 0.75, 0.35, func(u: float): m.position = Vector3(-9, 12, 0).lerp(Vector3(3, 4.2, 0), u * u); m.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, 0.6 * (1 - u)); m.scale = Vector3.ONE * 3.0); S.plano(i + 0.75, 0.4, Vector3(8, 2, 7), Vector3(7, 1.8, 6), Vector3(0, 5, 0), 58, 54, 0.12); S.impacto(i + 1.1, "impacto", cor)
	S.leva(i + 1.12, 0.8, Vector3(3, 20, 0), 0.8, 0, Vector3(2, 0, 3)); S.faz(i + 1.12, 0.85, func(u: float): var g := u * 7; m.position = S.pv + Vector3(sin(g) * 0.6, 1.0, cos(g) * 0.6 - 0.6); m.basis = Basis(Vector3.UP, PI / 2 + g) * Basis(Vector3.RIGHT, -1.0) * Basis(Vector3.BACK, sin(u * 30) * 0.25); m.scale = Vector3.ONE * 3.0; _faisca(m.position, cor if randf() < 0.7 else S.d, 3, 8, 0.8, 0.9, 5)); S.plano(i + 1.24, 0.75, Vector3(-3, 3, 13), Vector3(-2, 14, 16), "V", 56, 50, 0.1)
	var f := i + 2.0; S.em(f, func(): m.hide(); S.fixa_a = ""; S.solta(Vector3(3, -30, 0), Vector3(5, 0, 5)); Som.toca("explosao"); _faisca(S.pv, cor, 50, 34, 1.2, 1.2); _faisca(S.pv, S.d, 30, 26, 0.9, 1.0); S.L.fx.clarao(_o(S.pv), cor, 24, 0.6)); S.impacto(f, "impacto", cor); S.plano(f + 0.13, 0.9, Vector3(-6, 1.4, 11), Vector3(-7, 1.8, 12), Vector3(1.5, 7, 0), 60, 56, -0.06); S.em(f + 0.45, func(): _anel(S.pv.x, S.pv.z, 14, cor)); return f + 1.05


func _dragao(i: float, p: String, n: int) -> float:  # dragão em espiral
	S.em(i, func(): S.fixa_a = "carga"; Som.toca("carga")); S.aura(i, 0.5); S.plano(i, 0.5, Vector3(3, 1.0, 3.2), Vector3(2.6, 0.8, 2.8), "A", 52, 46, 0.12); S.golpe(i + 0.62, "thr", true, false); var sobe := 21.0 if p == "sobe" else 13.0; var f := i + 1.95
	for w in n:
		var cor := S.c if w == 0 else S.d; var cor2 := S.d if w == 0 else S.c; var x := func(u: float) -> Vector3: # caminho: sai da arma, dá voltas no alvo e sobe
			if u < 0.0: return Vector3(-3 + u * 6, 3.4, 0)
			if u < 0.22: return Vector3(-3, 3.4, 0).lerp(Vector3(3 - 4.6, 2.2, 0), u / 0.22) + Vector3(0, sin(u / 0.22 * PI) * 1.8, sin(u / 0.22 * PI) * (3.0 if w == 0 else -3.0))
			var k := (u - 0.22) / 0.78; var g := PI + k * 13 * (1 if w == 0 else -1) + w * PI; var r := 4.6 - k * 1.4; return Vector3(3 + cos(g) * r, 2.2 + k * k * sobe, sin(g) * r)
		for k in 20:
			var m := S.peca("dragao" if k == 0 else "escama", cor, cor2); if p == "fogo": S.de_luz(m, cor if k % 3 else cor.lightened(0.5), 0.95, 0.3)
			var e := (1.0 if k == 0 else 1.12 - k * 0.042) * (0.7 if p == "vibora" else 0.95); var at := k * 0.021 + (0.012 if k else 0.0)
			S.faz(i + 0.58, 1.6, func(q: float): var u: float = q * 1.12 - at; var o: Vector3 = x.call(u); m.position = o; m.basis = _dir(o, x.call(u + 0.012)); m.scale = Vector3.ONE * (e if u > -0.02 else 0.01)); S.tira(i + 2.2, m)
	for k in 7: S.em(i + 0.85 + k * 0.13, func():
		S.acerto(); if S.modo == "pe": S.pv.x = 3.0
		_faisca(S.pv + Vector3(0, 2, 0), S.c, 6, 14, 0.7))
	S.plano(i + 0.55, 0.7, Vector3(-1, 3.6, 11), Vector3(3, 2.2, 11.5), Vector3(2.4, 4, 0), 56, 54, -0.1); S.leva(i + 1.15, 0.85, Vector3(3, sobe * 0.8, 0), 1.2, 0, Vector3(1, 9, 2)); S.plano(i + 1.25, 0.8, Vector3(-4, 1.2, 10), Vector3(-5, 3, 14), "V", 60, 54, 0.12)
	S.impacto(f + 0.1, "impacto", S.c); S.em(f + 0.12, func():
		Som.toca("explosao"); _faisca(S.pv, S.c, 50, 32, 1.2, 1.1); S.L.fx.clarao(_o(S.pv), S.c, 26, 0.6); for k in n + 1: _pilar(3, 0, 4 - k, 60, S.c if k != 1 else Color.WHITE, 0.8)
		S.solta(Vector3(2, -10, 3), Vector3(6, 3, 0))); if p == "fogo": S.em(f + 0.12, func(): Som.toca("fogo"); S.tinge(S.v, Color("241a1c"), 0.75))
	return f + 1.15


func _raposa(i: float, p: String, n: int) -> float:  # raposa espiritual
	S.em(i, func(): S.fixa_a = "carga"; Som.toca("carga")); S.aura(i, 0.8); var m := S.de_luz(S.peca("raposa", S.c, S.d), S.c, 0.92, 0.2); var q := S.de_luz(S.peca("queixo", S.c, S.d), S.c, 0.92, 0.2); var f := i + 1.75
	S.plano(i, 1.0, Vector3(3.5, 1.2, 6.5), Vector3(5.5, 1.6, 9.5), Vector3(-4, 5, 0), 54, 56, 0.1)
	if p == "cauda":
		m.hide(); q.hide()
		for k in n:
			var w := S.peca("cauda", S.c, S.d); var g := (k - (n - 1) * 0.5) * 0.30; var h := i + 0.95 + k * 0.09
			S.faz(i + 0.1, 0.85 + k * 0.09, func(u: float): w.position = Vector3(-3.6, 1.2, 0); w.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, g + sin(u * 7 + k) * 0.08); w.scale = Vector3.ONE * minf(1, u * 3)); S.faz(h, 0.28, func(u: float): w.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, g * (1 - sin(u * PI))) * Basis(Vector3.RIGHT, sin(u * PI) * 1.2); w.scale = Vector3.ONE * (1 + sin(u * PI) * 0.15)); S.em(h + 0.12, func(): S.acerto(); S.pv.x = 3.0; S.L.fx.corte(_o(Vector3(3, 3.2, 0)), k, 8, S.c if k % 2 else S.d, randf_range(-1, 1)))
		S.plano(i + 1.0, 0.85, Vector3(2, 3, 12), Vector3(1, 3.6, 11), Vector3(1, 4.4, 0), 56, 52, -0.1); f = i + 2.05; S.anda(f - 0.12, 0.1, Vector3(0.3, 0, 0)); _bate(f, "hook"); S.em(f + 0.02, func(): S.solta(Vector3(14, 20, 0), Vector3(0, 4, -8)); _pilar(3, 0, 4, 44, S.c, 0.8); Som.toca("fogo"); _faisca(Vector3(3, 3, 0), S.c, 44, 26, 1.1)); return f + 1.1
	S.faz(i + 0.15, 0.85, func(u: float): var o := Vector3(-8, -5 + 11.5 * ease(minf(1, u * 1.3), 0.4), 0); m.position = o; m.basis = Basis(Vector3.UP, PI / 2); m.scale = Vector3.ONE * 2.6; q.position = o + Vector3(1.2, -1.4, 0); q.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, 0.15 + smoothstep(0.6, 1, u) * 0.7); q.scale = m.scale); S.em(i + 0.95, func(): S.treme(0.9); Som.toca("explosao", 0.7); S.linhas = 0.9; S.fixa_a = ""; S.a.corpo.atacar("thr", 0.8, 0.3))
	S.faz(i + 1.1, 0.55, func(u: float): var k := u * u; var o := Vector3(-8, 6.5, 0).lerp(Vector3(-1.5, 4.0, 0), k); m.position = o; m.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, -0.35 * (1 - smoothstep(0.8, 1, u))); m.scale = Vector3.ONE * (2.6 + k * 0.9); q.position = o + Vector3(1.2, -1.6, 0); q.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, 0.95 * (1 - smoothstep(0.8, 1, u))); q.scale = m.scale); S.plano(i + 1.05, 0.65, Vector3(12, 1.6, 5.5), Vector3(11, 1.4, 4), Vector3(0, 5, 0), 58, 52, -0.12)
	S.impacto(f - 0.08, "impacto", S.c); S.em(f - 0.06, func(): m.hide(); q.hide(); S.linhas = 0.0; S.solta(Vector3(10, 16, 0), Vector3(3, 6, 0)); _faisca(Vector3(3, 4, 0), S.c, 60, 30, 1.2, 1.2); S.L.fx.clarao(_o(Vector3(3, 4, 0)), S.c, 26, 0.6); _boom(S.t)); S.plano(f + 0.06, 0.9, Vector3(-6, 2.6, 7), Vector3(-7, 3, 8.5), Vector3(3, 4, 0), 54, 50); return f + 1.05


func _tentaculos(i: float, p: String, n: int) -> float:  # agarram, erguem e arrastam para baixo
	var c1 := S.c if p != "cipo" else Color("3f8a3a"); S.em(i, func(): S.fixa_a = "conjura"; Som.toca("tensao", 0.6)); S.plano(i, 0.5, Vector3(3, 1.2, 3), Vector3(2.6, 1.0, 2.6), "A", 48, 44, 0.1); var pocao := S.de_luz(S.peca("chao"), S.c.darkened(0.6), 1.0, 0.0, 5); S.faz(i + 0.2, 2.6, func(u: float): pocao.position = Vector3(3, 0.07, 0); pocao.scale = Vector3.ONE * 7.5 * minf(1, u * 6) * minf(1, (1 - u) * 6 + 0.01))
	for k in n:
		var m := S.peca("tentaculo" if p == "cipo" else p, c1 if p != "mao" else S.c, S.d); if p == "mao": S.de_luz(m, S.c, 0.85, 0.3)
		var g := k * TAU / n + 0.3; var e := (0.85 if p != "mao" else 1.9) * (0.75 if p == "cipo" else 1.0)
		S.faz(i + 0.45 + k * 0.05, 2.1 - k * 0.05, func(u: float): var sobe := ease(minf(1, u * 4), 0.4) * (1.0 - smoothstep(0.82, 1.0, u)); m.position = Vector3(3 + cos(g) * 4.4, -9 * e * (1 - sobe), sin(g) * 4.4); m.basis = Basis(Vector3.UP, -g - PI / 2) * Basis(Vector3.RIGHT, (0.0 if p != "mao" else 0.35) + sin(u * 12 + k) * 0.08); m.scale = Vector3.ONE * e); S.tira(i + 2.6, m)
	S.em(i + 0.5, func(): S.treme(0.7); Som.toca("explosao", 0.6); _faisca(Vector3(3, 0.4, 0), S.c, 20, 18, 0.9)); S.plano(i + 0.45, 0.7, Vector3(-2, 1.4, 11), Vector3(0, 2.0, 11.5), Vector3(3, 4.5, 0), 56, 54, -0.08); S.em(i + 0.8, func(): S.acerto(true))
	S.leva(i + 0.85, 0.5, Vector3(3, 9, 0), 0.6, 0, Vector3(0, 3, 0)); S.faz(i + 1.35, 0.5, func(k: float): S.pv = Vector3(3 + sin(k * 26) * 1.6, 9 + cos(k * 20) * 0.8, cos(k * 17) * 1.2)); for k in 4: S.em(i + 1.35 + k * 0.12, func(): S.acerto())
	S.plano(i + 1.2, 0.65, Vector3(-3, 7, 8), Vector3(0, 8.4, 7), "V", 50, 44, 0.12); S.leva(i + 1.9, 0.22, Vector3(3, 0.8, 0), 1.8); S.plano(i + 1.86, 0.9, Vector3(-4, 3.2, 10), Vector3(-3, 2.2, 9), Vector3(3, 2.6, 0), 54, 48, -0.06); S.impacto(i + 2.12); _boom(i + 2.14); S.leva(i + 2.26, 0.35, Vector3(3, -7, 0), 1.0); S.em(i + 2.6, func(): S.v.no.visible = false; _pilar(3, 0, 3, 34, S.c, 0.6)); return i + 3.0


func _clones(i: float, p: String, n: int) -> float:  # todos atacam ao mesmo tempo
	S.em(i, func(): S.fixa_a = "conjura"; Som.toca("carga")); S.aura(i, 0.4); S.plano(i, 0.55, Vector3(6, 2.2, 5), Vector3(7, 2.0, 6), Vector3(-3, 3.4, 0), 50, 52, 0.08); var f := i + 0.95 + n * 0.13; var cs: Array = []
	S.em(i + 0.25, func():
		for k in n:
			var g := (k + 0.5) * TAU / n; var m: Node3D
			if p == "lobo": m = S.de_luz(S.peca("lobo", S.c, S.d), S.d if k % 3 == 0 else S.c.lightened(0.25), 0.9, 0.3)
			else: var s := ShaderMaterial.new(); s.shader = load("res://assets/shaders/efeito.gdshader"); s.set_shader_parameter("cor", S.c if k % 2 == 0 or p == "" else S.d); s.set_shader_parameter("alfa", 0.85); s.set_shader_parameter("brilho", 0.25); m = S.L.congelar(S.a, s); S._pecas.add_child(m)
			cs.append(m); var de := Vector3(3 + cos(g) * 9, 0.0 if p != "lobo" else 1.6, sin(g) * 9); var ate := Vector3(3 - cos(g) * 10, de.y, -sin(g) * 10); var e: float = (1.7 if p == "lobo" else S.a.tam) * (0.9 if p == "nuvem" else 1.0); var b := _dir(de, ate); var h := i + 0.9 + k * 0.13
			_faisca(de + Vector3(0, 2, 0), S.c, 8, 8, 0.9, 0.5); m.position = de; m.basis = b; m.scale = Vector3.ONE * e; m.position.y += 3.0 if p == "nuvem" else 0.0
			S.faz(h - 0.14, 0.32, func(u: float): m.position = de.lerp(ate, u) + Vector3(0, sin(u * PI) * (2.2 if p == "lobo" else 1.0), 0)); S.em(h, func(): S.acerto(); S.pv = Vector3(3, 0, 0); S.L.fx.corte(_o(Vector3(3, 3.2, 0)), g, 9, S.c if k % 2 else Color.WHITE, randf_range(-1.2, 1.2)); Som.toca("dash", 0.5)))
	S.plano(i + 0.55, 0.45, Vector3(-3, 13, 9), Vector3(1, 11, 11), Vector3(3, 1.6, 0), 56, 54); S.plano(i + 0.95, f - i - 1.0, Vector3(-1, 3, 9), Vector3(5, 2.4, 8.5), Vector3(3, 3.2, 0), 54, 48, -0.12); S.some(f - 0.25, Vector3(3, 9, 0)); S.em(f - 0.12, func(): S.pa = Vector3(1.0, 8, 0); S.olha()); S.anda(f - 0.1, 0.12, Vector3(0.6, 0, 0), 1.6); _bate(f + 0.03, "chop"); _boom(f + 0.05)
	S.em(f + 0.05, func(): S.solta(Vector3(8, 18, 2), Vector3(3, 6, -5)); for m in cs: _faisca(m.position + Vector3(0, 2, 0), S.c, 6, 10, 0.8, 0.6); m.hide()); S.plano(f + 0.17, 0.85, Vector3(-4, 1.4, 9), Vector3(-5, 2, 10.5), Vector3(3, 4, 0), 54, 50, 0.08); return f + 1.05


# ---------- elementos e céu ----------
func _raio(i: float, p: String, n: int) -> float:  # a tempestade responde
	var cor := Color("7a3cff") if p == "negro" else S.c; S.em(i, func(): S.fixa_a = "carga"; Som.toca("raio", 0.6)); S.plano(i, 0.7, Vector3(3.0, 0.9, 3.4), Vector3(2.6, 0.7, 3.0), "A", 56, 50, 0.12, false, 4.6); S.em(i + 0.35, func(): S.L.fx.raio(Cena.P0.x - 3, 0, cor, 0.5); S.L.fx.raio(Cena.P0.x - 3, 0, Color.WHITE, 0.3); S.treme(0.9); Som.toca("raio"); S.clarao = 0.6; _anel(-3, 0, 9, cor); S.tinge(S.a, cor.lightened(0.5), 0.35))
	var f := i + 1.0
	if p == "crava": var m := S.copia_arma(); S.em(i + 0.7, func(): S.fixa_a = ""; S.a.corpo.atacar("thr", 0.6, 0.15)); S.faz(i + 0.82, 0.2, func(u: float): m.position = Vector3(-2, 4, 0).lerp(Vector3(2.6, 3.4, 0), u); m.basis = _dir(Vector3(-2, 4, 0), Vector3(3, 3.4, 0)); m.scale = Vector3.ONE * 3.6); S.tira(f + n * 0.14 + 0.2, m); S.em(f, func(): S.acerto(true); S.pv = Vector3(3, 0, 0))
	elif p == "punho": S.anda(i + 0.75, 0.15, Vector3(0.3, 0, 0)); S.golpe(f, "dbl", true)
	else: S.golpe(f, "chop", true, false)
	S.plano(i + 0.7, 0.5, Vector3(-5, 3, 7), Vector3(-3, 2.6, 7), "M", 52, 46, -0.1); S.plano(f + 0.1, 0.4 + n * 0.12, Vector3(1, 1.0, 11), Vector3(3, 1.2, 10), Vector3(3, 6, 0), 62, 58, 0.08)
	for k in n: S.em(f + 0.12 + k * 0.13, func(): var x := 3.0 + (0.0 if k % 2 == 0 else randf_range(-6, 6)); var z := 0.0 if k % 2 == 0 else randf_range(-6, 3); S.L.fx.raio(Cena.P0.x + x, z, cor if k % 2 else Color.WHITE, 0.4); _anel(x, z, 7, cor, 0.35); Som.toca("raio", 0.8); S.treme(0.6); S.clarao = 0.35; S.acerto(); S.pv.x = 3.0; S.tinge(S.v, Color.WHITE if k % 2 else Color("1a1420"), 0.9))
	var q := f + 0.35 + n * 0.13; S.impacto(q, "impacto", cor.lerp(Color.WHITE, 0.4)); S.em(q + 0.02, func():
		Som.toca("explosao"); for k in 4: S.L.fx.raio(Cena.P0.x + 3, 0, [cor, Color.WHITE][k % 2], 0.6)
		_pilar(3, 0, 4, 60, cor, 0.7)
		_boom(S.t); S.tinge(S.v, Color("1e161c"), 0.85); S.solta(Vector3(6, 20, 3), Vector3(5, 3, -4))); S.plano(q + 0.14, 0.85, Vector3(-5, 1.6, 10), Vector3(-6, 2.2, 12), Vector3(3, 4.6, 0), 56, 52, -0.08); return q + 1.05


func _fogo(i: float, p: String, n: int) -> float:  # coluna de fogo, metal, água ou sopro
	var agua := p == "geiser"; var cor := S.c; var quente := Color("ffe9a0") if not agua else Color.WHITE; S.em(i, func(): S.fixa_a = "carga"; Som.toca("carga")); S.aura(i, 0.5); S.plano(i, 0.55, Vector3(2.8, 1.4, 3), Vector3(2.4, 1.2, 2.6), "A", 50, 44, 0.1); S.golpe(i + 0.7, "chop" if p != "dragao" else "thr", true, false); var f := i + 1.0
	if p == "dragao":
		var m := S.peca("dragao", S.c, S.d); S.faz(i + 0.2, 2.0, func(u: float): m.position = Vector3(-9 + minf(1, u * 4) * 2.5, 7.4 + sin(u * 9) * 0.4, -1.5); m.basis = _dir(m.position, Vector3(3, 2, 0)); m.scale = Vector3.ONE * 2.6 * minf(1, u * 5) * minf(1, (1 - u) * 6 + 0.01)); S.em(f - 0.2, func(): Som.toca("fogo"))
		for k in 26: S.em(f - 0.15 + k * 0.035, func(): S.L.fx.novo(Efeitos.F.bola, cor if k % 3 else quente, 0.42, func(w: Node3D, u: float, s: ShaderMaterial): w.position = _o(Vector3(-4, 6, -1).lerp(Vector3(5, 2, 0.5), u) + Vector3(0, sin(k * 1.7) * u * 1.6, cos(k * 2.3) * u * 1.8)); w.scale = Vector3.ONE * (0.6 + u * 2.4); s.set_shader_parameter("alfa", 1.0 - u * u), 0, 0.95, 0.5); if k % 4 == 0: S.acerto(); S.pv.x = 3.0)
		S.plano(f - 0.25, 1.1, Vector3(5, 2.0, 11), Vector3(7, 2.6, 11), Vector3(-0.5, 4.6, 0), 58, 56, -0.1); f += 0.8
	else:
		for k in 7: S.em(i + 0.72 + k * 0.045, func(): var x := -1.5 + k * 0.75; _pilar(x, 0, 1.2, 8, cor, 0.4); _faisca(Vector3(x, 0.4, 0), cor, 5, 10, 0.8, 0.5, -6))
		S.plano(i + 0.65, 0.4, Vector3(-4, 1.4, 6.5), Vector3(0, 1.2, 7.5), Vector3(2, 2.6, 0), 54, 54, -0.1); S.leva(f, 0.9, Vector3(3, 12, 0), 0.7, 0, Vector3(2, 8, 2)); S.em(f, func(): Som.toca("explosao"); S.treme(1.0); if not agua: Som.toca("fogo"))
		for k in 16: S.em(f + k * 0.055, func(): var g := k * 1.9; S.L.fx.novo(Efeitos.F.cone if not agua else Efeitos.F.bola, cor if k % 3 else quente, 0.75, func(w: Node3D, u: float, s: ShaderMaterial): var r := 1.2 + 2.6 * u; w.position = _o(Vector3(3 + cos(g + u * 4) * r, u * 18, sin(g + u * 4) * r)); w.scale = Vector3(1.7, 2.6 if not agua else 1.7, 1.7) * (1.15 - u); s.set_shader_parameter("alfa", 1.0 - u * u), 0, 0.95, 0.45); if k % 4 == 0: _pilar(3, 0, 4.2, 44, quente if k % 8 == 0 else cor, 0.5); S.acerto())
		if n >= 1 and not agua: for k in 9: var w := S.peca("pedra"); var g := k * 2.4; S.faz(f + k * 0.05, 0.9, func(u: float): w.position = Vector3(3 + cos(g) * u * 10, u * 26 - u * u * 24, sin(g) * u * 10); w.rotation = Vector3(u * 8, g, 0); w.scale = Vector3.ONE * 0.8 * (1.02 - u))
		S.plano(f, 0.9, Vector3(-3, 1.0, 12), Vector3(-1, 5, 15), Vector3(3, 7.5, 0), 60, 56, 0.08); f += 0.95
	S.impacto(f, "impacto", quente); S.em(f + 0.02, func():
		Som.toca("explosao"); _faisca(S.pv + Vector3(0, 2, 0), cor, 50, 30, 1.2, 1.0); S.L.fx.clarao(_o(S.pv), cor, 20, 0.5); if not agua: S.tinge(S.v, Color("241a18"), 0.8)
		S.solta(Vector3(6, 4, 3), Vector3(4, 2, -5))); S.plano(f + 0.14, 0.8, Vector3(-5, 1.8, 9), Vector3(-6, 2.4, 10.5), Vector3(3, 4.4, 0), 54, 50, -0.08); return f + 1.0


func _onda(i: float, p: String, n: int) -> float:  # a onda chega por trás e leva tudo
	var mar := S.c if S.c.get_luminance() > 0.12 else Color("1f4f80")
	S.em(i, func(): S.fixa_a = "conjura"; Som.toca("tensao", 0.8)); S.plano(i, 0.6, Vector3(3, 1.4, 3.2), Vector3(3.4, 1.2, 3.8), Vector3(-4, 4.6, 0), 52, 56, 0.08); var f := i + 1.45; var x := func(q: float) -> float: return -30 + q * 24
	for k in 2: var m := S.peca("onda", mar.darkened(0.12 * k), mar.lerp(Color.WHITE, 0.55)); S.faz(i + 0.2, 2.0, func(u: float): m.position = Vector3(float(x.call(u * 2.0)) - k * 5, -6 + minf(1, u * 2.6) * (6.0 + k * 1.6), 0); m.basis = Basis(Vector3.UP, PI / 2); m.scale = Vector3.ONE * (1.0 + 0.12 * k + sin(u * 9 + k) * 0.03)); S.tira(i + 2.3, m)
	if p == "navio": var m := S.peca("navio", Color("6b4630") if n == 1 else S.c, S.d); if n == 2: S.de_luz(m, S.c, 0.9, 0.25)
	if p == "navio": var m: MeshInstance3D = S._pecas.get_child(S._pecas.get_child_count() - 1); S.faz(i + 0.2, 2.0, func(u: float): m.position = Vector3(float(x.call(u * 2.0)) - 1, -3 + minf(1, u * 2.4) * 6.0 + sin(u * 11) * 0.5, 0); m.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, -0.18 + sin(u * 9) * 0.08); m.scale = Vector3.ONE * 0.95); S.tira(i + 2.3, m)
	else: for k in 7: var m := S.peca("peixe", S.d, S.c); S.faz(i + 0.3, 1.9, func(u: float): m.position = Vector3(float(x.call(u * 2.0)) + sin(k * 2.0) * 3, 4.5 + sin(u * 10 + k * 1.3) * 3.5, (k - 3) * 2.4); m.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, -cos(u * 10 + k * 1.3) * 0.7); m.scale = Vector3.ONE * 1.1); S.tira(i + 2.3, m)
	S.plano(i + 0.6, 0.75, Vector3(11, 1.6, 7), Vector3(10, 1.8, 6), Vector3(-4, 5, 0), 58, 60, -0.06); S.em(i + 0.7, func(): S.fixa_a = "salto"; S.vulto()); S.anda(i + 0.75, 0.6, Vector3(-2, 11, 0), 0.5); S.impacto(f - 0.08, "explosao", S.c.lerp(Color.WHITE, 0.5)); S.em(f - 0.06, func(): Som.toca("impacto"); S.pendura(Vector3(3, 4, 6)); _faisca(Vector3(3, 3, 0), Color.WHITE, 46, 26, 1.1, 1.0)); S.leva(f - 0.04, 0.6, Vector3(22, 6, 3), 0.8, 5, Vector3(5, 4, 9))
	S.plano(f + 0.06, 0.6, Vector3(4, 4, 15), Vector3(9, 5, 17), Vector3(6, 4.5, 0), 56, 54, 0.08); S.em(f + 0.56, func(): S.v.no.visible = true; S.fixa_a = ""; S.golpes += 1); S.anda(f + 0.3, 0.3, Vector3(0, 0, 0), 1.6); S.em(f + 0.6, func(): _anel(0, 0, 16, S.c); for k in 5: _faisca(Vector3(k * 4 - 4, 1, 0), S.c.lightened(0.4), 10, 16, 0.9, 0.9)); S.plano(f + 0.66, 0.5, Vector3(-6, 2.2, 7), Vector3(-6.5, 2.6, 8), "A", 48, 44); return f + 1.15


func _feixe(i: float, p: String, n: int) -> float:  # selo no chão e luz do céu
	S.em(i, func(): S.fixa_a = "conjura"; Som.toca("carga")); S.plano(i, 0.6, Vector3(3, 2, 3.2), Vector3(2.6, 1.6, 2.8), "A", 46, 40, 0.1); var cor := S.c if p != "quasar" else Color("bfe0ff"); var f := i + 1.35
	for k in 2: var m := S.de_luz(S.peca("chao"), cor if k == 0 else S.d, 0.95, 0.35, 5); S.faz(i + 0.45, 2.0, func(u: float): m.position = Vector3(3, 0.1 + k * 0.06, 0); m.rotation.y = u * 5 * (1 if k else -1); m.scale = Vector3.ONE * (7.0 - k * 2.6) * minf(1, u * 6)); S.tira(f + 1.1, m)
	for k in n if p in ["talisma", "runa"] else 0: var m := S.peca("talisma", S.c, S.d); S.faz(i + 0.5, f - i + 0.4, func(u: float): var g := k * TAU / n + u * 6; m.position = Vector3(3 + cos(g) * 4.6, 3.2 + sin(u * 8 + k) * 0.6, sin(g) * 4.6); m.rotation = Vector3(0, -g + PI / 2, 0); m.scale = Vector3.ONE * minf(1, u * 6) * 1.1); S.tira(f + 0.3, m)
	S.plano(i + 0.6, 0.7, Vector3(-2, 10, 9), Vector3(1, 3.0, 11), Vector3(3, 2.6, 0), 54, 52, -0.1); S.leva(i + 0.85, 0.5, Vector3(3, 6.5, 0), 0.7, 0, Vector3(0, 2, 0)); var cs := [cor, Color.WHITE, S.d] if p != "aurora" else [Color("70f0c0"), Color("f070a0"), Color("80c0ff")]
	S.em(f - 0.3, func(): S.fixa_a = ""; S.a.corpo.atacar("chop", 0.7, 0.3); Som.toca("tensao", 0.5)); S.impacto(f, "impacto", cor.lerp(Color.WHITE, 0.5))
	for k in 7: S.em(f + 0.02 + k * 0.1, func(): _pilar(3, 0, 5.4 - k * 0.45, 80, cs[k % 3], 0.75); _anel(3, 0, 10 + k * 2, cs[(k + 1) % 3], 0.5); S.treme(0.7); S.acerto(); if k == 0: Som.toca("explosao"))
	if p == "aurora": for k in 5: var m := S.de_luz(S.peca("tubo"), cs[k % 3], 0.6, 0.5, 4); S.faz(f, 1.2, func(u: float): m.position = Vector3(3 + sin(k * 1.3 + u * 2) * 8, 9, -6 + k * 2.5); m.scale = Vector3(1.4, 18, 1.4) * minf(1, u * 5) * minf(1, (1 - u) * 4 + 0.01))
	if p == "luz" or p == "talisma": S.em(f, func(): for l in [-1, 1]: var m := S.de_luz(S.peca("asa", Color.WHITE, cor), Color("fff6d8"), 0.9, 0.3); S.faz(S.t, 1.0, func(u: float): m.position = S.pa + Vector3(-0.8, 3.6, 0); m.basis = Basis(Vector3.UP, PI / 2 + l * 0.35) * Basis.from_scale(Vector3(-l, 1, 1)); m.scale = Vector3(-l, 1, 1) * 1.1 * ease(minf(1, u * 4), 0.4)))
	S.plano(f + 0.13, 1.0, Vector3(-6, 1.2, 12), Vector3(-7, 2.4, 15), Vector3(2, 7, 0), 60, 56, 0.06); S.faz(f + 0.1, 0.6, func(k: float): S.tinge(S.v, Color.WHITE, k); S.pv = Vector3(3, 6.5 + k * 5, 0)); S.em(f + 0.75, func(): S.v.no.visible = false; _faisca(Vector3(3, 11, 0), Color.WHITE, 40, 16, 0.8, 1.2, -4); Som.toca("ganhou")); return f + 1.25


func _petalas(i: float, p: String, n: int) -> float:  # corte e o corpo se desfaz em pétalas
	var cor: Color = {"areia": Color("ecd08a"), "folha": Color("f0882c"), "rosa": Color("ff9ab8"), "cerejeira": Color("ffc0d8")}.get(p, S.c); S.em(i, func(): S.fixa_a = "contra"); S.plano(i, 0.6, Vector3(3.2, 3.0, 2.8), Vector3(2.6, 3.2, 2.2), "A", 40, 34, 0.08); var chuva := func(q: float, m: int): for k in m: S.em(q + k * 0.05, func(): _faisca(Vector3(randf_range(-9, 11), randf_range(6, 11), randf_range(-6, 7)), cor if k % 3 else Color.WHITE, 4, 5, 0.55, 1.5, 6))
	chuva.call(i, 46)
	if p == "cerejeira": var m := S.peca("lapide"); m.mesh = load("res://assets/mundo/cerejeira.res"); S.faz(i, 0.5, func(u: float): m.position = Vector3(5, -6 * (1 - ease(u, 0.4)), -8); m.scale = Vector3.ONE * 1.9)
	if p == "areia": var m := S.peca("relogio", S.c, S.d); S.faz(i, 0.6, func(u: float): m.position = Vector3(3, 7, -9); m.rotation.z = -u * 6; m.scale = Vector3.ONE * minf(1, u * 2))
	var f := i + 0.7; S.em(f - 0.06, func(): S.vulto(); S.fixa_a = ""; S.a.corpo.atacar("slL", 0.7, 0.06); Som.toca("corte"); Som.toca("dash", 0.6)); S.anda(f - 0.03, 0.08, Vector3(7.5, 0, 0)); S.impacto(f, "corte", cor.lerp(Color.WHITE, 0.4)); S.em(f + 0.02, func(): S.L.fx.corte(_o(Vector3(3, 3.2, 0)), PI / 2, 15, cor, 0.35, 1, 0.6); S.ritmo_v = 0.0; S.clipe_v = "Hit_Head")
	S.plano(f - 0.05, 0.5, Vector3(2, 3.2, 12), Vector3(2, 3.2, 11), Vector3(3, 3.2, 0), 50, 46, 0.06); S.plano(f + 0.42, 0.55, Vector3(11.5, 2.8, 3.5), Vector3(11, 3.0, 3.0), Vector3(6.4, 3.6, -0.4), 42, 36, -0.06); S.em(f + 0.3, func(): S.a.corpo.golpe = ""; S.clipe_a = "Gesto_Reverencia" if n != 1 else ""; S.ritmo_a = 1.6)
	var z := f + 1.0; S.plano(z, 1.1, Vector3(1, 3.0, 7.5), Vector3(0, 5.0, 10), Vector3(3.4, 4.2, 0), 48, 52, 0.08); S.impacto(z, "impacto", cor); S.faz(z, 0.7, func(k: float): S.tinge(S.v, cor, minf(1, k * 3)); S.v.no.scale = Vector3.ONE * S.v.tam * maxf(0.02, 1 - k * k); S.pv = Vector3(3, k * 2.6, 0)); S.em(z + 0.7, func(): S.v.no.visible = false)
	for k in 14: S.em(z + k * 0.05, func(): var g := k * 0.9; _faisca(Vector3(3 + cos(g) * 2.2, 0.6 + k * 0.55, sin(g) * 2.2), cor if k % 3 else Color.WHITE, 11, 11, 0.7, 1.5, 3); if k % 5 == 0: Som.toca("vento", 0.6))
	return z + 1.25


func _lua(i: float, p: String, n: int) -> float:  # silhueta diante da lua
	var cor: Color = {"sangue": Color("e0303a"), "eclipse": Color("140c14"), "dupla": Color("b8fff0")}.get(p, Color("f4efff")); var luas := 2 if p == "dupla" else 1; S.em(i, func(): S.fixa_a = "contra"; Som.toca("gongo", 0.5)); S.plano(i, 0.6, Vector3(1.0, 1.2, 9), Vector3(0.4, 1.0, 9.5), Vector3(0, 6, -8), 58, 56, 0.05)
	for k in luas:
		var o := Vector3((k - (luas - 1) * 0.5) * 13, 12, -26)
		if p == "eclipse": var h := S.de_luz(S.peca("placa"), Color("ffb040"), 1.0, 0.4, 8); S.faz(i, 0.6, func(u: float): h.position = o + Vector3(0, 0, -1); h.scale = Vector3.ONE * 19 * ease(u, 0.4))
		var m := S.de_luz(S.peca("bola"), cor, 1.0, 0.0); S.faz(i, 0.7, func(u: float): m.position = o + Vector3(0, -14 * (1 - ease(u, 0.3)), 0); m.scale = Vector3(9.5, 9.5, 1) * (0.7 if luas == 2 else 1.0))
	S.em(i + 0.6, func(): S.fixa_a = "salto"; S.vulto(); Som.toca("dash"); S.tinge(S.a, Color("0a0610"), 0.92)); S.anda(i + 0.6, 0.5, Vector3(0, 9.5, 0), 0.4); S.plano(i + 0.6, 0.85, Vector3(0, 4.0, 13), Vector3(0, 5.0, 11.5), Vector3(0, 11.5, -10), 50, 44)
	var f := i + 1.5; S.em(f - 0.22, func(): S.fixa_a = ""; S.tinge(S.a, S.c, 0.0); S.a.corpo.atacar("dbl" if S.a.a.fam == "dupla" else "slR", 0.6, 0.2)); S.plano(f - 0.2, 0.5, Vector3(-5, 3, 9), Vector3(-4, 2.6, 8), Vector3(2.4, 4.5, 0), 54, 48, -0.12)
	for k in maxi(1, n): for l in [-1, 1]: S.em(f - 0.1 + k * 0.1, func(): S.L.fx.novo(Efeitos.F.chao, S.c if l > 0 else Color.WHITE, 0.45, func(m: Node3D, u: float, s: ShaderMaterial): m.transform = Transform3D(Basis(Vector3.UP, u * 9 * l).scaled(Vector3.ONE * 5.5), _o(Vector3(3 + l * (1 - u * 2) * 11, 3.2 + k * 0.5, (1 - u * 2) * (3 - k * 2)))); s.set_shader_parameter("alfa", minf(1, (1 - u) * 3)), 7, 1.0, 0.35); Som.toca("corte", 0.8))
	S.anda(f + 0.05, 0.2, Vector3(-0.5, 0, 0), 1.6); var z := f + 0.05 + maxi(1, n) * 0.1; for k in n: S.em(f + 0.1 + k * 0.1, func(): S.acerto(); S.pv.x = 3.0)
	S.impacto(z + 0.1, "impacto", S.c.lerp(Color.WHITE, 0.4)); S.em(z + 0.12, func(): S.L.fx.corte(_o(Vector3(3, 3.2, 0)), PI / 2, 16, S.c, 0.7, 1, 0.5); S.L.fx.corte(_o(Vector3(3, 3.2, 0)), PI / 2, 16, Color.WHITE, -0.7, -1, 0.5); S.solta(Vector3(10, 18, 2), Vector3(3, 6, -4)); _faisca(Vector3(3, 3.4, 0), S.c, 44, 26, 0.9, 1.0); if p == "eclipse": Som.toca("explosao"); for k in 3: _pilar(3, 0, 5 - k, 70, [Color("ffb040"), Color.WHITE, Color("201018")][k], 0.8))
	S.plano(z + 0.24, 0.9, Vector3(-4, 1.6, 10), Vector3(-5, 2.2, 11.5), Vector3(2, 6, -4), 58, 54, 0.05); return z + 1.15


func _planetas(i: float, p: String, n: int) -> float:  # esfera erguida ou órbita que colide
	var unica := p in ["sol", "plasma"]; var f := i + 1.55; S.em(i, func(): S.fixa_a = "conjura"; Som.toca("carga")); S.aura(i, 0.9)
	if unica: # a esfera cresce sobre a cabeça e é arremessada
		var m := S.de_luz(S.peca("bola"), S.c, 1.0, 0.0); var h := S.de_luz(S.peca("placa"), S.d, 0.9, 0.6, 8); var e := 2.6 + n * 1.3; S.plano(i, 1.05, Vector3(4, 0.9, 5), Vector3(5.5, 0.7, 7.5), Vector3(-3, 6.5, 0), 56, 62, 0.08); S.em(i + 0.5, func(): Som.toca("tensao"))
		S.faz(i + 0.1, 0.95, func(u: float): m.position = Vector3(-3, 6.8 + e * u, 0); m.scale = Vector3.ONE * maxf(0.01, e * ease(u, 0.6)) * (1 + sin(u * 60) * 0.02); h.position = m.position; h.scale = m.scale * 2.0; _faisca(m.position + Vector3(randf_range(-7, 7), randf_range(-5, 5), randf_range(-5, 5)), S.c, 1, 2, 0.6, 0.4)); S.em(i + 1.08, func(): S.fixa_a = ""; S.a.corpo.atacar("chop", 0.6, 0.16); Som.toca("vento"))
		S.faz(i + 1.18, f - i - 1.18, func(u: float): m.position = Vector3(-3, 6.8 + e, 0).lerp(Vector3(3, e * 0.7, 0), u * u); h.position = m.position); S.plano(i + 1.1, 0.5, Vector3(9.5, 1.2, 6), Vector3(9, 1.0, 5), Vector3(0, 5, 0), 60, 56, -0.12); S.tira(f + 0.02, m); S.tira(f + 0.02, h)
	else:
		var cs := [Color("e0a860"), S.c, Color("7ac0e0"), Color("f4f0e8"), S.d, Color("d86a5a"), Color("90e0a0"), Color("c090ff")]; if p == "yin": cs = [Color("f6f6f6"), Color("181820")]
		elif p == "nucleo": cs = [Color("8d7f74"), Color("6a5e56"), Color("a09284")]
		for k in n: var m := S.de_luz(S.peca("bola" if p != "nucleo" else "pedra"), cs[k % cs.size()], 1.0, 0.0); if p == "nucleo": m.material_override = S._mat
		for k in n: var m: MeshInstance3D = S._pecas.get_child(S._pecas.get_child_count() - n + k); S.faz(i + 0.1 + k * 0.04, f - i - 0.1 - k * 0.04, func(u: float): var g := k * TAU / n + u * u * 12; var r := 9.5 * (1 - u * u * u); m.position = Vector3(3 + cos(g) * r, 4.6 + sin(g * 1.0 + k) * r * 0.28, sin(g) * r); m.scale = Vector3.ONE * (1.0 + (k * 7 % 5) * 0.28 if p != "yin" else 2.6) * minf(1, u * 5)); S.tira(f, m)
		if p == "nucleo": var m := S.de_luz(S.peca("bola"), S.c, 0.95, 0.4); S.faz(i + 0.3, f - i - 0.3, func(u: float): m.position = S.pv + Vector3(0, 0.0 if S.modo != "pe" else 3.2, 0); m.scale = Vector3.ONE * (0.5 + u * 3.4) * (1 + sin(u * 50) * 0.05)); S.tira(f, m)
		S.leva(i + 0.4, 0.6, Vector3(3, 5, 0), 0.7, 0, Vector3(1, 3, 1)); S.plano(i, 0.8, Vector3(-3, 3, 14), Vector3(5, 4, 14), Vector3(2, 4.4, 0), 56, 54, 0.1); S.plano(i + 0.8, 0.75, Vector3(7, 9, 11), Vector3(4, 5, 8), Vector3(3, 4.8, 0), 54, 44, -0.12); S.em(f - 0.7, func(): Som.toca("tensao"))
	S.impacto(f, "impacto"); S.em(f + 0.02, func():
		Som.toca("explosao"); S.clarao = 1.0; var o := S.pv + (Vector3(0, 3, 0) if S.modo == "pe" else Vector3.ZERO); for k in 3: S.L.fx.novo(Efeitos.F.bola, [Color.WHITE, S.c, S.d][k], 0.7 + k * 0.12, func(m: Node3D, u: float, s: ShaderMaterial): m.position = _o(o); m.scale = Vector3.ONE * (1 + (9 + k * 2) * ease(u, 0.3)); s.set_shader_parameter("alfa", (1.0 - u) * 0.7), 0, 0.7, 0.6)
		_faisca(o, S.c, 60, 40, 1.2, 1.1); _anel(3, 0, 26, S.c, 0.7); S.solta(Vector3(13, 17, 3), Vector3(3, 3, -8)); S.treme(1.3)); S.plano(f + 0.13, 0.95, Vector3(-6, 1.6, 12), Vector3(-8, 2.4, 15), Vector3(3, 5, 0), 58, 56, 0.06); return f + 1.15


func _estrelas(i: float, _p: String, n: int) -> float:  # liga os pontos de uma constelação
	S.em(i, func(): S.fixa_a = "conjura"; Som.toca("ganhou")); S.plano(i, 0.5, Vector3(3, 2, 3), Vector3(2.6, 2, 2.6), "A", 44, 40, 0.1); var ps := []; for k in n: var g := k * TAU * 2 / n + PI / 2; ps.append(Vector3(3 + cos(g) * (5.4 if k % 2 else 4.4), 5 + sin(g) * 4.2, 1.0 * sin(k * 2.0)))
	for k in n:
		var q := i + 0.5 + k * 0.1; var de: Vector3 = ps[k]; var at: Vector3 = ps[(k + 1) % n]; var m := S.de_luz(S.peca("placa"), Color.WHITE, 1.0, 0.6, 3); S.em(q, func(): Som.toca("tique", 0.6)); S.faz(q, 1.9 - k * 0.1, func(u: float): m.position = de; m.scale = Vector3.ONE * (0.9 + 0.3 * sin(u * 30 + k)))
		var w := S.de_luz(S.peca("tubo"), S.c.lightened(0.3), 0.95, 0.6); S.faz(q, 0.1, func(u: float): var v := (at - de) * maxf(u, 0.02); w.transform = Transform3D(Basis(Quaternion(Vector3.UP, v.normalized())) * Basis.from_scale(Vector3(0.09, v.length(), 0.09)), de + v * 0.5)); S.em(q + 0.05, func(): S.acerto(); S.pv.x = 3.0; S.L.fx.linha(_o(Vector3(3, 3.2, 0)), k * 1.4, 7, S.c, 0.2, 0.2))
	S.plano(i + 0.5, n * 0.1, Vector3(2, 4, 14), Vector3(3, 4.6, 13), Vector3(3, 5, 0), 54, 50, 0.05); var f := i + 0.75 + n * 0.1; S.leva(i + 0.9, 0.5, Vector3(3, 5, 0), 0.7); S.some(f - 0.1, Vector3(-1, 0, 0)); S.em(f, func(): S.fixa_a = "contra"); S.plano(f, 0.35, Vector3(3, 3.4, 2.4), Vector3(2.6, 3.4, 2.0), "A", 36, 30, -0.05); var z := f + 0.5; S.em(z - 0.1, func(): S.fixa_a = ""; S.a.corpo.atacar("slR", 0.6, 0.1)); S.anda(z - 0.04, 0.08, Vector3(7, 0, 0)); S.impacto(z, "impacto", S.c.lightened(0.5)); S.plano(z - 0.05, 1.2, Vector3(1, 3, 13), Vector3(0, 3.6, 15), Vector3(3, 5, 0), 54, 54, 0.06)
	S.em(z + 0.02, func():
		Som.toca("explosao"); for q in ps: _faisca(q, S.c, 9, 20, 0.9, 1.1, 4); S.L.fx.estrela(_o(q), Color.WHITE, 5, 0.4)
		S.L.fx.clarao(_o(Vector3(3, 5, 0)), S.c, 30, 0.6); S.solta(Vector3(3, 14, 4), Vector3(4, 4, 0))); return z + 1.15


func _buraco(i: float, p: String, n: int) -> float:  # buraco negro
	var cor := Color("05030a") if p != "branco" else Color.WHITE; var o := Vector3(5.5, 6.5, -1); S.em(i, func(): S.fixa_a = "carga"; Som.toca("tensao")); S.plano(i, 0.55, Vector3(3, 1.6, 3), Vector3(2.4, 1.4, 2.6), "A", 48, 42, 0.12); S.golpe(i + 0.62, "thr", true, false); var f := i + 1.9; var m := S.de_luz(S.peca("bola"), cor, 1.0, 0.0)
	S.faz(i + 0.6, f - i - 0.6, func(u: float): var e := 3.6 * ease(minf(1, u * 3), 0.4) * (1.0 - smoothstep(0.88, 1.0, u)); m.position = o; m.scale = Vector3.ONE * maxf(0.01, e) * (1 + sin(u * 40) * 0.03)); S.tira(f, m)
	for k in 4: var w := S.de_luz(S.peca("chao"), [S.c, S.d, Color.WHITE, S.c][k], 0.9, 0.5, 5 if k % 2 else 2); S.faz(i + 0.65, f - i - 0.65, func(u: float): w.position = o; w.basis = Basis.from_euler(Vector3(0.5 + k * 0.12, u * 14, 0.35 - k * 0.1)); w.scale = Vector3.ONE * maxf(0.01, (9.5 - k * 1.4) * ease(minf(1, u * 3), 0.5) * (1.0 - smoothstep(0.85, 1.0, u))); (w.material_override as ShaderMaterial).set_shader_parameter("k", 0.3)); S.tira(f, w)
	for k in 12: var w := S.peca("pedra"); var g := k * 2.4; S.faz(i + 0.8 + k * 0.04, 0.8, func(u: float): var r := (1 - u * u) * 9; w.position = o + Vector3(cos(g + u * 6) * r, -5 * (1 - u) + sin(k) * 2 * (1 - u), sin(g + u * 6) * r); w.rotation = Vector3(u * 9, g, u * 6); w.scale = Vector3.ONE * 0.6 * (1.02 - u))
	S.plano(i + 0.6, 0.7, Vector3(-3, 2.0, 11), Vector3(0, 2.6, 12), Vector3(3.5, 4.8, 0), 56, 56, -0.1); S.em(i + 0.75, func(): S.linhas = 0.5; S.treme(0.6)); S.leva(i + 0.95, 0.85, o, 2.2, 0, Vector3(0, 11, 4)); S.faz(i + 1.4, 0.45, func(k: float): S.v.no.scale = Vector3.ONE * S.v.tam; S.tinge(S.v, cor, k)); S.plano(i + 1.3, 0.6, Vector3(-1, 5, 9), Vector3(2, 6, 7), o, 52, 40, 0.2); S.em(i + 1.82, func(): S.v.no.visible = false; S.linhas = 0.0)
	S.impacto(f, "impacto", S.c.lerp(Color.WHITE, 0.4)); S.em(f + 0.02, func():
		Som.toca("explosao"); S.L.fx.clarao(_o(o), S.c, 30, 0.6); _faisca(o, S.c, 60, 36, 1.0, 1.1); _faisca(o, Color.WHITE, 20, 28, 0.8); S.v.no.visible = true; S._tinta.erase(S.v); S.solta(Vector3(-6, 6, 9), Vector3(6, 2, 4)); S.treme(1.2)
		for k in n + 1: _anel(5.5, 0, 14 + k * 6, S.c if k % 2 == 0 else S.d, 0.6)); S.plano(f + 0.13, 0.9, Vector3(-5, 2, 12), Vector3(-6, 2.6, 13.5), Vector3(3, 5, 0), 56, 52); return f + 1.1


func _asas(i: float, p: String, n: int) -> float:  # asas que se abrem e se fecham
	var cor: Color = {"negra": Color("1c1624"), "branca": Color("fffaf0")}.get(p, S.c); var pav := p == "pavao"; S.em(i, func(): S.fixa_a = "conjura"; Som.toca("carga")); S.aura(i, 0.7); S.plano(i, 0.95, Vector3(3.5, 1.4, 5), Vector3(6.0, 2.0, 8.5), Vector3(-3, 4.6, 0), 52, 54, 0.05); var l: Array = []; var f := i + 1.65
	for k in n if pav else 2:
		var m := S.peca("asa" if not pav else "cauda", cor, S.d if p != "negra" else Color("6a4a90")); l.append(m); var s := -1 if k % 2 else 1; var g := (k - (n - 1) * 0.5) * 0.36
		S.faz(i + 0.15, 0.75, func(u: float): var e := ease(minf(1, u * 1.6), 0.4); m.position = Vector3(-3.6, 3.4 if not pav else 0.6, 0); m.basis = (Basis(Vector3.UP, PI / 2 + s * 0.4 + sin(u * 9) * 0.12 * s) * Basis.from_scale(Vector3(-s, 1, 1) * maxf(0.01, e * 1.5))) if not pav else (Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, g * e) * Basis.from_scale(Vector3.ONE * maxf(0.01, e))))
		S.faz(i + 1.0, 0.6, func(u: float): var q := u * u; m.position = Vector3(-3.6, 3.4 if not pav else 0.6, 0).lerp(Vector3(1.4, 3.2, 0) if not pav else Vector3(-0.6, 0.6, 0), q); m.basis = (Basis(Vector3.UP, PI / 2 - s * (0.4 * (1 - q) - q * 1.15) * -1.0) * Basis.from_scale(Vector3(-s, 1, 1) * 1.5)) if not pav else (Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, g * (1 - q)) * Basis(Vector3.RIGHT, q * 1.0)))
	S.plano(i + 0.95, 0.65, Vector3(4, 6.5, 11), Vector3(3, 4, 9.5), Vector3(1.8, 3.8, 0), 54, 48, -0.1); for k in 5: S.em(i + 1.1 + k * 0.09, func(): S.acerto(); S.pv.x = 3.0)
	S.em(f - 0.1, func(): S.fixa_a = ""; S.a.corpo.atacar("dbl", 0.6, 0.1)); S.impacto(f, "impacto", cor.lerp(Color.WHITE, 0.3)); S.em(f + 0.02, func():
		for m in l: m.hide()
		Som.toca("explosao", 0.8); S.solta(Vector3(9, 19, 0), Vector3(3, 6, -3)); for k in 5: _faisca(Vector3(3, 2 + k, 0), cor if k % 2 else S.c, 14, 16, 0.9, 1.6, 5)
		_pilar(3, 0, 4, 60, S.c if p != "branca" else Color("fff0c0"), 0.9)); S.plano(f + 0.13, 0.95, Vector3(-5, 1.8, 10), Vector3(-6, 2.6, 12), Vector3(2.4, 5, 0), 56, 52, 0.06); return f + 1.15


# ---------- armas ----------
func _volta(i: float, _p: String, n: int) -> float:  # arremesso que vai e volta
	S.plano(i, 0.45, Vector3(-6, 3.4, 3), Vector3(-5.6, 3.6, 2.6), Vector3(2, 3.4, 0), 46, 42, 0.08); S.em(i, func(): S.a.corpo.atacar("thr", 0.6, 0.35)); var m := S.copia_arma(); var f := i + 0.4; S.em(f, func(): Som.toca("vento"); S.linhas = 0.4)
	for k in n * 2: # laçadas: cada passada acerta
		var q := f + k * 0.26; var g := k * 2.2; S.faz(q, 0.26, func(u: float): var w := (u + k) * PI; var r := 7.5 * absf(cos(w)); m.position = Vector3(3, 3.2, 0) + Vector3(-cos(g) if k else -1.0, 0.12 * sin(g * 3), sin(g) if k else 0.0).lerp(Vector3(cos(g * 1.0 + 0.6), 0.1, -sin(g + 0.6)), u) * r; m.rotation = Vector3(0, u * 16 + k, PI / 2 * 0.9); m.scale = Vector3.ONE * 3.6; _faisca(m.position, S.c, 1, 2, 0.4, 0.3)); S.em(q + 0.13, func(): S.acerto(true); S.pv = Vector3(3, 0, 0); S.L.fx.corte(_o(Vector3(3, 3.2, 0)), g, 9, S.c, randf_range(-0.8, 0.8)))
	var z := f + n * 0.52; S.plano(f, n * 0.26, Vector3(2, 8, 11), Vector3(4, 4, 11), Vector3(3, 3.2, 0), 54, 50, -0.1); S.plano(f + n * 0.26, n * 0.26, Vector3(-2, 2, 9), Vector3(1, 1.6, 9), Vector3(3, 3.6, 0), 54, 48, 0.12)
	S.faz(z, 0.2, func(u: float): m.position = Vector3(3, 3.2, 0).lerp(Vector3(-2.6, 4.2, 0), u); m.rotation.y = u * 14); S.tira(z + 0.2, m); S.em(z + 0.2, func(): Som.toca("bloqueio"); S.fixa_a = "contra"; S.linhas = 0.0); S.plano(z + 0.05, 0.4, Vector3(1.0, 3.8, 3.4), Vector3(0.6, 3.8, 3.0), "A", 40, 34); S.anda(z + 0.5, 0.12, Vector3(0.4, 0, 0)); S.plano(z + 0.48, 0.3, Vector3(4, 2, 8), Vector3(4, 2, 7), "M", 50, 46, 0.1); _bate(z + 0.66, "slR"); S.em(z + 0.68, func(): S.solta(Vector3(20, 15, 0), Vector3(0, 5, -9)); _faisca(Vector3(3, 3.2, 0), S.c, 36, 28, 0.9)); S.plano(z + 0.8, 0.8, Vector3(-5, 2.4, 7), Vector3(-6, 2.8, 8), Vector3(4, 4.4, 0), 52, 48); return z + 1.6


func _laminas(i: float, p: String, n: int) -> float:  # cercado de lâminas
	S.em(i, func(): S.fixa_a = "conjura"; Som.toca("carga")); S.aura(i, 0.6); S.plano(i, 0.5, Vector3(3, 1.6, 3), Vector3(2.6, 1.4, 2.6), "A", 48, 42, 0.1); var l: Array = []; var f := i + 1.35
	for k in n:
		var m := S.copia_arma() if p != "talisma" else S.peca("talisma", S.c, S.d); if p == "luz": S.de_luz(m, S.c.lightened(0.3), 0.95, 0.35)
		l.append(m); var g := k * TAU / n; var y := 6.5 + (3.4 if k % 2 else 0.0); var de := Vector3(3 + cos(g) * 7.5, y, sin(g) * 7.5); var at := Vector3(3 + cos(g) * 1.2, 3.0 + (k % 3) * 0.5, sin(g) * 1.2); var e := 4.2 if p != "talisma" else 1.3
		S.em(i + 0.45 + k * 0.045, func(): Som.toca("tique", 0.5); _faisca(de, S.c, 4, 6, 0.6)); S.faz(i + 0.45 + k * 0.045, f - i - 0.45 - k * 0.045, func(u: float): m.position = de + Vector3(0, sin(u * 6 + k) * 0.2, 0); m.basis = _dir(de, at) * Basis(Vector3.BACK, u * 5); m.scale = Vector3.ONE * e * minf(1, u * 6)); S.faz(f + k * 0.045, 0.1, func(u: float): m.position = de.lerp(at + (de - at).normalized() * 3.0, u); m.basis = _dir(de, at); m.scale = Vector3.ONE * e); S.em(f + 0.09 + k * 0.045, func(): S.acerto(); S.pv = Vector3(3, 0, 0))
	S.plano(i + 0.5, 0.85, Vector3(-4, 12, 9), Vector3(1, 9, 12), Vector3(3, 4, 0), 56, 54, -0.08); S.em(f - 0.15, func(): S.fixa_a = ""; S.a.corpo.atacar("chop", 0.7, 0.2)); S.plano(f - 0.02, 0.2 + n * 0.045, Vector3(0, 2.4, 9.5), Vector3(4, 2.2, 9), Vector3(3, 3.6, 0), 52, 46, 0.1); var z := f + 0.4 + n * 0.045
	S.impacto(z, "quebra", S.c.lerp(Color.WHITE, 0.5)); S.em(z + 0.02, func():
		Som.toca("impacto"); for m in l: _faisca(m.position, S.c, 5, 18, 0.9, 0.9); m.hide()
		_pilar(3, 0, 4, 60, S.c, 0.8); _boom(S.t); S.solta(Vector3(5, 21, 2), Vector3(3, 7, 0))); S.plano(z + 0.13, 0.9, Vector3(-5, 1.6, 10), Vector3(-6, 2.2, 12), Vector3(3, 5, 0), 56, 52); return z + 1.1


func _gigante(i: float, p: String, n: int) -> float:  # um espírito gigante pisa ou esmurra
	S.em(i, func(): S.fixa_a = "carga"; Som.toca("carga")); S.aura(i, 0.8); S.plano(i, 1.0, Vector3(6, 0.9, 7), Vector3(9, 0.9, 10), Vector3(-4, 8, -2), 56, 66, 0.06); var f := i + 1.75
	for k in n if p == "tambor" else 0: var m := S.peca("tambor", S.d, S.c); var z := (k - (n - 1) * 0.5) * 6.0; S.faz(i + 0.1, 0.25, func(u: float): m.position = Vector3(1 + z, -4 + u * 6.4, -9); m.rotation = Vector3.ZERO; m.scale = Vector3.ONE * 1.0); for q in 5: S.em(i + 0.25 + q * 0.28 + (k % 2) * 0.14, func(): m.scale = Vector3.ONE * 1.12; S.faz(S.t, 0.12, func(u: float): m.scale = Vector3.ONE * (1.12 - 0.12 * u)); if k < 2: Som.toca("queda", 0.7); S.treme(0.45))
	S.em(i + 0.3, func():
		var s := ShaderMaterial.new(); s.shader = load("res://assets/shaders/efeito.gdshader"); s.set_shader_parameter("cor", S.c); s.set_shader_parameter("alfa", 0.8); s.set_shader_parameter("brilho", 0.3); var m := S.L.congelar(S.a, s); S._pecas.add_child(m); Som.toca("tensao")
		S.faz(i + 0.3, 0.7, func(u: float): var e := ease(u, 0.4) * 4.2; m.position = Vector3(-8, -8 * (1 - ease(u, 0.4)), -2); m.basis = Basis(Vector3.UP, PI / 2); m.scale = Vector3.ONE * maxf(0.01, e)); S.faz(f - 0.35, 0.35, func(u: float): var q := u * u; m.position = Vector3(-8, sin(u * PI) * 9, -2).lerp(Vector3(0.5, 0, 0), q); m.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, q * 0.7)); S.tira(f + 0.45, m))
	S.plano(i + 1.05, 0.7, Vector3(10, 1.0, 7), Vector3(9, 0.8, 5), Vector3(-1, 9, 0), 64, 66, -0.12); S.em(f - 0.15, func(): S.fixa_a = ""; S.a.corpo.atacar("chop", 0.7, 0.15)); S.impacto(f); _boom(f + 0.02, 3, 0, 30); S.em(f + 0.02, func(): Som.toca("explosao"); S.treme(1.5); S.solta(Vector3(9, 20, 8), Vector3(6, 3, -4)); for k in 6: _faisca(Vector3(3 + cos(k) * 3, 0.5, sin(k) * 3), S.c if p == "vapor" else Color("d9bd88"), 9, 22, 1.4, 1.0)); S.plano(f + 0.13, 0.9, Vector3(-3, 3, 16), Vector3(-5, 4, 18), Vector3(2, 6, 0), 58, 56, 0.05); return f + 1.1


func _crava_bandeiras(i: float, n: int) -> void:
	for k in n: var m := S.peca("pedra"); m.mesh = _pano(); var g := k * TAU / maxf(1, n) + 0.5; var o := Vector3(3 + cos(g) * 5.5, 0, sin(g) * 5.5) if n > 1 else Vector3(5.6, 0, -1.5); S.faz(i + k * 0.09, 0.2, func(u: float): m.position = o + Vector3(0, 26 * (1 - u * u), 0); m.rotation = Vector3(0, -g * 0.3, sin(k * 2.0) * 0.08); m.scale = Vector3.ONE * (0.95 if n > 1 else 1.4)); S.em(i + 0.2 + k * 0.09, func(): _anel(o.x, o.z, 5, S.c, 0.35); _faisca(o, Color("d9bd88"), 7, 12, 0.8, 0.5); Som.toca("pancada", 0.8); S.treme(0.4))
func _bandeira(i: float, _p: String, n: int) -> float:  # estandartes cravados em volta
	S.em(i, func(): S.fixa_a = "carga"; Som.toca("vitoria", 0.6)); S.plano(i, 0.5, Vector3(3, 1.2, 3), Vector3(2.6, 1.0, 2.6), "A", 50, 44, 0.1); _crava_bandeiras(i + 0.45, n); S.plano(i + 0.5, 0.5 + n * 0.09, Vector3(-5, 9, 12), Vector3(0, 6, 13), Vector3(3, 4, 0), 56, 54, -0.08)
	var f := i + 1.15 + n * 0.09; S.em(f - 0.25, func(): S.fixa_a = "dash"; S.linhas = 0.8); S.plano(f - 0.3, 0.3, Vector3(-9, 2.4, 3), Vector3(-7, 2.6, 2.4), Vector3(3, 3.2, 0), 48, 56, 0.08); S.anda(f - 0.12, 0.12, Vector3(0.2, 0, 0)); _bate(f, "thr" if n > 1 else "slR"); S.em(f + 0.02, func(): S.linhas = 0.0; S.solta(Vector3(22, 12, 0), Vector3(0, 2, -8)); S.L.fx.linha(_o(Vector3(0, 3.2, 0)), PI / 2, 26, S.c, 1.2, 0.5); _faisca(Vector3(3, 3.2, 0), S.c, 34, 26, 0.9)); S.plano(f + 0.13, 0.9, Vector3(-4, 1.4, 6.5), Vector3(-5, 1.6, 7.5), Vector3(3, 5.4, 0), 56, 52, -0.06); return f + 1.1


func _atropela(i: float, _p: String, n: int) -> float:  # investida que atravessa pedras
	S.em(i, func(): S.fixa_a = "contra" if n == 0 else ""; S.marcas(6.0); Som.toca("carga")); S.aura(i, 0.4); S.plano(i, 0.55, Vector3(3.6, 1.4, 2.6), Vector3(3.0, 1.2, 2.2), "A", 48, 42, 0.12); var f := i + 0.75; S.em(i + 0.5, func(): S.linhas = 1.0; S.vel_a = 1.0; S.fixa_a = "dash" if n == 0 else ""; Som.toca("dash")); S.anda(i + 0.52, 0.23, Vector3(3.8, 0, 0), 1.6); S.plano(i + 0.52, 0.3, Vector3(9, 2, 7), Vector3(10, 2, 6), "M", 54, 50, -0.1)
	S.em(f - 0.08, func(): S.vel_a = 0.0; S.fixa_a = ""; S.a.corpo.atacar("thr", 1.4, 0.08)); S.em(f, func(): S.acerto(true); S.marcas(0); S.pa = Vector3(-12, 0, 0); S.pv = Vector3(-9.6, 3, 0); S.rag = null; S.pendura()); S.faz(f + 0.02, 0.95, func(k: float): S.pa = Vector3(-12 + k * 28, 0, 0); S.pv = S.pa + Vector3(2.6, 3.2, 0); _faisca(S.pa, Color("d9bd88"), 2, 9, 0.9, 0.4)); S.plano(f + 0.02, 0.95, Vector3(2.5, 0.8, 8.5), Vector3(1.0, 0.2, 7.5), "M", 56, 52, 0.08, true)
	for k in 3: var m := S.peca("coluna", Color("8d7f74"), S.c); var x := -3.0 + k * 7.0; S.em(f, func(): m.position = Vector3(x, 5, 0); m.scale = Vector3.ONE * 0.55); S.em(f + 0.02 + (x + 9.0) / 28.0 * 0.95, func(): m.hide(); S.acerto(true); Som.toca("quebra"); Som.toca("explosao", 0.7); for q in 4: _faisca(Vector3(x, 1 + q * 1.6, 0), Color("8d7f74"), 10, 24, 1.6, 0.8))
	var z := f + 1.05; S.impacto(z); S.em(z + 0.02, func(): S.linhas = 0.0; S.solta(Vector3(30, 14, 0), Vector3(0, 0, -10)); _boom(S.t, S.pv.x)); S.plano(z + 0.13, 0.85, Vector3(9, 1.4, 6), Vector3(8, 1.8, 7.5), Vector3(19, 5, 0), 54, 50, -0.06); return z + 1.0


func _julgamento(i: float, _p: String, _n: int) -> float:  # lâmina de luz até o céu
	S.em(i, func(): S.fixa_a = "carga"; Som.toca("tensao"); S.tinge(S.a, S.c, 0.25)); S.aura(i, 1.0); var m := S.copia_arma(); S.de_luz(m, Color("fff6c8"), 0.95, 0.35); var h := S.de_luz(S.peca("tubo"), S.c, 0.9, 0.6, 4); var f := i + 1.7
	var angulo := func(k: float) -> Basis: return Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, -PI / 2 + k * (PI / 2 + 0.05))
	S.faz(i + 0.2, 1.1, func(u: float): var e := 4 + 26 * ease(u, 2.0); m.position = Vector3(-3, 5, 0); m.basis = angulo.call(0.0); m.scale = Vector3(e * 0.35, e * 0.35, e); h.position = Vector3(-3, 22, 0); h.scale = Vector3(1.6 * u, 34, 1.6 * u)); S.plano(i, 1.15, Vector3(3, 0.9, 5), Vector3(7, 0.8, 11), Vector3(-3, 8, 0), 56, 68, 0.06); S.em(i + 1.2, func(): S.linhas = 0.7; Som.toca("raro", 0.6))
	S.em(f - 0.3, func(): S.fixa_a = ""; S.a.corpo.atacar("chop", 0.8, 0.3); h.visible = false); S.faz(f - 0.22, 0.22, func(u: float): m.basis = angulo.call(u * u); m.scale = Vector3(10, 10, 30); m.position = Vector3(-3, 5 - u * 3, 0)); S.plano(f - 0.3, 0.45, Vector3(12, 2, 9), Vector3(11, 1.6, 8), Vector3(0, 7, 0), 60, 56, -0.1); S.impacto(f, "impacto", Color("fff4c8")); S.tira(f + 0.35, m); S.tira(f, h)
	S.em(f + 0.02, func(): S.linhas = 0.0; Som.toca("explosao"); S.solta(Vector3(5, 17, 5), Vector3(5, 3, 0))); for k in 10: S.em(f + 0.02 + k * 0.03, func(): var x := -1.0 + k * 2.4; _pilar(x, 0, 2.4, 60, S.c if k % 2 else Color.WHITE, 0.7); S.treme(0.9))
	S.plano(f + 0.13, 0.95, Vector3(-7, 3, 7), Vector3(-9, 4.4, 9), Vector3(4, 5, 0), 58, 56, 0.05); return f + 1.15


func _relogio(i: float, _p: String, n: int) -> float:  # o tempo para e os golpes se acumulam
	var m := S.peca("relogio", S.c, Color("fff2d0")); var h := [S.peca("ponteiro", Color("241318"), S.c), S.peca("ponteiro", Color("241318"), S.c)]; S.em(i, func(): S.fixa_a = "conjura"; Som.toca("gongo", 0.6)); S.faz(i, 0.35, func(u: float): m.position = Vector3(1, 7, -9); m.scale = Vector3.ONE * 1.2 * ease(u, 0.4))
	S.faz(i, 0.9, func(u: float): for q in 2: h[q].position = Vector3(1, 7, -8.9); h[q].rotation.z = -(u - 1) * (30 if q else 6) + q * 2.0; h[q].scale = Vector3.ONE * (0.9 if q == 0 else 1.15)); S.plano(i, 0.9, Vector3(1, 3, 12), Vector3(1, 3.6, 11), Vector3(1, 5, -4), 56, 52); for k in 5: S.em(i + 0.1 + k * 0.16, func(): Som.toca("tique"))
	S.em(i + 0.9, func(): S.clipe_v = "Hit_Head"; S.ritmo_v = 0.0; S.tinge(S.v, Color("8d8890"), 0.7); S.clarao = 0.6; Som.toca("parry", 0.7); S.fundo(S.t, 6, Color("5a5660")))
	for k in n: S.em(i + 1.0 + k * 0.08, func(): var g := k * 2.4; S.vulto(0.9); S.pa = Vector3(3 + cos(g) * 2.8, 0, sin(g) * 2.8); S.olha(); S.a.corpo.atacar(["slR", "slL", "chop", "upper"][k % 4], 0.14, 0.03); Som.toca("vento", 0.6); S.L.fx.corte(_o(Vector3(3, 3.2, 0)), g, 7, Color.WHITE, randf_range(-1, 1), 1, 1.2))
	var f := i + 1.45 + n * 0.08; S.plano(i + 0.95, n * 0.08 + 0.1, Vector3(-3, 3, 10), Vector3(6, 3.4, 10), Vector3(3, 3.4, 0), 50, 46, 0.08); S.em(f - 0.35, func(): S.pa = Vector3(-3, 0, 1); S.olha(); S.ya += PI; S.clipe_a = "Pose_Heroi"); S.plano(f - 0.35, 0.35, Vector3(-3.4, 3.6, 3.0), Vector3(-3.6, 3.6, 2.8), "A", 42, 40); S.em(f - 0.1, func(): Som.toca("tique"))
	S.em(f, func(): S._tinta.erase(S.v); S._volta_cor(); S.fundo(S.t, 1)); S.plano(f, 1.3, Vector3(0, 2.4, 11), Vector3(-1, 3, 12), Vector3(2, 4.6, -2), 54, 52, -0.06); for k in n: S.em(f + 0.01 + k * 0.035, func(): S.acerto(k % 3 == 0); S.pv.x = 3.0; S.L.fx.corte(_o(Vector3(3, 3.2, 0)), k * 2.4, 9, S.c, randf_range(-1, 1)))
	S.faz(f, 1.2, func(u: float): h[1].rotation.z = 2.0 - u * 40); S.impacto(f + 0.42); S.em(f + 0.44, func(): S.solta(Vector3(12, 22, 0), Vector3(0, 6, -7)); _faisca(Vector3(3, 3.2, 0), S.c, 50, 30, 1.0); Som.toca("explosao")); return f + 1.35


func _universo(i: float, p: String, n: int) -> float:  # o próprio espaço racha
	S.em(i, func(): S.fixa_a = "carga"; Som.toca("tensao"); S.fundo(S.t, 10, Color("050308"))); S.aura(i, 1.0); S.plano(i, 0.95, Vector3(3.2, 3.4, 3), Vector3(1.8, 4.2, 1.6), "A", 42, 30, 0.08); S.em(i + 0.15, func(): S.linhas = 0.5); var f := i + 1.2; S.anda(f - 0.12, 0.1, Vector3(0.4, 0, 0)); S.plano(f - 0.14, 0.3, Vector3(2, 3.2, 9), Vector3(2, 3.2, 8), "M", 48, 44, -0.08)
	S.em(f - 0.12, func(): S.fixa_a = ""; S.a.corpo.atacar("jabR", 1.4, 0.12)); S.impacto(f, "impacto", S.d.lerp(Color.WHITE, 0.4)); S.em(f + 0.02, func(): S.linhas = 0.0; S.trinca = 0.0; Som.toca("quebra")); S.faz(f + 0.02, 0.8, func(k: float): S.trinca = k); S.em(f + 0.03, func(): S.ritmo_v = 0.0; S.clipe_v = "Hit_Chest"); for k in 4: S.em(f + 0.15 + k * 0.17, func(): Som.toca("quebra", 0.8); S.treme(0.6))
	S.fundo(f + 0.15, 1 if n == 0 else 9, S.d, Color("050308")); if p == "ouro": S.faz(f + 0.2, 0.6, func(k: float): S.tinge(S.v, S.d, k))
	S.plano(f + 0.13, 0.85, Vector3(3, 2.0, 11), Vector3(2, 1.6, 14), Vector3(2.4, 4, 0), 52, 60); var z := f + 1.0; S.impacto(z, "explosao"); S.em(z + 0.02, func():
		S.trinca = -1.0; Som.toca("impacto"); Som.toca("quebra"); S.clarao = 1.0; S.L.fx.clarao(_o(Vector3(3, 4, 0)), S.d, 34, 0.7); for k in 4: _anel(3, 0, 16 + k * 7, S.d if k % 2 else Color.WHITE, 0.8)
		for k in 3: _pilar(3, 0, 6 - k * 1.6, 90, [S.d, Color.WHITE, S.c][k], 0.9)
		_faisca(Vector3(3, 4, 0), S.d, 70, 44, 1.3, 1.3); S.treme(1.6); S.solta(Vector3(20, 26, 4), Vector3(4, 6, -9)))
	for k in 16: var w := S.peca("cristal", S.d if k % 2 else Color("1a1424"), Color.WHITE); var g := k * 2.4; S.faz(z + 0.02, 1.2, func(u: float): w.position = Vector3(3 + cos(g) * (2 + u * 16), 4 + sin(k * 1.3) * u * 11, sin(g) * (2 + u * 14)); w.rotation = Vector3(u * 8, g, u * 6); w.scale = Vector3.ONE * (0.5 + (k % 3) * 0.3) * (1.02 - u))
	S.plano(z + 0.13, 1.1, Vector3(-6, 2.4, 11), Vector3(-8, 3.4, 15), Vector3(4, 6, 0), 58, 60, 0.06); return z + 1.35
