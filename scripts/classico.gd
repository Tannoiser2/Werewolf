class_name Classico
extends RefCounted
## Il Narratore della versione classica a più notti: notti e giorni si alternano finché una squadra vince.
## Due regolamenti: Ultimate Werewolf (accuse con il voto della maggioranza dei vivi) e Lupus in Tabula
## (voto dei sospettati, anche dei fantasmi, e ballottaggio fra i due più votati).
## Come Motore, la partita è una coroutine che chiede e aspetta le risposte dei telefoni o dei giocatori finti.

signal domanda(p: int, d: Dictionary)
signal evento(e: Dictionary)
signal cambiato
signal _risposto
signal _fine_giorno

var S := {}
var domande := {}
var _risposte := {}
var _qid := 0
var attendi: Callable
var rng := RandomNumberGenerator.new()
static var _dati := {}

func _init() -> void:
	rng.randomize()

static func dati() -> Dictionary:
	if _dati.is_empty():
		var f := FileAccess.open("res://data/classico.json", FileAccess.READ)
		_dati = JSON.parse_string(f.get_as_text())
	return _dati

static func ruolo(regole: String, id: String) -> Dictionary:
	for r in dati()[regole]["ruoli"]:
		if r["id"] == id:
			return r
	return {}

static func mazzo(regole: String, n: int) -> Array:
	var d: Dictionary = dati()[regole]
	var k := clampi(n, int(d["min"]), int(d["max"]))
	var m: Array = d["mazzi"][str(k)].duplicate()
	while m.size() < n:
		m.append("villager" if regole == "ultimate" else "lt_villico")
	return m.slice(0, n)

# ------------------------------------------------------------------ preparazione
func prepara(gl: Array, mz: Array, regole: String) -> void:
	var carte := mz.duplicate()
	carte.shuffle()
	S = {"modo": "classico", "regole": regole, "n": gl.size(), "g": [], "fase": "rivela", "passo": "", "notte": 0, "giorno": 0,
		"log": [], "storia": [], "dich": {}, "mazzo": mz.duplicate(), "esito": {}, "voto": {}, "nominati": [], "accusatori": [],
		"protetto_prima": -1, "pozioni": {"cura": true, "veleno": true}, "ultimo_linciato": -1, "gufo": -1, "principe_salvo": false,
		"sospetti": [], "pi_usato": false}
	for i in gl.size():
		var x: Dictionary = gl[i]
		S["g"].append({"n": x["n"], "bot": x["bot"], "slot": x.get("slot", -1), "uid": x.get("uid", ""),
			"r": carte[i], "iniz": carte[i], "vivo": true, "svelato": false, "note": [], "fatti": []})
	_diario("Si gioca a %s con %d giocatori." % [dati()[regole]["nome"], gl.size()])

func lupus() -> bool:
	return S["regole"] == "lupus"

func G(i: int) -> Dictionary:
	return S["g"][i]

func nome(i: int) -> String:
	return str(G(i)["n"])

func ruolo_di(i: int) -> String:
	return str(G(i)["r"])

func nome_ruolo(id: String) -> String:
	return str(ruolo(S["regole"], id).get("nome", id))

func arte(id: String) -> String:
	return id if lupus() else str(ruolo(S["regole"], id).get("a", id))

func squadra(i: int) -> String:
	return str(ruolo(S["regole"], ruolo_di(i)).get("squadra", "villaggio"))

func e_lupo(i: int) -> bool:
	return ruolo_di(i) in ["werewolf", "lt_lupo"]

func vivo(i: int) -> bool:
	return bool(G(i)["vivo"])

func vivi() -> Array:
	var l := []
	for i in S["n"]:
		if vivo(i):
			l.append(i)
	return l

func chi_ha(r: String, solo_vivi := true) -> Array:
	var l := []
	for i in S["n"]:
		if ruolo_di(i) == r and (vivo(i) or not solo_vivi):
			l.append(i)
	return l

func lupi_vivi() -> Array:
	var l := []
	for i in vivi():
		if e_lupo(i):
			l.append(i)
	return l

func _diario(t: String) -> void:
	S["log"].append(t)
	if S["log"].size() > 60:
		S["log"] = S["log"].slice(-60)

func _storia(t: String, ev := {}) -> void:
	S["storia"].append(t)
	_film(ev, t)

## il "film" della partita per il replay in 3D: eventi con chi fa cosa a chi
func _film(ev: Dictionary, t := "") -> void:
	if ev.is_empty():
		return
	if not S.has("film"):
		S["film"] = []
	var e := ev.duplicate()
	e["testo"] = t
	S["film"].append(e)

func informa(p: int, testo: String, carte := []) -> void:
	G(p)["note"].append({"t": testo, "c": carte})
	cambiato.emit()

func _fatto(p: int, f: Dictionary) -> void:
	f["n"] = S["notte"]
	G(p)["fatti"].append(f)

func _narra(titolo: String, testo: String) -> void:
	evento.emit({"t": "narra", "titolo": titolo, "testo": testo})

# ------------------------------------------------------------------ domande (come Motore)
func chiedi(p: int, d: Dictionary) -> Array:
	var r := await chiedi_tutti([[p, d]])
	return r.get(p, [])

func chiedi_tutti(l: Array) -> Dictionary:
	var attesi := []
	for x in l:
		var p: int = x[0]
		var d: Dictionary = x[1].duplicate(true)
		_qid += 1
		d["id"] = _qid
		d["passo"] = S["passo"]
		domande[p] = d
		_risposte.erase(p)
		attesi.append(p)
	cambiato.emit()
	for x in l:
		domanda.emit(x[0], domande[x[0]])
	while true:
		var manca := false
		for p in attesi:
			if not _risposte.has(p):
				manca = true
		if not manca:
			break
		await _risposto
	var fuori := {}
	for p in attesi:
		fuori[p] = _risposte[p]
		_risposte.erase(p)
	return fuori

func rispondi(p: int, id: int, c: Array) -> bool:
	if not domande.has(p) or int(domande[p]["id"]) != id:
		return false
	var d: Dictionary = domande[p]
	var ok := []
	var valide := []
	for o in d.get("opz", []):
		valide.append(str(o["k"]))
	for x in c:
		if d["tipo"] == "visto" or str(x) in valide:
			ok.append(str(x))
	if d["tipo"] != "visto" and (ok.size() < int(d.get("min", 1)) or ok.size() > int(d.get("max", 1))):
		return false
	domande.erase(p)
	_risposte[p] = ok
	cambiato.emit()
	_risposto.emit()
	return true

func forza(p: int) -> void:
	if not domande.has(p):
		return
	var d: Dictionary = domande[p]
	var c := []
	if d["tipo"] != "visto" and int(d.get("min", 1)) > 0:
		var o: Array = d.get("opz", []).duplicate()
		o.shuffle()
		for k in mini(int(d["min"]), o.size()):
			c.append(str(o[k]["k"]))
	rispondi(p, int(d["id"]), c)

func _d_giocatori(titolo: String, testo: String, scelte: Array, mn := 1, mx := 1) -> Dictionary:
	var o := []
	for j in scelte:
		o.append({"k": str(j), "t": nome(j)})
	return {"tipo": "giocatori", "titolo": titolo, "testo": testo, "opz": o, "min": mn, "max": mx}

func _d_scelta(titolo: String, testo: String, opz: Array) -> Dictionary:
	var o := []
	for x in opz:
		o.append({"k": x[0], "t": x[1]})
	return {"tipo": "scelta", "titolo": titolo, "testo": testo, "opz": o, "min": 1, "max": 1}

func _d_visto(titolo: String, testo: String, carte := []) -> Dictionary:
	return {"tipo": "visto", "titolo": titolo, "testo": testo, "carte": carte, "opz": [], "min": 0, "max": 0}

func _altri_vivi(p: int) -> Array:
	var l := []
	for j in vivi():
		if j != p:
			l.append(j)
	return l

func _carta(i: int) -> Dictionary:
	return {"a": arte(ruolo_di(i)), "n": nome_ruolo(ruolo_di(i))}

# ------------------------------------------------------------------ la partita
func partita() -> void:
	S["fase"] = "rivela"
	_narra("La tua carta", "Guardate in segreto la vostra carta sul telefono, poi toccate HO VISTO.")
	var l := []
	for i in S["n"]:
		var r := ruolo_di(i)
		informa(i, "La tua carta: %s." % nome_ruolo(r), [_carta(i)])
		l.append([i, _d_visto("La tua carta", "Sei %s. %s" % [nome_ruolo(r), str(ruolo(S["regole"], r).get("abilita", ""))], [_carta(i)])])
	await chiedi_tutti(l)
	while true:
		await _notte()
		if _vittoria():
			break
		await _giorno()
		if _vittoria():
			break
	cambiato.emit()

## dal tavolo (fine del giorno), dal telefono (dichiarazioni e accuse) o dai giocatori finti
func comando(c: Dictionary) -> void:
	match str(c.get("k", "")):
		"voto":
			if S["fase"] == "giorno":
				_fine_giorno.emit()
		"accusa":
			if S["fase"] != "giorno" or lupus():
				return
			var a := int(c.get("a", -1))
			var b := int(c.get("b", -1))
			if a < 0 or b < 0 or a >= S["n"] or b >= S["n"] or not vivo(a) or not vivo(b) or a == b:
				return
			if b in S["nominati"] or a in S["accusatori"] or not S["voto"].is_empty():
				return
			S["nominati"].append(b)
			S["accusatori"].append(a)
			_accusa(a, b)
		"dichiara":
			if not S["fase"] in ["giorno"]:
				return
			var p := int(c.get("p", -1))
			if p < 0 or p >= S["n"] or not vivo(p):
				return
			var d: Dictionary = c.get("d", {})
			var vecchia: Dictionary = S["dich"].get(str(p), {})
			# si annuncia solo ciò che è nuovo: ripetere il ruolo o un'informazione già detta non serve
			var nuove := []
			for x in d.get("info", []):
				if not x in vecchia.get("info", []) and not x in nuove:
					nuove.append(x)
			var r_nuovo := str(d.get("r", ""))
			if r_nuovo == str(vecchia.get("r", "")):
				r_nuovo = ""
			if r_nuovo == "" and nuove.is_empty():
				return
			d = {"r": r_nuovo, "info": nuove}
			var nuova := {"r": str(d.get("r", "")) if str(d.get("r", "")) != "" else str(vecchia.get("r", "")), "info": vecchia.get("info", []).duplicate()}
			for x in d.get("info", []):
				if nuova["info"].size() < 8:
					nuova["info"].append(x)
			S["dich"][str(p)] = nuova
			for t in frasi(p, d):
				_diario("%s: %s" % [nome(p), t])
			evento.emit({"t": "dichiara", "p": p, "d": d})
			cambiato.emit()

func frasi(p: int, d: Dictionary) -> Array:
	var l := []
	if str(d.get("r", "")) != "":
		l.append("«Sono %s.»" % nome_ruolo(str(d["r"])))
	for x in d.get("info", []):
		var t := frase_info(x)
		if t != "":
			l.append(t)
	return l

func frase_info(x: Dictionary) -> String:
	var p := int(x.get("p", -1))
	var np := nome(p) if p >= 0 and p < S["n"] else "?"
	match str(x.get("t", "")):
		"lupo":
			return "«Ho controllato %s: è un Lupo Mannaro!»" % np
		"umano":
			return "«Ho controllato %s: non è un Lupo.»" % np
		"protetto":
			return "«Stanotte ho protetto %s.»" % np
		"sospetto":
			return "«Secondo me %s è un Lupo.»" % np
		"fidato":
			return "«Mi fido di %s.»" % np
	return ""

# ------------------------------------------------------------------ la notte
func _notte() -> void:
	S["notte"] += 1
	_film({"t": "notte", "n": S["notte"]}, "Notte %d" % S["notte"])
	S["fase"] = "notte"
	S["passo"] = ""
	S["voto"] = {}
	evento.emit({"t": "scena", "scena": "notte"})
	_narra("Notte %d" % S["notte"], "Cala la notte sul villaggio. Tutti chiudono gli occhi: il Narratore chiamerà i ruoli sul telefono.")
	_diario("Notte %d." % S["notte"])
	await attendi.call(4.0)
	var prima: bool = S["notte"] == 1
	var vittima := -1
	var protetto := -1
	var vittime := []        # morti della notte, in ordine
	var mazzo: Array = S["mazzo"]
	for passo in dati()[S["regole"]]["notte"]:
		if not passo in mazzo:
			continue
		S["passo"] = passo
		var t0 := Time.get_ticks_msec()
		match passo:
			"mason", "lt_massone":
				if prima:
					_narra(nome_ruolo(passo), "Massoni, aprite gli occhi e riconoscetevi.")
					await _massoni(passo)
				else:
					continue
			"minion":
				if prima:
					_narra("Servitore", "Servitore, ecco chi sono i Lupi Mannari.")
					await _servitore()
				else:
					continue
			"bodyguard", "lt_guardia":
				if lupus() and prima:
					continue
				_narra(nome_ruolo(passo), "Guardia del Corpo, scegli chi proteggere stanotte.")
				protetto = await _guardia(passo)
			"werewolf", "lt_lupo":
				_narra("Lupi Mannari", "Lupi Mannari, aprite gli occhi e riconoscetevi." if prima else "Lupi Mannari, scegliete la vostra vittima.")
				vittima = await _lupi(prima)
			"witch":
				_narra("Strega", "Strega, ecco chi hanno attaccato i Lupi. Vuoi usare una pozione?")
				var r: Array = await _strega(vittima, protetto)
				if bool(r[0]):
					vittima = -2   # salvata
				if int(r[1]) >= 0:
					vittime.append(int(r[1]))
			"seer", "lt_veggente":
				_narra("Veggente", "Veggente, scegli chi controllare.")
				var morto: int = await _veggente(passo)
				if morto >= 0:
					vittime.append(morto)
			"aura_seer":
				_narra("Veggente dell'Aura", "Veggente dell'Aura, scegli di chi vuoi vedere l'aura.")
				await _aura()
			"paranormal_investigator":
				_narra("Investigatore del Paranormale", "Investigatore, vuoi usare la tua indagine?")
				await _investigatore()
			"lt_medium":
				if prima:
					continue
				_narra("Medium", "Medium, ecco se l'ultimo linciato era un Lupo.")
				await _medium()
			"lt_gufo":
				_narra("Gufo", "Gufo, scegli chi portare al ballottaggio domani.")
				await _gufo()
			"lt_mitomane":
				if S["notte"] != 2:
					continue
				_narra("Mitomane", "Mitomane, indica un giocatore.")
				await _mitomane()
		cambiato.emit()
		# il Narratore aspetta anche per i ruoli morti o assenti: nessuno deve capire chi si è svegliato
		var passati := (Time.get_ticks_msec() - t0) / 1000.0
		await attendi.call(maxf(1.0, 5.0 - passati))
	S["passo"] = ""
	# l'attacco dei Lupi
	if vittima >= 0:
		var r := ruolo_di(vittima)
		if vittima == protetto:
			_storia("Notte %d: i Lupi attaccano %s, ma la Guardia del Corpo lo protegge." % [S["notte"], nome(vittima)], {"t": "attacco", "l": lupi_vivi(), "b": vittima, "esito": "protetto"})
		elif r == "cursed":
			G(vittima)["r"] = "werewolf"
			informa(vittima, "I Lupi ti hanno attaccato: la maledizione si è compiuta, ora sei un Lupo Mannaro!", [_carta(vittima)])
			_storia("Notte %d: i Lupi attaccano il Maledetto %s, che diventa un Lupo." % [S["notte"], nome(vittima)], {"t": "attacco", "l": lupi_vivi(), "b": vittima, "esito": "maledetto"})
		elif r == "lt_criceto":
			_storia("Notte %d: i Lupi attaccano il Criceto Mannaro %s, che non può morire." % [S["notte"], nome(vittima)], {"t": "attacco", "l": lupi_vivi(), "b": vittima, "esito": "immune"})
		else:
			vittime.push_front(vittima)
			_storia("Notte %d: i Lupi sbranano %s (%s)." % [S["notte"], nome(vittima), nome_ruolo(r)], {"t": "attacco", "l": lupi_vivi(), "b": vittima, "esito": "morto"})
	elif vittima == -2:
		_storia("Notte %d: la Strega salva la vittima dei Lupi." % S["notte"])
	# alba
	S["fase"] = "alba"
	evento.emit({"t": "scena", "scena": "alba"})
	var uniche := []
	for v in vittime:
		if not v in uniche and vivo(v):
			uniche.append(v)
	if uniche.is_empty():
		_narra("L'alba", "Il sole sorge: stanotte non è morto nessuno!")
		_diario("Stanotte non è morto nessuno.")
	else:
		var nomi := []
		for v in uniche:
			nomi.append(nome(v) + ((" (era %s)" % nome_ruolo(ruolo_di(v))) if not lupus() else ""))
		_narra("L'alba", "Il sole sorge e il villaggio scopre una disgrazia: %s %s." % [" e ".join(nomi), "è morto" if uniche.size() == 1 else "sono morti"])
	await attendi.call(3.5)
	for v in uniche:
		await _muore(v, "notte")

## un giocatore muore: carta svelata (Ultimate) o fantasma (Lupus), poi il Cacciatore spara
func _muore(v: int, come: String) -> void:
	if not vivo(v):
		return
	G(v)["vivo"] = false
	G(v)["svelato"] = not lupus()
	_film({"t": "muore", "b": v}, "")
	G(v)["morto_quando"] = "colpito dal Cacciatore" if come == "sparo" else "%s %d" % [come, S["notte"] if come == "notte" else S["giorno"]]
	evento.emit({"t": "morte", "p": v})
	if lupus():
		_diario("%s è morto: ora è un fantasma." % nome(v))
	else:
		_diario("%s è morto: era %s." % [nome(v), nome_ruolo(ruolo_di(v))])
	if ruolo_di(v) == "tanner":
		S["conciatore_morto"] = true
	# la Veggente muore: l'Apprendista prende il suo posto
	if ruolo_di(v) == "seer":
		for a in chi_ha("apprentice_seer"):
			G(a)["r"] = "seer"
			informa(a, "La Veggente è morta: da stanotte sei tu la Veggente.", [_carta(a)])
	cambiato.emit()
	if ruolo_di(v) == "hunter" and not _vittoria(true):
		S["passo"] = "hunter"
		_narra("Il Cacciatore", "%s era il Cacciatore: prima di morire spara a un giocatore." % nome(v))
		var c := await chiedi(v, _d_giocatori("Cacciatore", "Stai morendo: a chi spari?", _altri_vivi(v), 1, 1))
		S["passo"] = ""
		if not c.is_empty():
			var t := int(c[0])
			_storia("Il Cacciatore %s spara a %s." % [nome(v), nome(t)], {"t": "spara", "a": v, "b": t})
			_narra("Il Cacciatore", "Il Cacciatore spara a %s!" % nome(t))
			await attendi.call(3.0)
			await _muore(t, "sparo")

func _massoni(passo: String) -> void:
	var m := chi_ha(passo)
	if m.is_empty():
		return
	var l := []
	for p in m:
		var altri := []
		for q in m:
			if q != p:
				altri.append(nome(q))
		var t := ("Gli altri Massoni sono: %s." % ", ".join(altri)) if altri.size() > 0 else "Sei l'unico Massone."
		informa(p, t)
		_fatto(p, {"t": "amici", "l": m.duplicate()})
		l.append([p, _d_visto("Massoni", t)])
	await chiedi_tutti(l)

func _servitore() -> void:
	var s := chi_ha("minion")
	if s.is_empty():
		return
	var nomi := []
	for p in lupi_vivi():
		nomi.append(nome(p))
	var l := []
	for p in s:
		var t := "I Lupi Mannari sono: %s." % ", ".join(nomi)
		informa(p, t)
		_fatto(p, {"t": "lupi", "l": lupi_vivi()})
		l.append([p, _d_visto("Servitore", t)])
	await chiedi_tutti(l)

func _guardia(passo: String) -> int:
	var g := chi_ha(passo)
	if g.is_empty():
		return -1
	var p: int = g[0]
	var scelte := []
	for j in vivi():
		if j != int(S["protetto_prima"]) and (lupus() or j != p):
			scelte.append(j)
	var c := await chiedi(p, _d_giocatori(nome_ruolo(passo), "Chi proteggi stanotte?" + ("" if lupus() else " (Non puoi proteggere te stesso né la stessa persona di ieri.)"), scelte, 1, 1))
	if c.is_empty():
		return -1
	var t := int(c[0])
	S["protetto_prima"] = t
	informa(p, "Stanotte proteggi %s." % nome(t))
	_fatto(p, {"t": "protetto", "p": t})
	return t

func _lupi(prima: bool) -> int:
	var lupi := lupi_vivi()
	if lupi.is_empty():
		return -1
	var nomi := []
	for p in lupi:
		nomi.append(nome(p))
	if prima:
		var l := []
		for p in lupi:
			informa(p, "I Lupi Mannari sono: %s." % ", ".join(nomi))
			_fatto(p, {"t": "lupi", "l": lupi.duplicate()})
			l.append([p, _d_visto("Lupi Mannari", "Riconoscetevi: i Lupi sono %s. Stanotte non si caccia." % ", ".join(nomi))])
		_storia("Notte 1: i Lupi si riconoscono: %s." % ", ".join(nomi), {"t": "lupi", "l": lupi.duplicate()})
		await chiedi_tutti(l)
		return -1
	var prede := []
	for j in vivi():
		if not e_lupo(j):
			prede.append(j)
	if prede.is_empty():
		return -1
	var l := []
	for p in lupi:
		l.append([p, _d_giocatori("Lupi Mannari", "Chi sbranate stanotte? (Lupi: %s)" % ", ".join(nomi), prede, 1, 1)])
	var r := await chiedi_tutti(l)
	# vince la scelta più votata dal branco; a parità decide il caso
	var conta := {}
	for p in r:
		if r[p].size() > 0:
			var t := int(r[p][0])
			conta[t] = int(conta.get(t, 0)) + 1
	if conta.is_empty():
		return -1
	var best := []
	var mx := 0
	for t in conta:
		if conta[t] > mx:
			mx = conta[t]
			best = [t]
		elif conta[t] == mx:
			best.append(t)
	var v: int = best[rng.randi() % best.size()]
	for p in lupi:
		informa(p, "Il branco ha scelto: %s." % nome(v))
	return v

func _strega(vittima: int, protetto: int) -> Array:
	var w := chi_ha("witch")
	if w.is_empty():
		return [false, -1]
	var p: int = w[0]
	var salva := false
	var uccide := -1
	if bool(S["pozioni"]["cura"]) and vittima >= 0:
		var c := await chiedi(p, _d_scelta("Strega", "Stanotte i Lupi hanno attaccato %s. Usi la pozione della vita per salvarlo? (Una volta sola.)" % nome(vittima), [["si", "Sì, lo salvo"], ["no", "No"]]))
		if c == ["si"]:
			salva = true
			S["pozioni"]["cura"] = false
			informa(p, "Hai salvato %s con la pozione della vita." % nome(vittima))
	elif vittima >= 0:
		informa(p, "Stanotte i Lupi hanno attaccato %s." % nome(vittima))
	if bool(S["pozioni"]["veleno"]):
		var c := await chiedi(p, _d_giocatori("Strega", "Vuoi usare la pozione della morte? Scegli chi uccidere, oppure nessuno. (Una volta sola.)", _altri_vivi(p), 0, 1))
		if not c.is_empty():
			uccide = int(c[0])
			S["pozioni"]["veleno"] = false
			informa(p, "Hai avvelenato %s." % nome(uccide))
			_storia("Notte %d: la Strega avvelena %s (%s)." % [S["notte"], nome(uccide), nome_ruolo(ruolo_di(uccide))], {"t": "visita", "a": p, "b": uccide})
	return [salva, uccide]

func _veggente(passo: String) -> int:
	var v := chi_ha(passo)
	if v.is_empty():
		return -1
	var p: int = v[0]
	var c := await chiedi(p, _d_giocatori("Veggente", "Chi vuoi controllare stanotte?", _altri_vivi(p), 1, 1))
	if c.is_empty():
		return -1
	var t := int(c[0])
	var lupo := e_lupo(t)
	var t2 := "%s %s." % [nome(t), "È UN LUPO MANNARO!" if lupo else "non è un Lupo Mannaro"]
	informa(p, t2)
	_fatto(p, {"t": "lupo" if lupo else "umano", "p": t})
	_storia("Notte %d: la Veggente %s controlla %s: %s." % [S["notte"], nome(p), nome(t), "Lupo" if lupo else "non Lupo"], {"t": "guarda", "a": p, "b": t})
	await chiedi(p, _d_visto("Veggente", t2))
	# Lupus in Tabula: la Veggente che indica il Criceto Mannaro lo uccide
	if ruolo_di(t) == "lt_criceto":
		_storia("Notte %d: la Veggente ha indicato il Criceto Mannaro %s, che muore." % [S["notte"], nome(t)])
		return t
	return -1

func _aura() -> void:
	var a := chi_ha("aura_seer")
	if a.is_empty():
		return
	var p: int = a[0]
	var c := await chiedi(p, _d_giocatori("Veggente dell'Aura", "Di chi vuoi vedere l'aura?", _altri_vivi(p), 1, 1))
	if c.is_empty():
		return
	var t := int(c[0])
	var speciale := not ruolo_di(t) in ["villager", "werewolf"]
	var t2 := "%s %s." % [nome(t), "ha un ruolo speciale" if speciale else "non ha ruoli speciali (Paesano o Lupo Mannaro)"]
	informa(p, t2)
	await chiedi(p, _d_visto("Veggente dell'Aura", t2))

func _investigatore() -> void:
	var a := chi_ha("paranormal_investigator")
	if a.is_empty() or bool(S["pi_usato"]):
		return
	var p: int = a[0]
	var c := await chiedi(p, _d_giocatori("Investigatore", "Vuoi indagare stanotte? Scegli un giocatore (o nessuno, per aspettare).", _altri_vivi(p), 0, 1))
	if c.is_empty():
		return
	S["pi_usato"] = true
	var t := int(c[0])
	var zona := [t]
	var vv := vivi()
	var k := vv.find(t)
	zona.append(vv[(k - 1 + vv.size()) % vv.size()])
	zona.append(vv[(k + 1) % vv.size()])
	var lupo := false
	for z in zona:
		if e_lupo(z):
			lupo = true
	var t2 := "Fra %s e i suoi vicini %s." % [nome(t), "c'è almeno un Lupo Mannaro" if lupo else "non c'è nessun Lupo Mannaro"]
	informa(p, t2)
	await chiedi(p, _d_visto("Investigatore", t2))

func _medium() -> void:
	var a := chi_ha("lt_medium")
	if a.is_empty():
		return
	var p: int = a[0]
	var u := int(S["ultimo_linciato"])
	var t := "Ieri non è stato linciato nessuno." if u < 0 else "%s, l'ultimo linciato, %s." % [nome(u), "ERA un Lupo Mannaro" if e_lupo(u) else "non era un Lupo Mannaro"]
	informa(p, t)
	if u >= 0:
		_fatto(p, {"t": "lupo" if e_lupo(u) else "umano", "p": u})
	await chiedi(p, _d_visto("Medium", t))

func _gufo() -> void:
	var a := chi_ha("lt_gufo")
	if a.is_empty():
		S["gufo"] = -1
		return
	var p: int = a[0]
	var c := await chiedi(p, _d_giocatori("Gufo", "Chi sarà per forza fra i sospettati domani?", _altri_vivi(p), 1, 1))
	S["gufo"] = int(c[0]) if not c.is_empty() else -1
	if S["gufo"] >= 0:
		informa(p, "Domani %s sarà fra i sospettati." % nome(int(S["gufo"])))

func _mitomane() -> void:
	var a := chi_ha("lt_mitomane")
	if a.is_empty():
		return
	var p: int = a[0]
	var c := await chiedi(p, _d_giocatori("Mitomane", "Indica un giocatore: se è un Lupo o la Veggente, prendi il suo ruolo.", _altri_vivi(p), 1, 1))
	if c.is_empty():
		return
	var t := int(c[0])
	var r := ruolo_di(t)
	if r in ["lt_lupo", "lt_veggente"]:
		G(p)["r"] = r
		informa(p, "%s è %s: ora lo sei anche tu!" % [nome(t), nome_ruolo(r)], [_carta(p)])
		_storia("Il Mitomane %s indica %s e diventa %s." % [nome(p), nome(t), nome_ruolo(r)], {"t": "guarda", "a": p, "b": t})
	else:
		informa(p, "%s non è né un Lupo né la Veggente: resti un Umano." % nome(t))
	await chiedi(p, _d_visto("Mitomane", G(p)["note"][-1]["t"]))

# ------------------------------------------------------------------ il giorno
func _giorno() -> void:
	S["giorno"] += 1
	_film({"t": "giorno", "n": S["giorno"]}, "Giorno %d" % S["giorno"])
	S["fase"] = "giorno"
	S["nominati"] = []
	S["accusatori"] = []
	S["voto"] = {}
	evento.emit({"t": "scena", "scena": "giorno"})
	if lupus():
		_narra("Giorno %d" % S["giorno"], "Discutete: chi sono i Lupi? Quando il tempo finisce, si votano i sospettati e poi c'è il ballottaggio.")
	else:
		_narra("Giorno %d" % S["giorno"], "Discutete. Dal telefono potete accusare qualcuno: si vota subito, e se più della metà dei vivi vota SÌ viene giustiziato.")
	_diario("Giorno %d." % S["giorno"])
	cambiato.emit()
	await _fine_giorno
	if S.get("giustiziato_oggi", false):
		S["giustiziato_oggi"] = false
		return
	if lupus():
		await _ballottaggio()
	else:
		_narra("Il tramonto", "Il sole tramonta: oggi nessuno è stato giustiziato.")
		_diario("Oggi nessuno è stato giustiziato.")
		await attendi.call(3.0)

## Ultimate Werewolf: un'accusa e il voto immediato di tutti i vivi
func _accusa(a: int, b: int) -> void:
	S["fase"] = "voto"
	S["voto"] = {"a": a, "b": b, "voti": {}, "aperto": true}
	_diario("%s accusa %s!" % [nome(a), nome(b)])
	_narra("Accusa", "%s accusa %s! Votate sul telefono: va giustiziato?" % [nome(a), nome(b)])
	evento.emit({"t": "accusa", "p": b})
	var l := []
	for p in vivi():
		if ruolo_di(p) == "village_idiot":
			S["voto"]["voti"][str(p)] = true
			continue
		l.append([p, _d_scelta("Il voto", "%s accusa %s. Va giustiziato?" % [nome(a), nome(b)], [["si", "SÌ, giustiziamolo"], ["no", "NO"]])])
	var r := await chiedi_tutti(l)
	for p in r:
		S["voto"]["voti"][str(p)] = r[p] == ["si"]
	S["voto"]["aperto"] = false
	if not S.has("storico"):
		S["storico"] = []
	S["storico"].append({"b": b, "si": S["voto"]["voti"].duplicate()})
	_film({"t": "voti", "a": int(S["voto"].get("a", -1)), "b": b, "v": S["voto"]["voti"].duplicate()}, "Giorno %d: %s accusa %s e il villaggio vota." % [S["giorno"], nome(int(S["voto"].get("a", -1))) if int(S["voto"].get("a", -1)) >= 0 else "qualcuno", nome(b)])
	var si := 0
	var nomi := []
	for k in S["voto"]["voti"]:
		if S["voto"]["voti"][k]:
			si += 1
			nomi.append(nome(int(k)))
	var serve := vivi().size() / 2 + 1
	_diario("Votano SÌ per %s: %s (%d su %d, ne servivano %d)." % [nome(b), ", ".join(nomi) if nomi.size() > 0 else "nessuno", si, vivi().size(), serve])
	evento.emit({"t": "esito_voto", "si": si >= serve})
	await attendi.call(3.0)
	if si >= serve:
		if ruolo_di(b) == "prince" and not bool(S["principe_salvo"]):
			S["principe_salvo"] = true
			G(b)["svelato"] = true
			_narra("Il Principe", "%s mostra la sua carta: è il Principe e non può essere giustiziato!" % nome(b))
			_diario("%s è il Principe: sopravvive all'esecuzione." % nome(b))
			await attendi.call(4.0)
		else:
			_narra("Giustiziato", "Con %d voti su %d, %s viene giustiziato." % [si, vivi().size(), nome(b)])
			_storia("Giorno %d: %s viene giustiziato (%s)." % [S["giorno"], nome(b), nome_ruolo(ruolo_di(b))])
			await attendi.call(3.0)
			await _muore(b, "giorno")
			S["fase"] = "giorno"
			S["voto"] = {}
			S["giustiziato_oggi"] = true
			_fine_giorno.emit()
			return
	else:
		_narra("Salvo", "Solo %d voti su %d (ne servivano %d): %s resta vivo." % [si, vivi().size(), serve, nome(b)])
		await attendi.call(2.5)
	S["fase"] = "giorno"
	S["voto"] = {}
	cambiato.emit()

## Lupus in Tabula: voto dei sospettati (anche i fantasmi) e ballottaggio fra i due più votati
func _ballottaggio() -> void:
	S["fase"] = "voto"
	_narra("I sospettati", "Tutti, anche i fantasmi, indicano sul telefono chi sospettano: i due più votati vanno al ballottaggio.")
	var l := []
	for p in S["n"]:
		var c := []
		for j in vivi():
			if j != p:
				c.append(j)
		l.append([p, _d_giocatori("I sospettati", "Chi sospetti?", c, 1, 1)])
	var r := await chiedi_tutti(l)
	var conta := {}
	for p in r:
		if r[p].size() > 0:
			var t := int(r[p][0])
			conta[t] = int(conta.get(t, 0)) + 1
	var ord := conta.keys()
	ord.shuffle()
	ord.sort_custom(func(x, y): return conta[x] > conta[y])
	var sosp := []
	var g := int(S.get("gufo", -1))
	if g >= 0 and vivo(g):
		sosp.append(g)
	for t in ord:
		if sosp.size() >= 2:
			break
		if not t in sosp:
			sosp.append(t)
	S["gufo"] = -1
	if sosp.size() < 2:
		for j in vivi():
			if sosp.size() < 2 and not j in sosp:
				sosp.append(j)
	S["sospetti"] = sosp
	var vs := {}
	for p in r:
		if r[p].size() > 0:
			vs[str(p)] = int(r[p][0])
	_film({"t": "sospetti", "v": vs, "sosp": sosp.duplicate()}, "Giorno %d: i sospettati sono %s e %s." % [S["giorno"], nome(sosp[0]), nome(sosp[1])])
	_diario("Sospettati: %s e %s." % [nome(sosp[0]), nome(sosp[1])])
	_narra("Il ballottaggio", "Vanno al ballottaggio %s e %s. Possono difendersi, poi votano i vivi non sospettati." % [nome(sosp[0]), nome(sosp[1])])
	await attendi.call(6.0)
	S["fase"] = "ballottaggio"
	var l2 := []
	for p in vivi():
		if not p in sosp:
			l2.append([p, _d_giocatori("Il ballottaggio", "Chi va linciato?", sosp, 1, 1)])
	var r2 := await chiedi_tutti(l2)
	var c2 := {sosp[0]: 0, sosp[1]: 0}
	S["voto"] = {"voti": {}}
	for p in r2:
		if r2[p].size() > 0:
			var t := int(r2[p][0])
			c2[t] = int(c2.get(t, 0)) + 1
			S["voto"]["voti"][str(p)] = t
	if not S.has("storico"):
		S["storico"] = []
	S["storico"].append({"sosp": sosp.duplicate(), "voti": S["voto"]["voti"].duplicate()})
	var linciato: int = sosp[0] if c2[sosp[0]] > c2[sosp[1]] else (sosp[1] if c2[sosp[1]] > c2[sosp[0]] else sosp[rng.randi() % 2])
	_film({"t": "ballottaggio", "v": S["voto"]["voti"].duplicate(), "sosp": sosp.duplicate(), "b": linciato}, "Giorno %d: ballottaggio tra %s e %s." % [S["giorno"], nome(sosp[0]), nome(sosp[1])])
	_diario("Ballottaggio: %s %d, %s %d." % [nome(sosp[0]), c2[sosp[0]], nome(sosp[1]), c2[sosp[1]]])
	_narra("Linciato", "Il villaggio ha deciso: %s viene linciato." % nome(linciato))
	_storia("Giorno %d: %s viene linciato (%s)." % [S["giorno"], nome(linciato), nome_ruolo(ruolo_di(linciato))])
	S["ultimo_linciato"] = linciato
	await attendi.call(3.5)
	await _muore(linciato, "giorno")
	S["sospetti"] = []
	S["fase"] = "giorno"

# ------------------------------------------------------------------ fine
func _vittoria(solo_controllo := false) -> bool:
	var lupi := lupi_vivi().size()
	var altri := vivi().size() - lupi
	var vince := ""
	var motivo := ""
	if lupi == 0:
		vince = "villaggio"
		motivo = "Tutti i Lupi Mannari sono morti."
	elif lupi >= altri:
		vince = "lupi"
		motivo = "I Lupi Mannari sono tanti quanti gli altri: il villaggio è loro."
	if vince == "" or solo_controllo:
		return vince != ""
	# Lupus in Tabula: il Criceto Mannaro vivo vince da solo
	var criceti := chi_ha("lt_criceto")
	var squadre := [vince]
	if criceti.size() > 0:
		squadre = ["criceto"]
		motivo += " Ma il Criceto Mannaro è vivo e vince lui!"
	var vincitori := []
	for i in S["n"]:
		var sq := squadra(i)
		if sq in squadre or (sq == "conciatore" and not vivo(i)):
			vincitori.append(i)
	if bool(S.get("conciatore_morto", false)) and not "conciatore" in squadre:
		squadre.append("conciatore")
	S["esito"] = {"squadre": squadre, "vincitori": vincitori, "motivo": motivo}
	S["fase"] = "fine"
	for i in S["n"]:
		G(i)["svelato"] = true
	var nomi := {"villaggio": "il Villaggio", "lupi": "i Lupi Mannari", "criceto": "il Criceto Mannaro", "conciatore": "il Conciatore"}
	var t := []
	for s in squadre:
		t.append(nomi[s])
	var titolo := ("Vincono " if squadre.size() > 1 or squadre[0] == "lupi" else "Vince ") + " e ".join(t)
	evento.emit({"t": "fine", "titolo": titolo, "motivo": motivo, "squadre": squadre})
	cambiato.emit()
	return true

# ------------------------------------------------------------------ stato per TV e telefoni
func pubblico() -> Dictionary:
	var fine: bool = S["fase"] == "fine"
	var g := []
	for i in S["n"]:
		var x := G(i)
		var d := {"n": x["n"], "b": x["bot"], "s": x["slot"], "v": x["vivo"]}
		if S["dich"].has(str(i)):
			d["d"] = S["dich"][str(i)]
		if bool(x["svelato"]):
			d["c"] = arte(ruolo_di(i))
			d["cn"] = nome_ruolo(ruolo_di(i))
		if fine:
			d["vince"] = i in S["esito"].get("vincitori", [])
			d["rf"] = ruolo_di(i)
		g.append(d)
	var out := {"modo": "classico", "regole": S["regole"], "fase": S["fase"], "passo": S["passo"], "notte": S["notte"],
		"giorno": S["giorno"], "g": g, "mazzo": S["mazzo"], "log": S["log"].slice(-30), "sospetti": S["sospetti"],
		"nominati": S["nominati"], "accusatori": S["accusatori"]}
	if not S["voto"].is_empty():
		var v: Dictionary = S["voto"].duplicate(true)
		if v.get("aperto", false):
			v.erase("voti")
		out["voto"] = v
	if fine:
		out["storia"] = S["storia"]
		out["esito"] = S["esito"]
	return out

func segreto(i: int) -> Dictionary:
	var g := G(i)
	return {"r": g["r"], "a": arte(g["r"]), "note": g["note"].slice(-12), "d": domande.get(i, {}), "vivo": g["vivo"]}

func conta_voti() -> Dictionary:
	return {}
