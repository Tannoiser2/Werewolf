class_name Ia
extends RefCounted
## I giocatori finti: scelgono di notte, dichiarano di giorno (i Lupi mentono, il Conciatore si fa notare),
## e votano dopo aver messo insieme quello che sanno con quello che hanno detto gli altri.
## Usano solo ciò che il giocatore saprebbe davvero: i propri «fatti» e lo stato pubblico.

const VILLAGGIO_BLUFF := ["villager", "insomniac", "troublemaker", "seer", "robber", "drunk", "hunter", "apprentice_seer",
	"sentinel", "bodyguard", "witch", "village_idiot", "revealer", "curator", "mason", "prince", "aura_seer", "cursed"]

# ------------------------------------------------------------------ di notte
static func rispondi(m: Motore, p: int, d: Dictionary) -> Array:
	var tipo := str(d.get("tipo", ""))
	if tipo == "visto":
		return []
	var opz: Array = d.get("opz", [])
	var chiavi := []
	for o in opz:
		chiavi.append(str(o["k"]))
	if str(d.get("titolo", "")) == "Il voto":
		return [str(vota(m, p))]
	var mn := int(d.get("min", 1))
	var mx := int(d.get("max", 1))
	if tipo == "scelta":
		match str(d.get("passo", "")):
			"seer":
				return ["g"] if randf() < 0.6 else ["c"]
			"village_idiot":
				return [["s", "d", "n", "n"][randi() % 4]]
		return [chiavi[0]] if randf() < 0.85 else [chiavi[chiavi.size() - 1]]
	var k := mn
	if mx > mn and randf() < 0.85:
		k = mx
	if str(d.get("passo", "")) == "paranormal_investigator" and str(d.get("testo", "")).begins_with("Vuoi"):
		k = 1 if randf() < 0.5 else 0
	chiavi.shuffle()
	var fuori := []
	# il Lupo Alfa e il Combinaguai non toccano i compagni che conoscono
	var amici := _lupi_noti(m, p) if _mi_credo_lupo(m, p) else []
	for c in chiavi:
		if fuori.size() >= k:
			break
		if tipo == "giocatori" and int(c) in amici and str(d.get("passo", "")) in ["troublemaker", "alpha_wolf"]:
			continue
		fuori.append(c)
	while fuori.size() < mn and fuori.size() < chiavi.size():
		for c in chiavi:
			if not c in fuori and fuori.size() < mn:
				fuori.append(c)
	return fuori

# ------------------------------------------------------------------ cosa so di me
static func _fatti(m: Motore, p: int) -> Array:
	return m.G(p)["fatti"]

static func _lupi_noti(m: Motore, p: int) -> Array:
	for f in _fatti(m, p):
		if f["t"] == "lupi":
			return f["l"]
	return []

static func _mia_carta(m: Motore, p: int) -> String:
	# l'ultima volta che ho visto la mia carta (all'inizio, da Ladro o da Insonne)
	var r := ""
	var spostata := false
	for f in _fatti(m, p):
		if f["t"] == "vista" and int(f["p"]) == p:
			r = str(f["r"])
			spostata = false
		elif f["t"] == "scambio" and (int(f["a"]) == p or int(f["b"]) == p):
			spostata = true
	if spostata:
		return "?"
	if m.G(p)["iniz"]["r"] == "doppelganger" and str(m.G(p)["copia"]) != "":
		return str(m.G(p)["copia"])
	return r

static func _mi_credo_lupo(m: Motore, p: int) -> bool:
	var r := _mia_carta(m, p)
	return Dati.lupo(r) or r == "minion"

static func _squadra_creduta(m: Motore, p: int) -> String:
	var r := _mia_carta(m, p)
	if r == "?":
		return "villaggio"
	if Dati.lupo(r) or r == "minion":
		return "lupi"
	if r == "tanner":
		return "conciatore"
	# l'Investigatore che ha visto un Lupo o il Conciatore
	if m.G(p)["iniz"]["r"] == "paranormal_investigator":
		for f in _fatti(m, p):
			if f["t"] == "vista" and int(f["p"]) != p:
				if Dati.lupo(str(f["r"])):
					return "lupi"
				if str(f["r"]) == "tanner":
					return "conciatore"
	return "villaggio"

# ------------------------------------------------------------------ di giorno: dichiarazioni
## restituisce i comandi da dare al motore (una dichiarazione alla volta)
static func turno_giorno(m: Motore, p: int, frazione: float) -> Array:
	var g := m.G(p)
	if not g.has("ia_dich"):
		g["ia_dich"] = 0
	if int(g["ia_dich"]) == 0 and frazione > randf_range(0.02, 0.45):
		g["ia_dich"] = 1
		return [{"k": "dichiara", "p": p, "d": _dichiarazione(m, p)}]
	if int(g["ia_dich"]) == 1 and frazione > randf_range(0.5, 0.9):
		g["ia_dich"] = 2
		var s := stima(m, p)
		var best := -1
		var bv := 0.0
		var amici := _lupi_noti(m, p) if _squadra_creduta(m, p) == "lupi" else []
		for q in s:
			if q != p and not q in amici and float(s[q]) > bv:
				bv = s[q]
				best = q
		if best >= 0 and (bv > 0.35 or _squadra_creduta(m, p) != "villaggio"):
			return [{"k": "dichiara", "p": p, "d": {"r": "", "info": [{"t": "sospetto", "p": best}]}}]
	return []

static func _dichiarazione(m: Motore, p: int) -> Dictionary:
	var sq := _squadra_creduta(m, p)
	var iniz := str(m.G(p)["iniz"]["r"])
	if sq == "villaggio" and not (Dati.lupo(iniz) or iniz == "minion" or iniz == "tanner"):
		return _verita(m, p)
	if sq == "conciatore" or iniz == "tanner":
		return _conciatore(m, p)
	return _bluff(m, p)

## il villaggio dice la verità: ruolo iniziale e ciò che ha visto o fatto
static func _verita(m: Motore, p: int) -> Dictionary:
	var g := m.G(p)
	var r := str(g["iniz"]["r"])
	var info := []
	var n: int = m.S["n"]
	for f in _fatti(m, p):
		match str(f["t"]):
			"vista":
				var q := int(f["p"])
				if q == p and f == _fatti(m, p)[0]:
					continue
				if q == p:
					info.append({"t": "mia", "r": f["r"]})
				elif q >= n:
					info.append({"t": "centro", "r": f["r"]})
				elif r != "robber":
					info.append({"t": "vista", "p": q, "r": f["r"]})
			"scambio":
				var a := int(f["a"])
				var b := int(f["b"])
				if r == "robber":
					var vista := ""
					for h in _fatti(m, p):
						if h["t"] == "vista" and int(h["p"]) == p and int(h["o"]) > int(f["o"]):
							vista = str(h["r"])
					info.append({"t": "preso", "p": b if a == p else a, "r": vista})
				elif r == "witch":
					var dato := ""
					for h in _fatti(m, p):
						if h["t"] == "vista" and int(h["p"]) >= n:
							dato = str(h["r"])
					info.append({"t": "dato", "p": b, "r": dato})
				elif a < n and b < n:
					info.append({"t": "scambio", "p": a, "q": b})
			"ruota":
				info.append({"t": "ruota", "v": f["v"]})
			"aura":
				for q in f["l"]:
					info.append({"t": "aura", "p": q})
	# niente doppioni
	var u := []
	for x in info:
		if not x in u and u.size() < 4:
			u.append(x)
	return {"r": r, "info": u}

## il Lupo (o il Servitore) finge un ruolo del villaggio
static func _bluff(m: Motore, p: int) -> Dictionary:
	var n: int = m.S["n"]
	var mazzo: Array = m.S["mazzo"]
	var dichiarati := []
	for k in m.S["dich"]:
		dichiarati.append(str(m.S["dich"][k].get("r", "")))
	# se ho visto una carta del centro del villaggio, la uso: nessuno potrà smentirmi
	for f in _fatti(m, p):
		if f["t"] == "vista" and int(f["p"]) >= n and not Dati.lupo(str(f["r"])) and str(f["r"]) != "minion" and not str(f["r"]) in dichiarati:
			return {"r": str(f["r"]), "info": []}
	var scelte := []
	for r in VILLAGGIO_BLUFF:
		if r in mazzo and not r in dichiarati:
			scelte.append(r)
	if scelte.is_empty():
		scelte = ["villager"]
	var r: String = scelte[randi() % scelte.size()]
	var info := []
	var amici := _lupi_noti(m, p)
	var altri := []
	for q in n:
		if q != p and not q in amici:
			altri.append(q)
	altri.shuffle()
	if r == "troublemaker" and altri.size() >= 2:
		info.append({"t": "scambio", "p": altri[0], "q": altri[1]})
	elif r == "seer" and altri.size() >= 1 and randf() < 0.5:
		info.append({"t": "vista", "p": altri[0], "r": "werewolf" if randf() < 0.5 else "villager"})
	elif r == "insomniac":
		info.append({"t": "mia", "r": "insomniac"})
	return {"r": r, "info": info}

## il Conciatore vuole farsi votare: si mette in conflitto con qualcuno o si dichiara Lupo
static func _conciatore(m: Motore, p: int) -> Dictionary:
	var dichiarati := []
	for k in m.S["dich"]:
		var r := str(m.S["dich"][k].get("r", ""))
		if r != "" and Dati.copie(r) == 1:
			dichiarati.append(r)
	if dichiarati.size() > 0 and randf() < 0.6:
		return {"r": dichiarati[randi() % dichiarati.size()], "info": []}
	if randf() < 0.3:
		return {"r": "werewolf", "info": []}
	return {"r": "villager", "info": []}

# ------------------------------------------------------------------ di giorno: chi è il Lupo?
## probabilità (circa) che ciascun altro giocatore sia un Lupo alla fine della notte
static func stima(m: Motore, p: int) -> Dictionary:
	var n: int = m.S["n"]
	var tot: int = n + (4 if m.S["alfa"] else 3)
	var mazzo: Array = m.S["mazzo"].duplicate()
	if m.S["alfa"]:
		mazzo.append("werewolf")
	# probabilità iniziale uguale per tutti: le frequenze del mazzo
	var prior := {}
	for r in mazzo:
		prior[r] = float(prior.get(r, 0.0)) + 1.0 / mazzo.size()
	var B := []
	for k in tot:
		B.append(prior.duplicate())
	var eventi := []    # [momento, tipo, dati, fiducia]
	var sosp := {}
	for q in n:
		sosp[q] = 0.0
	# i miei fatti (certi)
	for f in _fatti(m, p):
		eventi.append([int(f["o"]), f, 0.97, p])
	# le dichiarazioni degli altri, con una fiducia
	var chi_dice := {}
	for k in m.S["dich"]:
		var r := str(m.S["dich"][k].get("r", ""))
		if r != "":
			if not chi_dice.has(r):
				chi_dice[r] = []
			chi_dice[r].append(int(k))
	var miei := _fatti(m, p)
	var amici := _lupi_noti(m, p)
	for k in m.S["dich"]:
		var q := int(k)
		if q == p:
			continue
		var d: Dictionary = m.S["dich"][k]
		var r := str(d.get("r", ""))
		var fid := 0.6
		if r != "" and chi_dice[r].size() > Dati.copie(r):
			fid = 0.3
			sosp[q] += 0.15
		if r != "" and r == str(m.G(p)["iniz"]["r"]) and Dati.copie(r) == 1 and r != "doppelganger":
			fid = 0.02
			sosp[q] += 0.6
		for f in miei:
			if f["t"] == "vista" and int(f["p"]) >= n and str(f["r"]) == r and Dati.copie(r) == 1:
				fid = 0.02
				sosp[q] += 0.6
			if f["t"] == "lupi" and q in f["l"]:
				fid = 0.0
		if q in amici:
			fid = 0.0
		var t0 := Dati.notte().find(r) * 1000 + 500 if r != "" else 0
		if r != "":
			eventi.append([-999, {"t": "vista", "p": q, "r": r}, fid, q])
		for x in d.get("info", []):
			match str(x.get("t", "")):
				"vista":
					eventi.append([t0, {"t": "vista", "p": int(x["p"]), "r": str(x["r"])}, fid, q])
				"scambio":
					eventi.append([t0 + 1, {"t": "scambio", "a": int(x["p"]), "b": int(x["q"])}, fid, q])
				"preso":
					eventi.append([t0, {"t": "vista", "p": int(x["p"]), "r": str(x["r"])}, fid, q])
					eventi.append([t0 + 1, {"t": "scambio", "a": q, "b": int(x["p"])}, fid, q])
				"mia":
					eventi.append([20000, {"t": "vista", "p": q, "r": str(x["r"])}, fid, q])
				"sospetto":
					var s := int(x["p"])
					if s != p:
						sosp[s] = float(sosp.get(s, 0.0)) + 0.12 * fid
				"aura":
					pass
	for q in n:
		if q != p and not m.S["dich"].has(str(q)):
			sosp[q] += 0.08
	eventi.sort_custom(func(a, b): return a[0] < b[0])
	for e in eventi:
		var f: Dictionary = e[1]
		var fid: float = e[2]
		if fid <= 0.0:
			continue
		match str(f["t"]):
			"vista":
				var k := int(f["p"])
				if k >= 0 and k < tot:
					B[k] = _mescola(B[k], str(f["r"]), fid)
			"scambio":
				var a := int(f["a"])
				var b := int(f["b"])
				if a >= 0 and b >= 0 and a < tot and b < tot:
					var x: Dictionary = B[a]
					var y: Dictionary = B[b]
					B[a] = _media(y, x, fid)
					B[b] = _media(x, y, fid)
			"ruota":
				var l: Array = f["l"]
				var vecchi := []
				for k in l:
					vecchi.append(B[k])
				for k in l.size():
					B[l[k]] = vecchi[(k + 1) % l.size()] if str(f["v"]) == "s" else vecchi[(k - 1 + l.size()) % l.size()]
	# carte scoperte dal Rivelatore: certezze per tutti
	for k in m.S["scoperte"]:
		B[k] = _mescola(B[k], m.ruolo_carta(m.carta(k)), 1.0)
	var out := {}
	for q in n:
		if q == p:
			continue
		var w := 0.0
		for r in B[q]:
			if Dati.lupo(r):
				w += float(B[q][r])
		out[q] = w + float(sosp[q])
	return out

static func _mescola(d: Dictionary, r: String, t: float) -> Dictionary:
	var o := {}
	for k in d:
		o[k] = float(d[k]) * (1.0 - t)
	o[r] = float(o.get(r, 0.0)) + t
	return o

static func _media(nuovo: Dictionary, vecchio: Dictionary, t: float) -> Dictionary:
	var o := {}
	for k in nuovo:
		o[k] = float(nuovo[k]) * t
	for k in vecchio:
		o[k] = float(o.get(k, 0.0)) + float(vecchio[k]) * (1.0 - t)
	return o

static func vota(m: Motore, p: int) -> int:
	var sq := _squadra_creduta(m, p)
	var s := stima(m, p)
	var amici := _lupi_noti(m, p) if sq == "lupi" else []
	var cand := []
	for q in s:
		if not q in amici:
			cand.append(q)
	if cand.is_empty():
		cand = s.keys()
	if sq == "conciatore":
		return cand[randi() % cand.size()]
	var best: int = cand[0]
	var bv := -1.0
	for q in cand:
		var v := float(s[q]) + randf() * 0.08
		if v > bv:
			bv = v
			best = q
	return best
