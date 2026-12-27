class_name Fmt
extends RefCounted
## Números, datas e nomes escritos do mesmo jeito em toda a interface.

const CLIMATES := [["dia", "Dia limpo", "sol"], ["amanhecer", "Amanhecer", "amanhecer"], ["entardecer", "Entardecer", "entardecer"], ["noite", "Noite", "lua"],
	["chuva", "Chuva", "chuva"], ["neblina", "Neblina", "neblina"], ["noite_chuva", "Noite com chuva", "chuva_noite"]]
const KINDS := {"aula": "Aula prática", "simulado": "Simulado de direção", "exame": "Exame de direção", "livre": "Modo livre", "teorico": "Exame teórico"}
const RESULTS := {"concluida": "Concluída", "incompleta": "Não concluída", "aprovado": "Aprovado", "reprovado": "Reprovado",
	"nao_concluido": "Não concluído", "reagendado": "Remarcado", "fim": "Encerrado"}
const TRANSMISSIONS := {"manual": "Manual", "auto": "Automático", "cvt": "Automático CVT", "ev": "Elétrico, sem marchas", "semi": "Semiautomático"}
const ENERGIES := {"gasolina": "Gasolina", "flex": "Flex", "diesel": "Diesel", "hibrido": "Híbrido", "eletrico": "Elétrico"}
## Pictograma das aulas (campo `icon` de data/lessons.json).
const LESSON_ICONS := {"seat": "banco", "clutch": "ladeira", "brake": "freio_mao", "hill": "ladeira", "reverse": "olhar_tras", "parallel": "baliza", "garage": "garagem",
	"park": "estacionar", "cone": "cone", "city": "road", "rain": "chuva", "helmet": "capacete", "check": "prova", "bus": "onibus", "curve": "girar", "stop": "sign",
	"flag": "conquista", "slow": "speed", "narrow": "road", "dodge": "mover", "gear": "gear", "people": "people"}
const VEHICLE_ICONS := {"car": "carro", "moto": "moto", "truck": "caminhao", "bus": "onibus", "articulated": "carreta"}


static func number(value: float, decimals := 0) -> String:
	var whole := absi(int(value)) if decimals > 0 else absi(roundi(value))
	var s := str(whole)
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	out = s + out
	if decimals > 0:
		out = ("%.*f" % [decimals, absf(value)]).get_slice(".", 0)
		out = number(float(out)) + "," + ("%.*f" % [decimals, absf(value)]).get_slice(".", 1)
	return ("-" if value < 0 else "") + out


static func money(value: float) -> String:
	return "R$ " + number(value, 2 if not is_equal_approx(value, roundf(value)) else 0)


static func count(n: int, one: String, many: String) -> String:
	return "%s %s" % [number(n), one if n == 1 else many]


## 95 -> "1 min 35 s"; 4000 -> "1 h 6 min".
static func duration(seconds: float) -> String:
	var s := int(seconds)
	if s < 60:
		return "%d s" % s
	if s < 3600:
		return "%d min" % (s / 60) if s % 60 == 0 else "%d min %d s" % [s / 60, s % 60]
	return "%d h" % (s / 3600) if s % 3600 < 60 else "%d h %d min" % [s / 3600, s % 3600 / 60]


static func clock(seconds: float) -> String:
	var s := maxi(int(ceilf(seconds)), 0)
	return "%02d:%02d" % [s / 60, s % 60]


## Dia do calendário simulado: "Ano 2, dia 14".
static func day(n: int) -> String:
	return "Dia %d" % (n + 1) if n < 365 else "Ano %d, dia %d" % [n / 365 + 1, n % 365 + 1]


static func span(days: int) -> String:
	if days >= 365 and days % 365 == 0:
		return count(days / 365, "ano", "anos")
	if days >= 60:
		return count(ceili(days / 30.0), "mês", "meses")
	return count(days, "dia", "dias")


static func climate(id: String) -> String:
	for c: Array in CLIMATES:
		if c[0] == id:
			return c[1]
	return id


static func climate_icon(id: String) -> String:
	for c: Array in CLIMATES:
		if c[0] == id:
			return c[2]
	return "sol"


static func vehicle_icon(v: Dictionary) -> String:
	return "ciclomotor" if v.get("cat", "") == "ACC" else String(VEHICLE_ICONS.get(v.get("kind", "car"), "carro"))


static func cat_icon(id: String) -> String:
	return {"ACC": "ciclomotor", "A": "moto", "B": "carro", "C": "caminhao", "D": "onibus", "E": "carreta"}.get(id, "carro")


static func cat_title(id: String) -> String:
	return "Categoria %s" % id


## Cor de cada gravidade, sempre junto do nome escrito.
static func gravity_color(g: String) -> Color:
	return {"leve": Color("5b6b73"), "media": Color("8a6100"), "grave": Color("b54708"), "gravissima": Ui.RED}.get(g, Ui.MUTED)


static func points(n: int) -> String:
	return count(n, "ponto", "pontos")


static func lesson_icon(l: Dictionary) -> String:
	return LESSON_ICONS.get(l.get("icon", ""), "volante")


## Nome curto do câmbio, para distinguir opções de veículo.
static func gearbox(v: Dictionary) -> String:
	return TRANSMISSIONS.get(v.get("transmission", ""), "")


## ["Curso teórico", "Exame X"] -> "Curso teórico, exame X".
static func list(items: Array) -> String:
	var out := PackedStringArray()
	for i in items.size():
		var t := String(items[i])
		out.append(t if i == 0 or t.begins_with("CNH") or t.begins_with("Permissão") else t.substr(0, 1).to_lower() + t.substr(1))
	return ", ".join(out)
