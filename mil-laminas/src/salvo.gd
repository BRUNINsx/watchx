extends Node
## Progresso do jogador (autoload Salvo). Grava em dois arquivos: se um se estragar, o outro salva o dia.

signal mudou
signal missao_pronta
const ARQ := "user://progresso.json"
const LADO := "user://progresso.antes.json"
const MISSOES := {
	"kill": ["Derrote # inimigos", [3, 5, 10], [40, 60, 110]], "fin": ["Finalize # com habilidade", [2, 4], [50, 90]], "parry": ["Acerte # parries", [2, 5], [50, 110]],
	"spin": ["Gire # vezes", [15, 40], [30, 70]], "combo": ["Complete # combos de 4", [3, 8], [30, 70]], "streak": ["Faça sequência de #", [3, 5], [60, 120]], "dash": ["Desvie de # golpes com dash", [2, 5], [50, 110]]}
const BOOLS := ["auto", "cam", "snd", "mus", "vib", "left"]

var w := {"punho": {"c": 1, "k": 0}}
var eq := "punho"
var coins := 0; var kills := 0; var score := 0; var spins := 0; var done := 0; var best := 0
var luck := 0.0; var dk := 0.0   ## fim dos bônus, em segundos desde 1970
var auto := false; var cam := true; var snd := true; var mus := true; var vib := true; var left := false
var bs := 1.0; var dif := 1; var tut := 0; var graf := -1; var sens := 1.0
var cenas := 0          ## cenas de finalização: 0 completas, 1 rápidas, 2 desligadas
var del: Array = []     ## raridades que o giro descarta sozinho
var ms: Array = []
var look := {"skin": 0, "cloth": 0, "trim": 0, "pants": 0, "hat": 0, "scarf": 1, "hair": 0}
var rec := {"onda": 0, "duelo": 0}
var teste := false  ## nos testes nada vai para o disco
var _sujo := false
var _t := 0.0


func _ready() -> void:
	for a in [ARQ, LADO]:
		if FileAccess.file_exists(a) and carregar(_ler(FileAccess.get_file_as_string(a))): break
	encher()


func _process(dt: float) -> void:
	_t += dt
	if _t > 2.0: _t = 0.0; gravar()


func _notification(q: int) -> void:
	if q in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]: gravar()


func marcar() -> void: _sujo = true; mudou.emit()


func texto() -> String:
	var o := {}
	for k in ["w", "eq", "coins", "kills", "score", "spins", "done", "best", "luck", "dk", "bs", "dif", "tut", "ms", "look", "rec", "graf", "sens", "cenas", "del", "v"] + BOOLS: o[k] = get(k) if k != "v" else 4
	return JSON.stringify(o)


func gravar() -> void:
	if not _sujo or teste: return
	_sujo = false
	var f := FileAccess.open(ARQ + ".novo", FileAccess.WRITE)
	if f == null: return
	f.store_string(texto()); f.close()
	var d := DirAccess.open("user://")
	if FileAccess.file_exists(ARQ): d.rename(ARQ, LADO)
	d.rename(ARQ + ".novo", ARQ)


static func _num(o: Dictionary, k: String, p: float) -> float:
	var v = o.get(k, p)
	return maxf(0.0, float(v)) if (v is float or v is int) and is_finite(float(v)) else p


static func _ix(v, n: int) -> int: return int(v) if (v is float or v is int) and v >= 0 and v < n else 0


## Aceita só o formato esperado, porque o código de progresso pode ser colado pelo jogador. Entende também o da versão antiga.
func carregar(o) -> bool:
	if not (o is Dictionary) or not (o.get("w") is Dictionary): return false
	for k in ["coins", "kills", "score", "spins", "done", "best"]: set(k, int(minf(_num(o, k, 0), 2e9)))
	for k in ["luck", "dk"]:
		var v := _num(o, k, 0); set(k, v / 1000.0 if v > 1e11 else v)  # a versão antiga guardava em milissegundos
	bs = o.get("bs", 1.0) if o.get("bs", 1.0) in [0.85, 1.0, 1.18] else 1.0
	dif = _ix(o.get("dif", 1), 3); cenas = _ix(o.get("cenas", 0), 3); tut = int(clampf(_num(o, "tut", 99 if kills > 2 else 0), 0, 99)); sens = clampf(_num(o, "sens", 1.0), 0.4, 2.0)
	graf = int(o.graf) if (o.get("graf") is float or o.get("graf") is int) and o.graf >= -1 and o.graf <= 2 else -1
	for k in BOOLS: if o.get(k) is bool: set(k, o[k])
	del = []
	if o.get("del") is Array: for i in o.del: if _ix(i, 5) == i: del.append(int(i))
	ms = []
	if o.get("ms") is Array:
		for m in o.ms:
			if m is Dictionary and MISSOES.has(m.get("k")) and ms.size() < 3 and (int(_num(m, "n", 0)) in MISSOES[m.k][1]): ms.append({"k": m.k, "n": int(m.n), "v": int(_num(m, "v", 0))})
	var l: Dictionary = o.look if o.get("look") is Dictionary else {}
	look = {"skin": _ix(l.get("skin"), 6), "cloth": _ix(l.get("cloth"), 8), "trim": _ix(l.get("trim"), 7), "pants": _ix(l.get("pants"), 6), "hat": _ix(l.get("hat"), 6), "scarf": _ix(l.get("scarf", 1), 2), "hair": _ix(l.get("hair"), 6)}
	var r: Dictionary = o.rec if o.get("rec") is Dictionary else {}
	rec = {"onda": _ix(r.get("onda"), 1000000), "duelo": _ix(r.get("duelo"), 1000000)}
	w = {"punho": {"c": 1, "k": 0}}
	for a in Dados.ARMAS:
		var v = o.w.get(a.id)
		if v is Dictionary:
			var k := int(minf(_num(v, "k", 0), 2e9)); w[a.id] = {"c": int(minf(_num(v, "c", 0), 2e9)), "k": k, "f": v.get("f") == true, "s": v.get("s") == true and k >= 100}
	w.punho.c = 1
	eq = o.get("eq") if o.get("eq") is String and tem(o.eq) else "punho"
	encher(); marcar()
	return true


func ficha(id: String) -> Dictionary:
	if not w.has(id): w[id] = {"c": 0, "k": 0, "f": false, "s": false}
	return w[id]


## Sem isto, um código colado errado encheria o registro de erros.
static func _ler(t: String): var j := JSON.new(); return j.data if j.parse(t) == OK else null


func tem(id: String) -> bool: return Dados.POR_ID.has(id) and w.has(id) and w[id].c > 0
func codigo() -> String: return Marshalls.utf8_to_base64(texto())
func ler_codigo(t: String) -> bool:
	t = t.strip_edges()
	if t.length() < 8 or t.length() > 60000: return false
	var b := Marshalls.base64_to_raw(t)
	return not b.is_empty() and carregar(_ler(b.get_string_from_utf8()))


func sorte() -> float: return 2.0 if luck > Time.get_unix_time_from_system() else 1.0
func dobro() -> bool: return dk > Time.get_unix_time_from_system()


func visual() -> Dictionary:
	return {"pele": Boneco.PELE[look.skin], "roupa": Boneco.ROUPA[look.cloth], "detalhe": Boneco.DETALHE[look.trim], "calca": Boneco.CALCA[look.pants], "chapeu": look.hat, "cabelo": Boneco.CABELO[look.hair]}


func encher() -> void:
	while ms.size() < 3:
		var l := MISSOES.keys().filter(func(q): return not ms.any(func(m): return m.k == q))
		var k: String = l.pick_random(); ms.append({"k": k, "n": MISSOES[k][1].pick_random(), "v": 0})


func paga(m: Dictionary) -> int: return MISSOES[m.k][2][MISSOES[m.k][1].find(m.n)]


func ev(k: String, val := -1) -> void:
	for m in ms:
		if m.k == k and m.v < m.n:
			m.v = m.v + 1 if val < 0 else maxi(m.v, mini(val, m.n))
			if m.v >= m.n: missao_pronta.emit()
			marcar()


func resgatar(i: int) -> int:
	var m: Dictionary = ms[i]
	if m.v < m.n: return 0
	var p := paga(m); coins += p; done += 1; ms.remove_at(i); encher(); marcar(); return p


func girar() -> Dictionary:
	var a := Dados.sortear(sorte()); spins += 1
	var novo := not tem(a.id)
	var r := ficha(a.id)
	if a.rar in del and not r.f and eq != a.id and r.c == 0: novo = false; marcar(); ev("spin"); return {"a": a, "novo": false, "fora": true}
	r.c += 1; best = maxi(best, a.rar); marcar(); ev("spin")
	return {"a": a, "novo": novo, "fora": false}
