class_name Motore
extends RefCounted
## Il Narratore di Lupi Mannari per una Notte (One Night Ultimate Werewolf + Daybreak).
## Una sola notte in cui i ruoli si svegliano in ordine e le carte si guardano e si scambiano,
## un solo giorno di discussione, un solo voto. Tutto lo stato sta in S (salvabile in JSON).
## La partita è una coroutine: quando serve una scelta emette «domanda» e aspetta la risposta
## (dal telefono, dal giocatore finto o, se nessuno risponde, scelta dal Narratore).

signal domanda(p: int, d: Dictionary)
signal evento(e: Dictionary)
signal cambiato
signal _risposto
signal _al_voto

var S := {}
var domande := {}          # posto -> domanda in attesa
var _risposte := {}        # posto -> risposta
var _qid := 0
var attendi: Callable      # attesa con il ritmo della TV (la imposta main)
var rng := RandomNumberGenerator.new()

const IMMEDIATI := ["sentinel", "seer", "apprentice_seer", "paranormal_investigator", "robber", "witch", "troublemaker",
	"village_idiot", "aura_seer", "drunk", "mystic_wolf", "alpha_wolf"]

func _init() -> void:
	rng.randomize()

# ------------------------------------------------------------------ preparazione
func prepara(gl: Array, mazzo: Array) -> void:
	var n := gl.size()
	S = {"n": n, "g": [], "carte": [], "fase": "rivela", "passo": "", "scudi": [], "scoperte": [], "artefatti": {},
		"dich": {}, "voti": {}, "morti": [], "log": [], "storia": [], "agito": [], "esito": {}, "mazzo": mazzo.duplicate(),
		"alfa": "alpha_wolf" in mazzo}
	var arte := {}
	var carte := []
	for r in mazzo:
		carte.append(_nuova_carta(r, arte))
	carte.shuffle()
	if S["alfa"]:
		carte.append(_nuova_carta("werewolf", arte))
	S["carte"] = carte
	for i in n:
		var x: Dictionary = gl[i]
		S["g"].append({"n": x["n"], "bot": x["bot"], "slot": x.get("slot", -1), "uid": x.get("uid", ""),
			"iniz": carte[i].duplicate(), "copia": "", "note": [], "fatti": []})
	_diario("Si gioca con %d giocatori e %d carte al centro." % [n, 4 if S["alfa"] else 3])

func _nuova_carta(r: String, arte: Dictionary) -> Dictionary:
	var k := int(arte.get(r, 0)) + 1
	arte[r] = k
	var a := r
	if r == "werewolf" and k > 1:
		a = "werewolf_%d" % mini(k, 3)
	elif r == "tanner" and k > 1:
		a = "tanner_2"
	return {"r": r, "a": a, "c": "", "t": ""}

func G(i: int) -> Dictionary:
	return S["g"][i]

func nome(i: int) -> String:
	return str(G(i)["n"])

func centro(k: int) -> int:
	return int(S["n"]) + k

## carte del centro che si possono guardare o prendere (con il Lupo Alfa anche la sua carta Lupo)
func n_centro() -> int:
	return 4 if S["alfa"] else 3

func scudato(j: int) -> bool:
	return j in S["scudi"]

## ruolo effettivo di una carta (il Doppelgänger è il ruolo che ha copiato)
func ruolo_carta(c: Dictionary) -> String:
	if c["r"] == "doppelganger" and str(c["c"]) != "":
		return str(c["c"])
	return str(c["r"])

func nome_carta(c: Dictionary) -> String:
	if c["r"] == "doppelganger" and str(c["c"]) != "":
		return "Doppelgänger (%s)" % Dati.nome(str(c["c"]))
	return Dati.nome(str(c["r"]))

func carta(pos: int) -> Dictionary:
	return S["carte"][pos]

## ruolo con cui il giocatore si sveglia stanotte (la carta ricevuta all'inizio)
func ruolo_notte(p: int) -> String:
	var g := G(p)
	if g["iniz"]["r"] == "doppelganger" and str(g["copia"]) != "":
		return str(g["copia"])
	return str(g["iniz"]["r"])

## ruolo e squadra a fine partita (carta in mano, artefatti, Investigatore, Maledetto)
func ruolo_finale(p: int) -> String:
	var a := str(S["artefatti"].get(str(p), ""))
	match a:
		"claw": return "werewolf"
		"brand": return "villager"
		"cudgel": return "tanner"
		"bow": return "hunter"
		"cloak": return "prince"
		"sword": return "bodyguard"
	return ruolo_carta(carta(p))

func squadra_finale(p: int) -> String:
	var a := str(S["artefatti"].get(str(p), ""))
	if a in ["claw", "brand", "cudgel", "bow", "cloak", "sword"]:
		return Dati.squadra(ruolo_finale(p))
	if bool(S.get("maledetto_lupo", {}).get(str(p), false)):
		return "lupi"
	var c := carta(p)
	if str(c["t"]) != "":
		return str(c["t"])
	return Dati.squadra(ruolo_finale(p))

func e_lupo_finale(p: int) -> bool:
	return squadra_finale(p) == "lupi" and ruolo_finale(p) != "minion"

## fatto strutturato che il giocatore conosce (serve ai giocatori finti per ragionare)
func _fatto(p: int, f: Dictionary) -> void:
	S["ordine"] = int(S.get("ordine", 0)) + 1
	# momento della notte: passo (in migliaia) + progressivo, per metterlo in fila con le dichiarazioni degli altri
	f["o"] = Dati.notte().find(str(S["passo"])) * 1000 + int(S["ordine"])
	G(p)["fatti"].append(f)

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

## informazione segreta per un giocatore (con le carte da mostrare)
func informa(p: int, testo: String, carte := []) -> void:
	G(p)["note"].append({"t": testo, "c": carte})
	cambiato.emit()

func _vista(pos: int) -> Dictionary:
	var c := carta(pos)
	return {"a": c["a"], "n": nome_carta(c)}

func _narra(titolo: String, testo: String, scena := "") -> void:
	evento.emit({"t": "narra", "titolo": titolo, "testo": testo, "scena": scena})

# ------------------------------------------------------------------ domande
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
	var fuori := {}
	while true:
		var manca := false
		for p in attesi:
			if not _risposte.has(p):
				manca = true
		if not manca:
			break
		await _risposto
	for p in attesi:
		fuori[p] = _risposte[p]
		_risposte.erase(p)
	return fuori

## risposta a una domanda: true se valida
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

## il Narratore sceglie per chi non risponde
func forza(p: int) -> void:
	if not domande.has(p):
		return
	var d: Dictionary = domande[p]
	var c := []
	if d["tipo"] != "visto":
		var o: Array = d.get("opz", [])
		if int(d.get("min", 1)) > 0 and o.size() > 0:
			var l := o.duplicate()
			l.shuffle()
			for k in int(d["min"]):
				c.append(str(l[k]["k"]))
	rispondi(p, int(d["id"]), c)

func _d_giocatori(titolo: String, testo: String, scelte: Array, mn := 1, mx := 1) -> Dictionary:
	var o := []
	for j in scelte:
		o.append({"k": str(j), "t": nome(j)})
	return {"tipo": "giocatori", "titolo": titolo, "testo": testo, "opz": o, "min": mn, "max": mx}

func _d_centro(titolo: String, testo: String, mn := 1, mx := 1) -> Dictionary:
	var o := []
	for k in n_centro():
		o.append({"k": str(centro(k)), "t": "Lupo dell'Alfa" if k == 3 else "Carta %d" % (k + 1)})
	return {"tipo": "centro", "titolo": titolo, "testo": testo, "opz": o, "min": mn, "max": mx}

func _d_scelta(titolo: String, testo: String, opz: Array) -> Dictionary:
	var o := []
	for x in opz:
		o.append({"k": x[0], "t": x[1]})
	return {"tipo": "scelta", "titolo": titolo, "testo": testo, "opz": o, "min": 1, "max": 1}

func _d_visto(titolo: String, testo: String, carte := []) -> Dictionary:
	return {"tipo": "visto", "titolo": titolo, "testo": testo, "carte": carte, "opz": [], "min": 0, "max": 0}

## giocatori diversi da p e senza scudo
func _altri(p: int, anche_scudo := false) -> Array:
	var l := []
	for j in S["n"]:
		if j != p and (anche_scudo or not scudato(j)):
			l.append(j)
	return l

func _agito(p: int) -> void:
	if not p in S["agito"]:
		S["agito"].append(p)

func _scambia(a: int, b: int) -> void:
	var x = S["carte"][a]
	S["carte"][a] = S["carte"][b]
	S["carte"][b] = x

# ------------------------------------------------------------------ la partita
func partita() -> void:
	# 1. ognuno guarda la propria carta
	S["fase"] = "rivela"
	_narra("La tua carta", "Guardate in segreto la vostra carta sul telefono, poi toccate HO VISTO.", "notte")
	var l := []
	for i in S["n"]:
		var c: Dictionary = G(i)["iniz"]
		_fatto(i, {"t": "vista", "p": i, "r": c["r"]})
		informa(i, "La tua carta all'inizio: %s." % Dati.nome(c["r"]), [{"a": c["a"], "n": Dati.nome(c["r"])}])
		l.append([i, _d_visto("La tua carta", "Sei %s. %s" % [Dati.nome(c["r"]), Dati.abilita(c["r"])], [{"a": c["a"], "n": Dati.nome(c["r"])}])])
	await chiedi_tutti(l)
	# 2. la notte
	await _notte()
	# 3. il giorno: si discute finché il tavolo non apre il voto
	S["fase"] = "giorno"
	S["passo"] = ""
	_film({"t": "giorno", "n": 1}, "Si fa giorno")
	evento.emit({"t": "scena", "scena": "giorno"})
	_narra("Si fa giorno", "Svegliatevi tutti! Chi è il Lupo Mannaro? Discutete: dal telefono potete dichiarare il vostro ruolo e quello che avete scoperto.", "giorno")
	_diario("È giorno: si discute.")
	for k in S["artefatti"].keys():
		var a := Dati.artefatto(str(S["artefatti"][k]))
		informa(int(k), "Sulla tua carta c'è un artefatto: %s. %s" % [a["nome"], a["effetto"]], [{"art": a["id"], "n": a["nome"]}])
	cambiato.emit()
	await _al_voto
	# 4. il voto
	await _voto()

## dal tavolo (fine della discussione) o dal telefono (dichiarazioni)
func comando(c: Dictionary) -> void:
	match str(c.get("k", "")):
		"voto":
			if S["fase"] == "giorno":
				S["fase"] = "voto"
				_al_voto.emit()
		"dichiara":
			if S["fase"] != "giorno":
				return
			var p := int(c.get("p", -1))
			if p < 0 or p >= S["n"]:
				return
			var d: Dictionary = c.get("d", {})
			# si annuncia solo ciò che è nuovo
			var gia: Dictionary = S["dich"].get(str(p), {})
			var nuove := []
			for x in d.get("info", []):
				if not x in gia.get("info", []) and not x in nuove:
					nuove.append(x)
			var r_n := str(d.get("r", ""))
			if r_n == str(gia.get("r", "")):
				r_n = ""
			d = {"r": r_n, "info": nuove}
			if not Dati.r(str(d.get("r", ""))).is_empty() or (d.get("info", []) as Array).size() > 0:
				var vecchia: Dictionary = S["dich"].get(str(p), {})
				var nuova := {"r": str(d["r"]) if str(d["r"]) != "" else str(vecchia.get("r", "")), "info": vecchia.get("info", []).duplicate()}
				for x in d.get("info", []):
					if nuova["info"].size() < 6:
						nuova["info"].append(x)
				S["dich"][str(p)] = nuova
				for t in frasi(p, d):
					_diario("%s: %s" % [nome(p), t])
				evento.emit({"t": "dichiara", "p": p, "d": d})
				cambiato.emit()

## la dichiarazione in parole (per la TV, il diario e la voce)
func frasi(p: int, d: Dictionary) -> Array:
	var l := []
	if str(d.get("r", "")) != "":
		l.append("«Sono %s.»" % _art(str(d["r"])))
	for x in d.get("info", []):
		l.append(frase_info(x))
	return l

const ARTICOLI := {"sentinel": "la", "doppelganger": "il", "werewolf": "un", "alpha_wolf": "il", "mystic_wolf": "il",
	"dream_wolf": "il", "minion": "il", "mason": "un", "seer": "la", "apprentice_seer": "l'", "paranormal_investigator": "l'",
	"robber": "il", "witch": "la", "troublemaker": "il", "village_idiot": "lo", "aura_seer": "la", "drunk": "l'",
	"insomniac": "l'", "revealer": "il", "curator": "il", "bodyguard": "la", "hunter": "il", "prince": "il",
	"cursed": "il", "tanner": "il", "villager": "un"}

func _art(r: String) -> String:
	var a := str(ARTICOLI.get(r, ""))
	if a == "":
		return Dati.nome(r)
	return a + ("" if a.ends_with("'") else " ") + Dati.nome(r)

func frase_info(x: Dictionary) -> String:
	var p := int(x.get("p", -1))
	var q := int(x.get("q", -1))
	var r := str(x.get("r", ""))
	var np := nome(p) if p >= 0 and p < S["n"] else "?"
	var nq := nome(q) if q >= 0 and q < S["n"] else "?"
	match str(x.get("t", "")):
		"vista":
			return "«Ho visto la carta di %s: era %s.»" % [np, Dati.nome(r)]
		"centro":
			return "«Al centro c'è %s.»" % Dati.nome(r)
		"scambio":
			return "«Ho scambiato le carte di %s e %s.»" % [np, nq]
		"dato":
			return "«Ho preso %s dal centro e l'ho data a %s.»" % [Dati.nome(r), np]
		"ruota":
			return "«Ho spostato tutte le carte di un posto verso %s.»" % ("sinistra" if str(x.get("v", "s")) == "s" else "destra")
		"aura":
			return "«Stanotte %s ha guardato o spostato una carta.»" % np
		"preso":
			return "«Ho preso la carta di %s: era %s.»" % [np, Dati.nome(r)]
		"mia":
			return "«Alla fine della notte la mia carta era %s.»" % Dati.nome(r)
		"sospetto":
			return "«Secondo me %s è un Lupo.»" % np
		"fidato":
			return "«Mi fido di %s.»" % np
	return ""

# ------------------------------------------------------------------ la notte
func _notte() -> void:
	S["fase"] = "notte"
	_film({"t": "notte", "n": 1}, "La notte")
	evento.emit({"t": "scena", "scena": "notte"})
	_narra("Cala la notte", "Tutti chiudono gli occhi. Quando il Narratore chiama il vostro ruolo, guardate il telefono.", "notte")
	await attendi.call(4.0)
	var in_gioco: Array = S["mazzo"]
	var lupi_in_gioco := false
	for r in in_gioco:
		if Dati.lupo(r):
			lupi_in_gioco = true
	for passo in Dati.notte():
		if not passo in in_gioco and not (passo == "werewolf" and lupi_in_gioco):
			continue
		S["passo"] = passo
		var testo := _chiamata(passo)
		_narra(Dati.nome(passo), testo, "notte")
		cambiato.emit()
		var t0 := Time.get_ticks_msec()
		await _passo(passo)
		# anche se il ruolo è al centro, il Narratore aspetta: nessuno deve capire chi si è svegliato
		var passati := (Time.get_ticks_msec() - t0) / 1000.0
		await attendi.call(maxf(1.0, 6.0 - passati))
	S["passo"] = ""
	_narra("L'alba", "La notte è finita. Le carte sono dove sono: nessuno può più guardarle.", "alba")
	evento.emit({"t": "scena", "scena": "alba"})
	await attendi.call(3.0)

func _chiamata(passo: String) -> String:
	match passo:
		"sentinel": return "Sentinella, svegliati. Puoi mettere lo scudo sulla carta di un altro giocatore."
		"doppelganger": return "Doppelgänger, svegliati. Guarda la carta di un altro giocatore: diventi quel ruolo."
		"werewolf": return "Lupi Mannari, svegliatevi e riconoscetevi. Se c'è un solo Lupo, può guardare una carta al centro."
		"alpha_wolf": return "Lupo Alfa, scambia la carta Lupo del centro con la carta di un giocatore che non è un Lupo."
		"mystic_wolf": return "Lupo Mistico, puoi guardare la carta di un altro giocatore."
		"minion": return "Servitore, svegliati: ecco chi sono i Lupi Mannari."
		"mason": return "Massoni, svegliatevi e riconoscetevi."
		"seer": return "Veggente, svegliati. Puoi guardare la carta di un altro giocatore o due carte al centro."
		"apprentice_seer": return "Apprendista Veggente, puoi guardare una carta al centro."
		"paranormal_investigator": return "Investigatore del Paranormale, puoi guardare fino a due carte di altri giocatori."
		"robber": return "Ladro, puoi scambiare la tua carta con quella di un altro giocatore e guardarla."
		"witch": return "Strega, puoi guardare una carta al centro e scambiarla con la carta di un giocatore."
		"troublemaker": return "Combinaguai, puoi scambiare le carte di altri due giocatori."
		"village_idiot": return "Scemo del Villaggio, puoi spostare tutte le carte degli altri di un posto."
		"aura_seer": return "Veggente dell'Aura, ecco chi ha guardato o spostato una carta stanotte."
		"drunk": return "Ubriacone, scambia la tua carta con una al centro senza guardarla."
		"insomniac": return "Insonne, svegliati e guarda la tua carta."
		"revealer": return "Rivelatore, puoi girare a faccia in su la carta di un altro giocatore."
		"curator": return "Curatore, puoi mettere un artefatto sulla carta di un giocatore."
	return ""

## chi si sveglia per questo passo e cosa fa
func _passo(passo: String) -> void:
	var chi := []
	for p in S["n"]:
		var r := ruolo_notte(p) if passo in ["werewolf", "minion", "mason", "insomniac"] else str(G(p)["iniz"]["r"])
		if passo == "werewolf":
			if Dati.lupo(r) and r != "dream_wolf":
				chi.append(p)
		elif r == passo:
			chi.append(p)
	# il Doppelgänger che ha copiato Rivelatore o Curatore si sveglia subito dopo l'originale
	if passo in ["revealer", "curator"]:
		for p in S["n"]:
			if G(p)["iniz"]["r"] == "doppelganger" and str(G(p)["copia"]) == passo:
				chi.append(p)
	match passo:
		"werewolf":
			await _lupi(chi)
		"minion":
			await _servitore(chi)
		"mason":
			await _massoni(chi)
		_:
			for p in chi:
				await _fai(p, passo)

func _fai(p: int, r: String) -> void:
	match r:
		"sentinel": await _sentinella(p)
		"doppelganger": await _doppel(p)
		"alpha_wolf": await _alfa(p)
		"mystic_wolf": await _mistico(p)
		"seer": await _veggente(p)
		"apprentice_seer": await _apprendista(p)
		"paranormal_investigator": await _investigatore(p)
		"robber": await _ladro(p)
		"witch": await _strega(p)
		"troublemaker": await _combinaguai(p)
		"village_idiot": await _scemo(p)
		"aura_seer": await _aura(p)
		"drunk": await _ubriacone(p)
		"insomniac": await _insonne(p)
		"revealer": await _rivelatore(p)
		"curator": await _curatore(p)

func _sentinella(p: int) -> void:
	var c := await chiedi(p, _d_giocatori("Sentinella", "Su quale carta metti lo scudo? Nessuno potrà guardarla o spostarla.", _altri(p, true), 0, 1))
	if c.is_empty():
		informa(p, "Non hai messo lo scudo.")
		_storia("La Sentinella (%s) non mette lo scudo." % nome(p))
		return
	S["scudi"].append(int(c[0]))
	informa(p, "Hai messo lo scudo sulla carta di %s." % nome(int(c[0])))
	_storia("La Sentinella (%s) mette lo scudo sulla carta di %s." % [nome(p), nome(int(c[0]))], {"t": "protegge", "a": p, "b": int(c[0])})
	_diario("Lo scudo della Sentinella è sulla carta di %s." % nome(int(c[0])))

func _doppel(p: int) -> void:
	var c := await chiedi(p, _d_giocatori("Doppelgänger", "Di chi guardi la carta? Diventerai quel ruolo.", _altri(p), 1, 1))
	if c.is_empty():
		return
	var j := int(c[0])
	_agito(p)
	var r := ruolo_carta(carta(j))
	G(p)["copia"] = r
	carta(p)["c"] = r
	_fatto(p, {"t": "vista", "p": j, "r": r})
	informa(p, "Hai guardato la carta di %s: è %s. Ora sei %s anche tu." % [nome(j), Dati.nome(r), Dati.nome(r)], [_vista(j)])
	_storia("Il Doppelgänger (%s) guarda la carta di %s (%s) e diventa %s." % [nome(p), nome(j), Dati.nome(r), Dati.nome(r)], {"t": "guarda", "a": p, "b": j})
	await chiedi(p, _d_visto("Doppelgänger", "%s è %s: ora sei %s. %s" % [nome(j), Dati.nome(r), Dati.nome(r), Dati.abilita(r)], [_vista(j)]))
	if r in IMMEDIATI:
		await _fai(p, r)

func _lupi(chi: Array) -> void:
	var tutti := []
	for p in S["n"]:
		if Dati.lupo(ruolo_notte(p)):
			tutti.append(p)
	if chi.is_empty():
		return
	var nomi := []
	for p in tutti:
		nomi.append(nome(p) + (" (Lupo Sognatore, dorme)" if ruolo_notte(p) == "dream_wolf" else ""))
	var l := []
	for p in chi:
		if tutti.size() == 1:
			l.append([p, _d_scelta("Lupo Mannaro", "Sei l'unico Lupo. Vuoi guardare una carta al centro?", [["si", "Guardo una carta"], ["no", "No"]])])
		else:
			l.append([p, _d_visto("Lupi Mannari", "I Lupi sono: %s." % ", ".join(nomi), [])])
	var r := await chiedi_tutti(l)
	for p in chi:
		_fatto(p, {"t": "lupi", "l": tutti.duplicate()})
		if tutti.size() > 1:
			informa(p, "I Lupi Mannari sono: %s." % ", ".join(nomi))
	_storia("I Lupi si riconoscono: %s." % (", ".join(nomi) if nomi.size() > 0 else "nessuno"), {"t": "lupi", "l": tutti.duplicate()} if tutti.size() > 0 else {})
	if tutti.size() == 1 and r.get(chi[0], []) == ["si"]:
		var p: int = chi[0]
		var c := await chiedi(p, _d_centro("Lupo solitario", "Quale carta del centro guardi?"))
		if not c.is_empty():
			var k := int(c[0])
			_agito(p)
			_fatto(p, {"t": "vista", "p": k, "r": ruolo_carta(carta(k))})
			informa(p, "Sei l'unico Lupo. Al centro (carta %d) c'è %s." % [k - S["n"] + 1, nome_carta(carta(k))], [_vista(k)])
			_storia("Il Lupo solitario (%s) guarda una carta al centro: %s." % [nome(p), nome_carta(carta(k))], {"t": "guarda", "a": p, "b": -1})
			await chiedi(p, _d_visto("Lupo solitario", "Al centro c'è %s." % nome_carta(carta(k)), [_vista(k)]))
	elif tutti.size() == 1:
		informa(chi[0], "Sei l'unico Lupo Mannaro.")

func _alfa(p: int) -> void:
	var l := []
	for j in _altri(p):
		if not Dati.lupo(ruolo_carta(carta(j))):
			l.append(j)
	if l.is_empty() or not S["alfa"]:
		return
	var c := await chiedi(p, _d_giocatori("Lupo Alfa", "A chi dai la carta Lupo del centro? Diventerà un Lupo.", l, 1, 1))
	if c.is_empty():
		return
	var j := int(c[0])
	_agito(p)
	_scambia(j, centro(3))
	_fatto(p, {"t": "scambio", "a": j, "b": centro(3)})
	_fatto(p, {"t": "vista", "p": j, "r": "werewolf"})
	informa(p, "Hai dato la carta Lupo del centro a %s: ora è un Lupo." % nome(j))
	_storia("Il Lupo Alfa (%s) dà la carta Lupo del centro a %s." % [nome(p), nome(j)], {"t": "visita", "a": p, "b": j})

func _mistico(p: int) -> void:
	var c := await chiedi(p, _d_giocatori("Lupo Mistico", "Di chi guardi la carta?", _altri(p), 0, 1))
	if c.is_empty():
		return
	var j := int(c[0])
	_agito(p)
	_fatto(p, {"t": "vista", "p": j, "r": ruolo_carta(carta(j))})
	informa(p, "La carta di %s è %s." % [nome(j), nome_carta(carta(j))], [_vista(j)])
	_storia("Il Lupo Mistico (%s) guarda la carta di %s: %s." % [nome(p), nome(j), nome_carta(carta(j))], {"t": "guarda", "a": p, "b": j})
	await chiedi(p, _d_visto("Lupo Mistico", "%s è %s." % [nome(j), nome_carta(carta(j))], [_vista(j)]))

func _servitore(chi: Array) -> void:
	if chi.is_empty():
		return
	var nomi := []
	for p in S["n"]:
		if Dati.lupo(ruolo_notte(p)):
			nomi.append(nome(p))
	var t := ("I Lupi Mannari sono: %s." % ", ".join(nomi)) if nomi.size() > 0 else "Non c'è nessun Lupo tra i giocatori: sono tutti al centro."
	var lupi := []
	for p in S["n"]:
		if Dati.lupo(ruolo_notte(p)):
			lupi.append(p)
	var l := []
	for p in chi:
		_fatto(p, {"t": "lupi", "l": lupi})
		informa(p, t)
		l.append([p, _d_visto("Servitore", t, [])])
	_storia("Il Servitore vede i Lupi: %s." % (", ".join(nomi) if nomi.size() > 0 else "nessuno"))
	await chiedi_tutti(l)

func _massoni(chi: Array) -> void:
	if chi.is_empty():
		return
	var l := []
	for p in chi:
		var altri := []
		for q in chi:
			if q != p:
				altri.append(nome(q))
		var t := ("L'altro Massone è %s." % ", ".join(altri)) if altri.size() > 0 else "Sei l'unico Massone: l'altra carta è al centro."
		_fatto(p, {"t": "massoni", "l": chi.duplicate()})
		informa(p, t)
		l.append([p, _d_visto("Massone", t, [])])
	await chiedi_tutti(l)

func _veggente(p: int) -> void:
	var c := await chiedi(p, _d_scelta("Veggente", "Cosa vuoi guardare?", [["g", "La carta di un giocatore"], ["c", "Due carte al centro"], ["n", "Niente"]]))
	if c == ["g"]:
		var g := await chiedi(p, _d_giocatori("Veggente", "Di chi guardi la carta?", _altri(p), 1, 1))
		if g.is_empty():
			return
		var j := int(g[0])
		_agito(p)
		_fatto(p, {"t": "vista", "p": j, "r": ruolo_carta(carta(j))})
		informa(p, "La carta di %s è %s." % [nome(j), nome_carta(carta(j))], [_vista(j)])
		_storia("La Veggente (%s) guarda la carta di %s: %s." % [nome(p), nome(j), nome_carta(carta(j))], {"t": "guarda", "a": p, "b": j})
		await chiedi(p, _d_visto("Veggente", "%s è %s." % [nome(j), nome_carta(carta(j))], [_vista(j)]))
	elif c == ["c"]:
		var k := await chiedi(p, _d_centro("Veggente", "Scegli due carte al centro.", 2, 2))
		if k.size() < 2:
			return
		_agito(p)
		var a := int(k[0])
		var b := int(k[1])
		_fatto(p, {"t": "vista", "p": a, "r": ruolo_carta(carta(a))})
		_fatto(p, {"t": "vista", "p": b, "r": ruolo_carta(carta(b))})
		informa(p, "Al centro ci sono %s e %s." % [nome_carta(carta(a)), nome_carta(carta(b))], [_vista(a), _vista(b)])
		_storia("La Veggente (%s) guarda due carte al centro: %s e %s." % [nome(p), nome_carta(carta(a)), nome_carta(carta(b))], {"t": "guarda", "a": p, "b": -1})
		await chiedi(p, _d_visto("Veggente", "Al centro: %s e %s." % [nome_carta(carta(a)), nome_carta(carta(b))], [_vista(a), _vista(b)]))

func _apprendista(p: int) -> void:
	var k := await chiedi(p, _d_centro("Apprendista Veggente", "Quale carta del centro guardi?", 0, 1))
	if k.is_empty():
		return
	var a := int(k[0])
	_agito(p)
	_fatto(p, {"t": "vista", "p": a, "r": ruolo_carta(carta(a))})
	informa(p, "Al centro c'è %s." % nome_carta(carta(a)), [_vista(a)])
	_storia("L'Apprendista Veggente (%s) guarda una carta al centro: %s." % [nome(p), nome_carta(carta(a))], {"t": "guarda", "a": p, "b": -1})
	await chiedi(p, _d_visto("Apprendista Veggente", "Al centro c'è %s." % nome_carta(carta(a)), [_vista(a)]))

func _investigatore(p: int) -> void:
	var visti := []
	for volta in 2:
		var l := []
		for j in _altri(p):
			if not j in visti:
				l.append(j)
		var c := await chiedi(p, _d_giocatori("Investigatore", "Di chi guardi la carta?" if volta == 0 else "Vuoi guardare un'altra carta?", l, 0, 1))
		if c.is_empty():
			return
		var j := int(c[0])
		visti.append(j)
		_agito(p)
		var r := ruolo_carta(carta(j))
		_fatto(p, {"t": "vista", "p": j, "r": r})
		var base := str(carta(j)["r"])
		var diventa := ""
		if Dati.lupo(base):
			diventa = "lupi"
		elif base == "tanner":
			diventa = "conciatore"
		informa(p, "La carta di %s è %s.%s" % [nome(j), nome_carta(carta(j)), (" Ora sei della sua squadra: " + ("Lupi Mannari." if diventa == "lupi" else "vinci se muori, come il Conciatore.")) if diventa != "" else ""], [_vista(j)])
		_storia("L'Investigatore (%s) guarda la carta di %s: %s." % [nome(p), nome(j), nome_carta(carta(j))], {"t": "guarda", "a": p, "b": j})
		await chiedi(p, _d_visto("Investigatore", "%s è %s.%s" % [nome(j), nome_carta(carta(j)), " Ora sei della sua squadra." if diventa != "" else ""], [_vista(j)]))
		if diventa != "":
			carta(p)["t"] = diventa
			_storia("L'Investigatore (%s) passa alla squadra %s." % [nome(p), "dei Lupi" if diventa == "lupi" else "del Conciatore"])
			return

func _ladro(p: int) -> void:
	if scudato(p):
		informa(p, "La tua carta ha lo scudo: non puoi rubare.")
		return
	var c := await chiedi(p, _d_giocatori("Ladro", "Con chi scambi la tua carta?", _altri(p), 0, 1))
	if c.is_empty():
		return
	var j := int(c[0])
	_agito(p)
	_scambia(p, j)
	_fatto(p, {"t": "scambio", "a": p, "b": j})
	_fatto(p, {"t": "vista", "p": p, "r": ruolo_carta(carta(p))})
	informa(p, "Hai preso la carta di %s: ora sei %s." % [nome(j), nome_carta(carta(p))], [_vista(p)])
	_storia("Il Ladro (%s) scambia la sua carta con quella di %s e diventa %s." % [nome(p), nome(j), nome_carta(carta(p))], {"t": "ruba", "a": p, "b": j})
	await chiedi(p, _d_visto("Ladro", "Ora sei %s." % nome_carta(carta(p)), [_vista(p)]))

func _strega(p: int) -> void:
	var k := await chiedi(p, _d_centro("Strega", "Vuoi guardare una carta al centro? (Se la guardi devi darla a qualcuno.)", 0, 1))
	if k.is_empty():
		return
	var a := int(k[0])
	_agito(p)
	var vista := _vista(a)
	var l := []
	for j in S["n"]:
		if not scudato(j):
			l.append(j)
	var c := await chiedi(p, _d_giocatori("Strega", "Al centro c'è %s. A chi la dai? (Puoi darla anche a te.)" % nome_carta(carta(a)), l, 1, 1))
	var j := int(c[0]) if not c.is_empty() else p
	_fatto(p, {"t": "vista", "p": a, "r": ruolo_carta(carta(a))})
	_scambia(a, j)
	_fatto(p, {"t": "scambio", "a": a, "b": j})
	informa(p, "Al centro c'era %s: l'hai data a %s." % [vista["n"], "te stessa" if j == p else nome(j)], [vista])
	_storia("La Strega (%s) prende %s dal centro e la dà a %s." % [nome(p), vista["n"], nome(j)], {"t": "visita", "a": p, "b": j})

func _combinaguai(p: int) -> void:
	var l := _altri(p)
	if l.size() < 2:
		return
	var c := await chiedi(p, _d_giocatori("Combinaguai", "Scegli due giocatori: scambi le loro carte (senza guardarle).", l, 0, 2))
	if c.size() < 2:
		return
	_agito(p)
	_scambia(int(c[0]), int(c[1]))
	_fatto(p, {"t": "scambio", "a": int(c[0]), "b": int(c[1])})
	informa(p, "Hai scambiato le carte di %s e %s." % [nome(int(c[0])), nome(int(c[1]))])
	_storia("Il Combinaguai (%s) scambia le carte di %s e %s." % [nome(p), nome(int(c[0])), nome(int(c[1]))], {"t": "scambia", "a": p, "b": int(c[0]), "c": int(c[1])})

func _scemo(p: int) -> void:
	var c := await chiedi(p, _d_scelta("Scemo del Villaggio", "Sposti tutte le carte degli altri di un posto?", [["s", "Verso sinistra"], ["d", "Verso destra"], ["n", "No"]]))
	if c == ["n"] or c.is_empty():
		return
	var pos := []
	for j in S["n"]:
		if j != p and not scudato(j):
			pos.append(j)
	if pos.size() < 2:
		return
	_agito(p)
	var carte := []
	for j in pos:
		carte.append(S["carte"][j])
	# a sinistra: ogni carta va al giocatore precedente (in senso orario)
	for k in pos.size():
		if c == ["s"]:
			S["carte"][pos[k]] = carte[(k + 1) % pos.size()]
		else:
			S["carte"][pos[k]] = carte[(k - 1 + pos.size()) % pos.size()]
	var verso := "sinistra" if c == ["s"] else "destra"
	_fatto(p, {"t": "ruota", "l": pos, "v": c[0]})
	informa(p, "Hai spostato le carte degli altri di un posto verso %s." % verso)
	_storia("Lo Scemo del Villaggio (%s) sposta le carte degli altri verso %s." % [nome(p), verso], {"t": "sveglia", "a": p})

func _aura(p: int) -> void:
	var nomi := []
	for j in S["agito"]:
		if j != p:
			nomi.append(nome(j))
	var t := ("Stanotte hanno guardato o spostato una carta: %s." % ", ".join(nomi)) if nomi.size() > 0 else "Stanotte nessuno ha guardato o spostato carte."
	var ag := []
	for j in S["agito"]:
		if j != p:
			ag.append(j)
	_fatto(p, {"t": "aura", "l": ag})
	informa(p, t)
	_storia("La Veggente dell'Aura (%s) vede chi ha agito: %s." % [nome(p), ", ".join(nomi) if nomi.size() > 0 else "nessuno"], {"t": "sveglia", "a": p})
	await chiedi(p, _d_visto("Veggente dell'Aura", t, []))

func _ubriacone(p: int) -> void:
	if scudato(p):
		informa(p, "La tua carta ha lo scudo: non puoi scambiarla.")
		return
	var k := await chiedi(p, _d_centro("Ubriacone", "Quale carta del centro prendi? Non saprai cosa è."))
	var a := int(k[0]) if not k.is_empty() else centro(rng.randi() % 3)
	_scambia(p, a)
	_fatto(p, {"t": "scambio", "a": p, "b": a})
	informa(p, "Hai scambiato la tua carta con la carta %d del centro: non sai più chi sei." % (a - S["n"] + 1))
	_storia("L'Ubriacone (%s) prende la carta %d del centro: ora è %s." % [nome(p), a - S["n"] + 1, nome_carta(carta(p))], {"t": "guarda", "a": p, "b": -1})

func _insonne(p: int) -> void:
	if scudato(p):
		informa(p, "La tua carta ha lo scudo: non puoi guardarla.")
		return
	_fatto(p, {"t": "vista", "p": p, "r": ruolo_carta(carta(p))})
	informa(p, "Alla fine della notte la tua carta è %s." % nome_carta(carta(p)), [_vista(p)])
	_storia("L'Insonne (%s) guarda la sua carta: %s." % [nome(p), nome_carta(carta(p))], {"t": "sveglia", "a": p})
	await chiedi(p, _d_visto("Insonne", "La tua carta ora è %s." % nome_carta(carta(p)), [_vista(p)]))

func _rivelatore(p: int) -> void:
	var c := await chiedi(p, _d_giocatori("Rivelatore", "Di chi giri la carta a faccia in su?", _altri(p), 0, 1))
	if c.is_empty():
		return
	var j := int(c[0])
	_agito(p)
	var r := ruolo_carta(carta(j))
	_fatto(p, {"t": "vista", "p": j, "r": r})
	var base := str(carta(j)["r"])
	if Dati.lupo(base) or base == "tanner":
		informa(p, "La carta di %s è %s: la rigiri coperta." % [nome(j), nome_carta(carta(j))], [_vista(j)])
		_storia("Il Rivelatore (%s) gira la carta di %s: %s, e la rigira coperta." % [nome(p), nome(j), nome_carta(carta(j))], {"t": "guarda", "a": p, "b": j})
		await chiedi(p, _d_visto("Rivelatore", "%s è %s: resta coperta." % [nome(j), nome_carta(carta(j))], [_vista(j)]))
	else:
		S["scoperte"].append(j)
		informa(p, "La carta di %s è %s: resta scoperta per tutti." % [nome(j), nome_carta(carta(j))], [_vista(j)])
		_storia("Il Rivelatore (%s) scopre la carta di %s: %s." % [nome(p), nome(j), nome_carta(carta(j))], {"t": "guarda", "a": p, "b": j})
		_diario("La carta di %s è scoperta: %s." % [nome(j), nome_carta(carta(j))])

func _curatore(p: int) -> void:
	var l := []
	for j in S["n"]:
		if not S["artefatti"].has(str(j)) and not scudato(j):
			l.append(j)
	var c := await chiedi(p, _d_giocatori("Curatore", "Su quale carta metti un artefatto? (Anche la tua.)", l, 0, 1))
	if c.is_empty():
		return
	var j := int(c[0])
	var arts := []
	for a in Dati.artefatti():
		arts.append(a["id"])
	var a: String = arts[rng.randi() % arts.size()]
	S["artefatti"][str(j)] = a
	informa(p, "Hai messo un artefatto sulla carta di %s." % ("te stesso" if j == p else nome(j)))
	_storia("Il Curatore (%s) mette sulla carta di %s l'artefatto: %s." % [nome(p), nome(j), Dati.artefatto(a)["nome"]], {"t": "visita", "a": p, "b": j})
	_diario("C'è un artefatto sulla carta di %s." % nome(j))

# ------------------------------------------------------------------ voto e fine
func _voto() -> void:
	S["fase"] = "voto"
	S["passo"] = ""
	evento.emit({"t": "scena", "scena": "voto"})
	_narra("Il voto", "Tutti insieme: votate sul telefono chi uccidere. Chi prende più voti muore (almeno 2 voti).", "voto")
	var l := []
	for p in S["n"]:
		l.append([p, _d_giocatori("Il voto", "Chi vuoi uccidere?", _altri(p, true), 1, 1)])
	var r := await chiedi_tutti(l)
	for p in r:
		if r[p].size() > 0:
			S["voti"][str(p)] = int(r[p][0])
	_esito()

func conta_voti() -> Dictionary:
	var c := {}
	for k in S["voti"]:
		var t := int(S["voti"][k])
		c[t] = int(c.get(t, 0)) + 1
	return c

func _esito() -> void:
	var conta := conta_voti()
	# il Maledetto votato da un Lupo diventa Lupo
	S["maledetto_lupo"] = {}
	for p in S["n"]:
		if ruolo_finale(p) == "cursed":
			for k in S["voti"]:
				if int(S["voti"][k]) == p and e_lupo_finale(int(k)):
					S["maledetto_lupo"][str(p)] = true
	var protetti := []
	for p in S["n"]:
		var rf := ruolo_finale(p)
		if rf == "bodyguard" and S["voti"].has(str(p)):
			protetti.append(int(S["voti"][str(p)]))
		if rf == "prince":
			protetti.append(p)
	var max_v := 0
	for p in conta:
		if not p in protetti and int(conta[p]) >= 2:
			max_v = maxi(max_v, int(conta[p]))
	var morti := []
	if max_v >= 2:
		for p in conta:
			if int(conta[p]) == max_v and not p in protetti:
				morti.append(int(p))
	var vf := {}
	for k2 in S["voti"]:
		vf[k2] = int(S["voti"][k2])
	_film({"t": "voto_finale", "v": vf, "morti": morti.duplicate()}, "Il voto")
	# il Cacciatore porta con sé chi ha votato
	var k := 0
	while k < morti.size():
		var h: int = morti[k]
		if ruolo_finale(h) == "hunter" and S["voti"].has(str(h)):
			var t := int(S["voti"][str(h)])
			if not t in morti and not t in protetti:
				morti.append(t)
				_storia("Il Cacciatore (%s) porta con sé %s." % [nome(h), nome(t)], {"t": "spara", "a": h, "b": t})
		k += 1
	morti.sort()
	S["morti"] = morti
	# chi vince
	var lupi := []
	var servi := []
	for p in S["n"]:
		if e_lupo_finale(p):
			lupi.append(p)
		elif ruolo_finale(p) == "minion" and squadra_finale(p) == "lupi":
			servi.append(p)
	var lupo_morto := false
	var conc_morto := false
	var servo_morto := false
	for p in morti:
		if p in lupi:
			lupo_morto = true
		if squadra_finale(p) == "conciatore":
			conc_morto = true
		if p in servi:
			servo_morto = true
	var vince_villaggio := false
	var vincono_lupi := false
	var motivo := ""
	if lupi.size() > 0:
		vince_villaggio = lupo_morto
		vincono_lupi = not lupo_morto and not conc_morto
		if lupo_morto:
			motivo = "È morto un Lupo Mannaro."
		elif conc_morto:
			motivo = "È morto il Conciatore: vince solo lui, i Lupi non vincono."
		else:
			motivo = "Nessun Lupo Mannaro è morto."
	else:
		if servi.size() > 0:
			var altri_morti := false
			for p in morti:
				if not p in servi:
					altri_morti = true
			vincono_lupi = altri_morti and not servo_morto and not conc_morto
			vince_villaggio = morti.is_empty() or servo_morto
		else:
			vince_villaggio = morti.is_empty()
		if morti.is_empty():
			motivo = "Nessun Lupo tra i giocatori e nessuno è morto."
		elif conc_morto:
			motivo = "Nessun Lupo tra i giocatori ed è morto il Conciatore."
		else:
			motivo = "Nessun Lupo tra i giocatori, ma è morto un innocente."
	var vincitori := []
	for p in S["n"]:
		var sq := squadra_finale(p)
		var v := false
		if sq == "conciatore":
			v = p in morti
		elif sq == "lupi":
			v = vincono_lupi
		else:
			v = vince_villaggio
		if v:
			vincitori.append(p)
	var squadre := []
	if vince_villaggio:
		squadre.append("villaggio")
	if vincono_lupi:
		squadre.append("lupi")
	if conc_morto:
		squadre.append("conciatore")
	S["esito"] = {"squadre": squadre, "vincitori": vincitori, "motivo": motivo}
	S["fase"] = "fine"
	for p in morti:
		_diario("%s muore: era %s." % [nome(p), Dati.nome(ruolo_finale(p))])
		evento.emit({"t": "morte", "p": p})
	if morti.is_empty():
		_diario("Nessuno muore.")
	var titolo := "Nessuno vince"
	if squadre.size() > 0:
		var nomi := {"villaggio": "il Villaggio", "lupi": "i Lupi Mannari", "conciatore": "il Conciatore"}
		var t := []
		for s in squadre:
			t.append(nomi[s])
		titolo = ("Vincono " if squadre.size() > 1 or squadre[0] == "lupi" else "Vince ") + " e ".join(t)
	evento.emit({"t": "fine", "titolo": titolo, "motivo": motivo, "squadre": squadre})
	cambiato.emit()

# ------------------------------------------------------------------ stato per la TV e per i telefoni
func pubblico() -> Dictionary:
	var fine: bool = S["fase"] == "fine"
	var g := []
	for i in S["n"]:
		var x := G(i)
		var d := {"n": x["n"], "b": x["bot"], "s": x["slot"], "pronto": not domande.has(i)}
		if S["dich"].has(str(i)):
			d["d"] = S["dich"][str(i)]
		if i in S["scoperte"] or fine:
			d["c"] = carta(i)["a"]
			d["cn"] = nome_carta(carta(i))
		if S["artefatti"].has(str(i)):
			d["art"] = S["artefatti"][str(i)] if fine else "?"
		if fine:
			d["i"] = x["iniz"]["a"]
			d["in"] = Dati.nome(x["iniz"]["r"])
			d["rf"] = ruolo_finale(i)
			d["sq"] = squadra_finale(i)
			d["morto"] = i in S["morti"]
			d["vince"] = i in S["esito"].get("vincitori", [])
			if S["voti"].has(str(i)):
				d["voto"] = int(S["voti"][str(i)])
		elif S["fase"] == "voto":
			d["votato"] = S["voti"].has(str(i)) or (not domande.has(i))
		g.append(d)
	var out := {"fase": S["fase"], "passo": S["passo"], "g": g, "scudi": S["scudi"], "mazzo": S["mazzo"], "alfa": S["alfa"],
		"log": S["log"].slice(-30)}
	if fine:
		var c := []
		for k in (4 if S["alfa"] else 3):
			c.append({"a": carta(centro(k))["a"], "n": nome_carta(carta(centro(k)))})
		out["centro"] = c
		out["storia"] = S["storia"]
		out["esito"] = S["esito"]
	return out

func segreto(i: int) -> Dictionary:
	var g := G(i)
	var d := {"r": g["iniz"]["r"], "a": g["iniz"]["a"], "note": g["note"].slice(-12), "d": domande.get(i, {})}
	if str(g["copia"]) != "":
		d["copia"] = g["copia"]
	return d

func carica(s: Dictionary) -> void:
	S = s
