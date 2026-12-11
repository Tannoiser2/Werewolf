extends Control
## Il tavolo (TV o iPad collegato alla TV): sala d'attesa con QR code, poi il villaggio.
## Qui gira il Narratore (Motore) e da qui parte lo stato per i telefoni. Ogni giocatore vede in segreto sul
## proprio telefono la sua carta, le azioni della notte e ciò che ha scoperto; la TV mostra solo ciò che è pubblico.

const NOMI_FINTI := ["Agnese", "Bartolo", "Celeste", "Duilio", "Ermelinda", "Fosco", "Gemma", "Ilario", "Liduina",
	"Marzio", "Nerina", "Osvaldo", "Pia", "Rodolfo", "Severa"]

var rete: Rete
var vista: Vista
var motore = null        # Motore (una notte) o Classico (più notti)
var schermo := "sala"
var posti := {}          # slot -> {uid, nome, foto, tex}
var opz := {"modo": "classico", "regole": "lupus", "mazzo": "auto", "scelti": [], "finti": 0, "durata": 5, "voce": true, "tre_d": false, "piatto": false}
var piazza: Piazza3D = null   # la piazza 3D (si carica la prima volta che la si accende)
var errore := ""
var veloce := false
var par := {}
var versione := 0
var sporco := false
var narrazione := {"titolo": "", "testo": ""}
var tempo := 0.0          # secondi rimasti di discussione
var tempo_tot := 1.0
var pausa := false
var _tick_bot := 0.0
var _attese := {}
var _bot_coda := []
var aiuto := {}           # finestra di aiuto aperta sulla TV: {sez, pag, sel}
var annuncio := {}        # dichiarazione appena fatta, mostrata in grande per qualche secondo
var _annuncio_t := 0.0
var _annunci := []        # coda delle dichiarazioni da mostrare
var punti := {}           # nome -> partite vinte in questa serata
var fine_info := {}

func apri_aiuto(sez: String, pag: int) -> void:
	aiuto = {"sez": sez, "pag": maxi(pag, 0), "sel": aiuto.get("sel", "")}
	vista.ridisegna()

func aiuto_imposta(sel: String) -> void:
	aiuto["sel"] = sel
	vista.ridisegna()

func chiudi_aiuto() -> void:
	aiuto = {}
	vista.ridisegna()

func _ready() -> void:
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	vista = Vista.new()
	vista.main = self
	add_child(vista)
	vista.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	par = rete.parametri()
	veloce = par.has("veloce")
	opz["finti"] = int(par.get("finti", 0))
	if par.has("mazzo") and str(par["mazzo"]) in Dati.NOMI_MAZZI:
		opz["mazzo"] = str(par["mazzo"])
	if par.has("mazzo") and str(par["mazzo"]) in ["ultimate", "lupus"]:
		cambia_modo(str(par["mazzo"]))
	if par.has("muto"):
		opz["voce"] = false
	if par.has("tred") or par.has("due_d"):
		opz["piatto"] = par.has("due_d")
		attiva_3d.call_deferred(true)
	rete.inizia()
	rete.avvia("")
	if par.has("aiuto"):
		apri_aiuto(str(par["aiuto"]), int(par.get("pag", 0)))
	if par.has("piazza3d") or par.has("piazza2d"):
		vista.visible = false
		var pz := Piazza3D.new()
		pz.piatto = par.has("piazza2d")
		pz.quanti_prova = int(par.get("n", 16))
		Piazza3D._piatto_globale = pz.piatto
		get_tree().root.add_child.call_deferred(pz)
		pz.ready.connect(pz.prova)
		return
	vista.ridisegna()

# ------------------------------------------------------------------ sala d'attesa
func classico() -> bool:
	return opz["modo"] == "classico"

func max_posti() -> int:
	return 10 if not classico() else 15

func min_posti() -> int:
	if not classico():
		return 3
	return 5 if opz["regole"] == "ultimate" else 6

## modo di gioco: "notte" (una notte sola), "ultimate" o "lupus" (classico a più notti)
func cambia_modo(m: String) -> void:
	if m == "notte":
		opz["modo"] = "notte"
		opz["mazzo"] = "classico"
	elif m in ["ultimate", "lupus"]:
		opz["modo"] = "classico"
		opz["regole"] = m
		opz["mazzo"] = "auto"
	opz["scelti"] = []
	opz["finti"] = mini(int(opz["finti"]), maxi(0, max_posti() - posti.size()))
	_pubblica_sala()

func giocatori_sala() -> Array:
	var l := []
	var chiavi := posti.keys()
	chiavi.sort()
	for s in chiavi:
		l.append({"nome": posti[s]["nome"], "slot": s, "bot": false, "uid": posti[s]["uid"]})
	for k in opz["finti"]:
		l.append({"nome": NOMI_FINTI[k], "slot": -1, "bot": true, "uid": ""})
	return l

func mazzo_attuale() -> Array:
	var n := maxi(giocatori_sala().size(), min_posti())
	if classico():
		return opz["scelti"] if opz["mazzo"] == "scelto" else Classico.mazzo(opz["regole"], n)
	if opz["mazzo"] == "misto":
		return []
	if opz["mazzo"] == "scelto":
		return opz["scelti"]
	return Dati.mazzo(opz["mazzo"], n)

func puo_iniziare() -> bool:
	var n := giocatori_sala().size()
	if n < min_posti() or n > max_posti():
		return false
	if classico() and opz["mazzo"] == "scelto":
		return opz["scelti"].size() == n and ("werewolf" in opz["scelti"] or "lt_lupo" in opz["scelti"])
	if opz["mazzo"] == "scelto":
		return opz["scelti"].size() == n + 3 and _ha_lupo(opz["scelti"])
	return true

func _ha_lupo(l: Array) -> bool:
	for r in l:
		if Dati.lupo(r):
			return true
	return false

func capotavola() -> int:
	var k := posti.keys()
	k.sort()
	return k[0] if k.size() > 0 else -1

func cambia_finti(d: int) -> void:
	opz["finti"] = clampi(int(opz["finti"]) + d, 0, mini(NOMI_FINTI.size(), max_posti() - posti.size()))
	_pubblica_sala()

func cambia_mazzo(t: String) -> void:
	if classico():
		if t in ["auto", "scelto"]:
			if t == "scelto" and opz["mazzo"] != "scelto":
				opz["scelti"] = mazzo_attuale().duplicate()
			opz["mazzo"] = t
			_pubblica_sala()
		return
	if t in Dati.NOMI_MAZZI:
		if t == "scelto" and opz["mazzo"] != "scelto":
			opz["scelti"] = Dati.mazzo("classico" if opz["mazzo"] == "misto" else opz["mazzo"], maxi(giocatori_sala().size(), min_posti()))
		opz["mazzo"] = t
		_pubblica_sala()

## sulla TV si tocca una carta per aggiungerla o toglierla dal mazzo scelto
func tocca_ruolo(r: String) -> void:
	if opz["mazzo"] != "scelto":
		opz["scelti"] = mazzo_attuale().duplicate() if opz["mazzo"] != "misto" else []
		opz["mazzo"] = "scelto"
	var l: Array = opz["scelti"]
	var c := l.count(r)
	var nuovo := 0
	var massimo := Dati.copie(r)
	if classico():
		massimo = 4 if r in ["werewolf", "lt_lupo"] else (12 if r in ["villager", "lt_villico"] else 1)
	if r in ["mason", "lt_massone"]:
		nuovo = 0 if c > 0 else 2
	else:
		nuovo = (c + 1) % (massimo + 1)
	while r in l:
		l.erase(r)
	for k in nuovo:
		l.append(r)
	_pubblica_sala()

func cambia_durata(d: int) -> void:
	opz["durata"] = clampi(int(opz["durata"]) + d, 2, 12)
	_pubblica_sala()

func _pubblica_sala() -> void:
	versione += 1
	var l := []
	for g in giocatori_sala():
		l.append({"n": g["nome"], "s": g["slot"], "b": g["bot"]})
	rete.stato({"v": versione, "fase": "sala", "opz": opz, "g": l, "capo": capotavola(), "ok": puo_iniziare(),
		"carte": mazzo_attuale(), "servono": maxi(l.size(), min_posti()) + (0 if classico() else 3), "punti": punti,
		"min": min_posti(), "max": max_posti()})
	vista.ridisegna()

func inizia() -> void:
	if not puo_iniziare():
		return
	var l := giocatori_sala()
	l.shuffle()
	var gl := []
	for g in l:
		gl.append({"n": g["nome"], "bot": g["bot"], "slot": g["slot"], "uid": g["uid"]})
	if classico():
		var mzc: Array = opz["scelti"] if opz["mazzo"] == "scelto" else Classico.mazzo(opz["regole"], gl.size())
		motore = Classico.new()
		motore.prepara(gl, mzc, opz["regole"])
	else:
		var mz: Array = opz["scelti"] if opz["mazzo"] == "scelto" else Dati.mazzo(opz["mazzo"], gl.size())
		motore = Motore.new()
		motore.prepara(gl, mz)
	motore.attendi = _attendi
	motore.domanda.connect(_domanda)
	motore.evento.connect(_evento_motore)
	motore.cambiato.connect(func(): sporco = true)
	schermo = "tavolo"
	fine_info = {}
	_annunci = []
	annuncio = {}
	pausa = false
	narrazione = {"titolo": "Una notte sola" if not classico() else "Il villaggio", "testo": "Ognuno guardi in segreto la propria carta sul telefono."}
	_parla("Benvenuti al villaggio. " + ("Stanotte qualcuno si trasformerà in Lupo Mannaro. " if not classico() else "Fra di voi si nascondono i Lupi Mannari. ") + "Ognuno guardi in segreto la propria carta sul telefono.")
	if opz["tre_d"]:
		_avvia_piazza(gl.size())
	_cambiato()
	motore.partita()

func _attendi(s: float) -> void:
	if veloce:
		s = 0.2
	await get_tree().create_timer(s).timeout
	# lascia finire la voce del Narratore (al massimo qualche secondo in più)
	var extra := 0.0
	while opz["voce"] and rete.parla_occupato() and extra < 8.0 and not veloce:
		await get_tree().create_timer(0.25).timeout
		extra += 0.25
	# con la piazza animata la partita aspetta che le scene (accuse, voti, morti) siano finite:
	# così la narrazione non va avanti mentre in piazza si sta ancora votando
	var scena := 0.0
	while vista_3d() and piazza.pronta and scena < 90.0:
		if motore != null:
			piazza.sincronizza(motore)
			if not piazza.occupata(motore):
				break
		else:
			break
		await get_tree().create_timer(0.25).timeout
		scena += 0.25

## lascia la partita in corso e torna alla sala
func torna_al_menu() -> void:
	if motore != null:
		for c in [[motore.domanda, _domanda], [motore.evento, _evento_motore]]:
			if c[0].is_connected(c[1]):
				c[0].disconnect(c[1])
		for c in motore.cambiato.get_connections():
			motore.cambiato.disconnect(c["callable"])
	_bot_coda = []
	_attese = {}
	_annunci = []
	annuncio = {}
	pausa = false
	# la piazza riparte da capo (le scene in corso si fermano)
	if piazza != null:
		piazza.queue_free()
		piazza = null
		if opz["tre_d"]:
			attiva_3d.call_deferred(true)
	rete.parla("", false)
	nuova_partita()

func nuova_partita() -> void:
	motore = null
	if piazza != null:
		piazza.in_replay = false
		piazza.mostra(false)
	schermo = "sala"
	narrazione = {"titolo": "", "testo": ""}
	vista.fase_sfondo("sala")
	_pubblica_sala()

# ------------------------------------------------------------------ motore -> TV e telefoni
func _domanda(p: int, d: Dictionary) -> void:
	_attese[int(d["id"])] = 0.0
	if motore.G(p)["bot"]:
		var ritardo := randf_range(2.0, 5.0)
		if str(d.get("tipo", "")) == "visto":
			ritardo = randf_range(0.8, 2.5)
		if str(d.get("titolo", "")) in ["Il voto", "I sospettati", "Il ballottaggio"]:
			ritardo = randf_range(1.0, 6.0)
		if veloce:
			ritardo = 0.05
		_bot_coda.append([ritardo, p, d])
	else:
		rete.suono("turno")

func _evento_motore(e: Dictionary) -> void:
	match str(e.get("t", "")):
		"narra":
			narrazione = {"titolo": str(e.get("titolo", "")), "testo": str(e["testo"])}
			_parla(str(e["testo"]))
		"scena":
			vista.fase_sfondo(str(e["scena"]))
			match str(e["scena"]):
				"giorno":
					tempo = float(opz["durata"]) * 60.0
					if veloce:
						tempo = 12.0
					tempo_tot = tempo
					rete.suono("giorno")
				"notte":
					rete.suono("notte")
				"voto":
					rete.suono("voto")
					_annunci = []
					annuncio = {}
					_annuncio_t = 0.0
		"dichiara":
			_annunci.append({"p": int(e["p"]), "d": e["d"]})
		"morte":
			rete.suono("morte")
		"fine":
			rete.suono("fine")
			if par.has("replay_auto"):
				get_tree().create_timer(4.0).timeout.connect(rivedi)
			fine_info = e
			for p in motore.S["esito"]["vincitori"]:
				var n: String = motore.nome(p)
				punti[n] = int(punti.get(n, 0)) + 1
			vista.fase_sfondo("lupi" if "lupi" in e["squadre"] and not "villaggio" in e["squadre"] else "fine")
			narrazione = {"titolo": str(e["titolo"]), "testo": str(e["motivo"])}
			if classico():
				_parla(str(e["titolo"]) + ". " + str(e["motivo"]))
			else:
				var morti := []
				for p in motore.S["morti"]:
					morti.append("%s, che era %s" % [motore.nome(p), Dati.nome(motore.ruolo_finale(p))])
				var t := ("Muore " + " e ".join(morti) + ". ") if morti.size() > 0 else "Nessuno muore. "
				_parla(t + str(e["titolo"]) + ". " + str(e["motivo"]))
	sporco = true

func _parla(t: String) -> void:
	if opz["voce"]:
		rete.parla(t, true)

func _process(dt: float) -> void:
	if motore != null and schermo == "tavolo":
		# risposte dei giocatori finti, con un ritardo umano
		var resta := []
		for x in _bot_coda:
			x[0] -= dt
			if x[0] <= 0.0:
				var p: int = x[1]
				var d: Dictionary = x[2]
				if motore.domande.get(p, {}).get("id", -1) == d["id"]:
					motore.rispondi(p, int(d["id"]), IaClassico.rispondi(motore, p, d) if motore is Classico else Ia.rispondi(motore, p, d))
			else:
				resta.append(x)
		_bot_coda = resta
		# chi non risponde: dopo un po' il Narratore sceglie al suo posto (di notte nessuno deve aspettare troppo)
		for p in motore.domande.keys():
			var d: Dictionary = motore.domande[p]
			var id := int(d["id"])
			_attese[id] = float(_attese.get(id, 0.0)) + dt
			var limite := 40.0
			if str(d.get("titolo", "")) in ["Il voto", "I sospettati", "Il ballottaggio"]:
				limite = 60.0
			if motore.S["fase"] == "rivela":
				limite = 150.0
			if _attese[id] > limite and not motore.G(p)["bot"]:
				motore.forza(p)
		_giorno(dt)
	# le dichiarazioni compaiono in grande una alla volta
	if _annuncio_t > 0.0:
		var prima := _annuncio_t
		_annuncio_t -= dt
		if prima > 0.45 and _annuncio_t <= 0.45 and vista_3d():
			vista.chiudi_annuncio()
		if _annuncio_t <= 0.0:
			annuncio = {}
			vista.ridisegna()
	elif not _annunci.is_empty() and motore != null and not str(motore.S.get("fase", "")) in ["voto", "ballottaggio", "fine"]:
		annuncio = _annunci.pop_front()
		if vista_3d():
			piazza.parla(int(annuncio["p"]))
		_annuncio_t = 3.0 if veloce else 8.0
		var p: int = annuncio["p"]
		var frasi: Array = motore.frasi(p, annuncio["d"])
		_parla(motore.nome(p) + " dice: " + " ".join(frasi).replace("«", "").replace("»", ""))
		vista.ridisegna()
	if sporco:
		sporco = false
		_cambiato()

var _orologio := 0.0
var _orologio_tel := 0.0

func _giorno(dt: float) -> void:
	if motore.S["fase"] != "giorno":
		return
	_orologio += dt
	_orologio_tel += dt
	if _orologio >= 1.0:
		_orologio = 0.0
		vista.ridisegna()
	if _orologio_tel >= 5.0:
		_orologio_tel = 0.0
		sporco = true
	if not pausa:
		tempo -= dt
	if tempo <= 0.0:
		motore.comando({"k": "voto"})
		return
	_tick_bot += dt
	if _tick_bot >= (0.3 if veloce else 2.0):
		_tick_bot = 0.0
		var frazione := 1.0 - tempo / maxf(tempo_tot, 1.0)
		for i in motore.S["n"]:
			if motore.G(i)["bot"] and randf() < 0.5:
				if motore is Classico:
					if motore.vivo(i) and motore.S["fase"] == "giorno":
						for c in IaClassico.turno_giorno(motore, i, frazione):
							motore.comando(c)
				else:
					for c in Ia.turno_giorno(motore, i, frazione):
						motore.comando(c)

## comandi del tavolo (bottoni sulla TV o sul telefono del capotavola)
func comando_tavolo(k: String) -> void:
	if motore == null:
		return
	match k:
		"voto":
			motore.comando({"k": "voto"})
		"piu":
			tempo += 60.0
			tempo_tot += 60.0
		"pausa":
			pausa = not pausa
	sporco = true

func _cambiato() -> void:
	if motore == null or schermo != "tavolo":
		vista.ridisegna()
		return
	versione += 1
	var d: Dictionary = motore.pubblico()
	d["v"] = versione
	d["capo"] = capotavola()
	d["tempo"] = int(maxf(tempo, 0.0)) if motore.S["fase"] == "giorno" else -1
	d["pausa"] = pausa
	d["narra"] = narrazione
	d["punti"] = punti
	var seg := {}
	for i in motore.S["n"]:
		var g: Dictionary = motore.G(i)
		if not g["bot"]:
			seg[str(i)] = Dati.vela(JSON.stringify(motore.segreto(i)), str(g["uid"]) + ":" + rete.codice)
	rete.segreti(seg)
	rete.stato(d)
	if vista_3d():
		piazza.sincronizza(motore)
	vista.ridisegna()

## il selfie del giocatore i (null se non c'è: la TV mostra l'iniziale)
func foto_di(i: int) -> Texture2D:
	if motore == null or i < 0 or i >= motore.S["n"]:
		return null
	var g: Dictionary = motore.G(i)
	if g["bot"]:
		return null
	return posti.get(int(g["slot"]), {}).get("tex")

func foto_posto(slot: int) -> Texture2D:
	return posti.get(slot, {}).get("tex")

## il selfie arriva come data URL (JPEG quadrato): diventa una texture rotonda
func _foto(s: String) -> Texture2D:
	var k := s.find("base64,")
	if k < 0:
		return null
	var img := Image.new()
	if img.load_jpg_from_buffer(Marshalls.base64_to_raw(s.substr(k + 7))) != OK:
		return null
	var lato := mini(img.get_width(), img.get_height())
	if lato < 8:
		return null
	img = img.get_region(Rect2i((img.get_width() - lato) / 2, (img.get_height() - lato) / 2, lato, lato))
	img.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8)
	for y in 192:
		for x in 192:
			var dd := Vector2(x - 95.5, y - 95.5).length()
			if dd > 94.0:
				var c := img.get_pixel(x, y)
				c.a = clampf(96.0 - dd, 0.0, 1.0)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _posto_di(slot: int) -> int:
	if motore == null:
		return -1
	for i in motore.S["n"]:
		if int(motore.G(i)["slot"]) == slot and not motore.G(i)["bot"]:
			return i
	return -1

# ------------------------------------------------------------------ eventi dalla rete (telefoni)
func _evento_rete(e: Dictionary) -> void:
	match e.get("e", ""):
		"pronto":
			vista.ridisegna()
		"errore":
			errore = str(e.get("msg", ""))
			vista.ridisegna()
		"stanza":
			if schermo == "sala":
				_pubblica_sala()
			vista.ridisegna()
		"posto":
			var s := int(e.get("s", -1))
			if s < 0 or s >= 15 or str(e.get("uid", "")) == "":
				return
			var foto := str(e.get("foto", ""))
			var tex: Variant = posti.get(s, {}).get("tex")
			if foto != str(posti.get(s, {}).get("foto", "")):
				tex = _foto(foto)
			posti[s] = {"uid": str(e["uid"]), "nome": str(e.get("nome", "?")).substr(0, 14), "foto": foto, "tex": tex}
			vista.ridisegna()
			if schermo == "sala":
				opz["finti"] = mini(int(opz["finti"]), maxi(0, max_posti() - posti.size()))
				rete.suono("tocca")
				_pubblica_sala()
			elif motore != null:
				# un telefono che rientra: ritrova il suo posto per nome
				for i in motore.S["n"]:
					var g: Dictionary = motore.G(i)
					if not g["bot"] and (int(g["slot"]) == s or (str(g["n"]) == posti[s]["nome"] and str(g["uid"]) != posti[s]["uid"])):
						g["slot"] = s
						g["uid"] = posti[s]["uid"]
				sporco = true
		"via":
			var s := int(e.get("s", -1))
			posti.erase(s)
			if schermo == "sala":
				_pubblica_sala()
		"atto":
			_atto(int(e.get("s", -1)), str(e.get("k", "")), str(e.get("v", "")))

func _atto(slot: int, k: String, v: String) -> void:
	if not posti.has(slot):
		return
	if schermo == "tavolo" and motore != null and (k == "r" or k == "a"):
		var i := _posto_di(slot)
		if i < 0:
			return
		var d = JSON.parse_string(Dati.svela(v, str(posti[slot]["uid"]) + ":" + rete.codice))
		if not (d is Dictionary):
			return
		if k == "r":
			if d.has("q") and d.get("c") is Array:
				if motore.rispondi(i, int(d["q"]), d["c"]):
					rete.suono("carta")
		elif str(d.get("a", "")) == "dichiara" and d.get("v") is Dictionary:
			motore.comando({"k": "dichiara", "p": i, "d": d["v"]})
		elif str(d.get("a", "")) == "accusa":
			motore.comando({"k": "accusa", "a": i, "b": int(d.get("b", -1))})
		return
	if slot != capotavola():
		return
	match k:
		"modo":
			if schermo == "sala":
				cambia_modo(v)
		"mazzo":
			if schermo == "sala":
				cambia_mazzo(v)
		"finti":
			if schermo == "sala":
				cambia_finti(1 if v == "+" else -1)
		"durata":
			if schermo == "sala":
				cambia_durata(1 if v == "+" else -1)
		"voce":
			opz["voce"] = not opz["voce"]
			if not opz["voce"]:
				rete.parla("", false)
			if schermo == "sala":
				_pubblica_sala()
			else:
				_cambiato()
		"via":
			if schermo == "sala":
				inizia()
		"tavolo":
			comando_tavolo(v)
		"ancora":
			if motore != null and motore.S["fase"] == "fine":
				nuova_partita()

# ------------------------------------------------------------------ la piazza 3D
## la TV mostra la piazza 3D invece del tavolo di carte
func vista_3d() -> bool:
	return opz["tre_d"] and piazza != null and schermo == "tavolo" and motore != null

## la piazza: NO -> 3D -> 2D (figure dipinte) -> NO
func cicla_piazza() -> void:
	if not opz["tre_d"]:
		opz["piatto"] = false
		attiva_3d(true)
	elif not opz["piatto"]:
		opz["piatto"] = true
		attiva_3d(true)
	else:
		attiva_3d(false)

func attiva_3d(on: bool) -> void:
	opz["tre_d"] = on
	if piazza != null and on and piazza.piatto != bool(opz["piatto"]):
		piazza.queue_free()
		piazza = null
	if on and piazza == null:
		piazza = Piazza3D.new()
		piazza.piatto = bool(opz["piatto"])
		Piazza3D._piatto_globale = piazza.piatto
		piazza.etichetta_cb = vista.etichetta_3d
		piazza.morti_cambiati.connect(vista.ridisegna)
		get_tree().root.add_child.call_deferred(piazza)
		await piazza.ready
		piazza.mostra(false)
		piazza.prepara(Piazza3D.SUBITO)
	if piazza != null:
		if on and motore != null and schermo == "tavolo":
			await _avvia_piazza(motore.S["n"])
		else:
			piazza.mostra(on and schermo == "tavolo")
	vista.ridisegna()

func _avvia_piazza(n: int) -> void:
	if piazza == null:
		return
	piazza.mostra(true)
	await piazza.prepara(Piazza3D.SUBITO)
	if motore == null:
		return
	await piazza.carica_ruoli(motore.S["mazzo"])
	piazza.nuova(n)
	piazza.sincronizza(motore)
	vista.ridisegna()

## a fine partita: i personaggi veri rifanno tutta la storia
func rivedi() -> void:
	if vista_3d() and not piazza.pronta:
		await piazza.prepara(Piazza3D.SUBITO)
	if vista_3d():
		await piazza.carica_ruoli(motore.S["mazzo"])
	while vista_3d() and piazza.in_scena:
		await get_tree().create_timer(0.3).timeout
	if vista_3d() and not piazza.in_replay:
		piazza.replay(motore)
		vista.ridisegna()
		while piazza.in_replay:
			await get_tree().create_timer(0.5).timeout
		piazza.sincronizza(motore)
		vista.ridisegna()
