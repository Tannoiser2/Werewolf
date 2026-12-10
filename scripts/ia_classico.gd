class_name IaClassico
extends RefCounted
## I giocatori finti della versione a più notti. Ragionano su ciò che sanno davvero (i propri «fatti»),
## sulle carte svelate dei morti e su ciò che dicono gli altri; i Lupi mentono e si coprono a vicenda.

static func _fatti(m: Classico, p: int) -> Array:
	return m.G(p)["fatti"]

static func _lupi_noti(m: Classico, p: int) -> Array:
	if not m.e_lupo(p) and m.ruolo_di(p) != "minion":
		return []
	# il Maledetto trasformato e il Mitomane-Lupo non conoscono il branco: lo scoprono di notte con i Lupi
	var l := []
	for f in _fatti(m, p):
		if f["t"] == "lupi":
			l = f["l"]
	var out := l.duplicate()
	if m.e_lupo(p):
		for j in m.lupi_vivi():
			if not j in out:
				out.append(j)
	return out

## sospetto (0 = sicuramente innocente, 1 = sicuramente Lupo) per ogni altro vivo
static func stima(m: Classico, p: int) -> Dictionary:
	var S := m.S
	var s := {}
	var fid := {}
	for q in m.vivi():
		if q != p:
			s[q] = 0.25
	for q in S["n"]:
		fid[q] = 0.75
	# chi dice di essere la Veggente: se sono in due, uno mente
	var veggenti := []
	for k in S["dich"]:
		if str(S["dich"][k].get("r", "")) in ["seer", "lt_veggente"]:
			veggenti.append(int(k))
	if veggenti.size() > 1:
		for q in veggenti:
			fid[q] = 0.35
			if s.has(q):
				s[q] += 0.15
	# i miei fatti (certi)
	var certi := {}
	for f in _fatti(m, p):
		if f["t"] == "lupo":
			certi[int(f["p"])] = 1.0
		elif f["t"] == "umano":
			certi[int(f["p"])] = 0.0
		elif f["t"] == "amici":
			for q in f["l"]:
				certi[int(q)] = 0.0
	# carte svelate (Ultimate Werewolf): smentiscono o confermano chi aveva parlato
	for k in S["dich"]:
		var c := int(k)
		for x in S["dich"][k].get("info", []):
			var q := int(x.get("p", -1))
			if q < 0 or q >= S["n"]:
				continue
			if bool(m.G(q)["svelato"]):
				var lupo := m.e_lupo(q)
				if (x["t"] == "lupo" and not lupo) or (x["t"] == "umano" and lupo):
					fid[c] = 0.05
					if s.has(c):
						s[c] += 0.45
				elif x["t"] == "lupo" and lupo:
					fid[c] = 1.0
			if certi.has(q) and x["t"] in ["lupo", "umano"]:
				var giusto: bool = (x["t"] == "lupo") == (float(certi[q]) > 0.5)
				if not giusto:
					fid[c] = 0.0
					if s.has(c):
						s[c] += 0.6
	for k in S["dich"]:
		var c := int(k)
		if c == p:
			continue
		for x in S["dich"][k].get("info", []):
			var q := int(x.get("p", -1))
			if not s.has(q):
				continue
			match str(x.get("t", "")):
				"lupo":
					s[q] += 0.55 * fid[c]
				"umano":
					s[q] -= 0.25 * fid[c]
				"sospetto":
					s[q] += 0.18 * fid[c]
				"fidato":
					s[q] -= 0.05 * fid[c]
	# come hanno votato: chi ha salvato un Lupo smascherato (o ha mandato a morte un innocente) è sospetto
	var noto := {}
	for q in S["n"]:
		if bool(m.G(q)["svelato"]):
			noto[q] = m.e_lupo(q)
	for k in certi:
		noto[k] = certi[k] > 0.5
	for v in S.get("storico", []):
		if v.has("b") and noto.has(int(v["b"])):
			var era_lupo: bool = noto[int(v["b"])]
			for k in v["si"]:
				var q := int(k)
				if s.has(q):
					if era_lupo and not v["si"][k]:
						s[q] += 0.2
					elif not era_lupo and v["si"][k]:
						s[q] += 0.08
					elif era_lupo and v["si"][k]:
						s[q] -= 0.08
		elif v.has("sosp"):
			for k in v["voti"]:
				var q := int(k)
				var t := int(v["voti"][k])
				if s.has(q) and noto.has(t):
					s[q] += -0.08 if noto[t] else 0.08
				var altro: int = v["sosp"][0] if int(v["sosp"][1]) == t else v["sosp"][1]
				if s.has(q) and noto.has(altro) and noto[altro]:
					s[q] += 0.15
	for q in s:
		if not S["dich"].has(str(q)):
			s[q] += 0.02
		if certi.has(q):
			s[q] = certi[q]
		s[q] = clampf(s[q], 0.0, 1.0)
	return s

static func _migliore(s: Dictionary, escludi: Array) -> int:
	var best := -1
	var bv := -1.0
	for q in s:
		if q in escludi:
			continue
		var v := float(s[q]) + randf() * 0.06
		if v > bv:
			bv = v
			best = q
	return best

## il giocatore più «pericoloso» per i Lupi (chi si è detto Veggente o simili, chi li accusa)
static func _minaccia(m: Classico, p: int, scelte: Array) -> int:
	var amici := _lupi_noti(m, p)
	var best := -1
	var bv := -1.0
	for q in scelte:
		if q in amici:
			continue
		var v := randf() * 0.3
		var d: Dictionary = m.S["dich"].get(str(q), {})
		if str(d.get("r", "")) in ["seer", "lt_veggente", "bodyguard", "lt_guardia", "witch", "lt_medium"]:
			v += 1.0
		for x in d.get("info", []):
			if x["t"] in ["lupo", "sospetto"] and int(x.get("p", -1)) in amici:
				v += 0.6
		if v > bv:
			bv = v
			best = q
	return best

# ------------------------------------------------------------------ risposte alle domande
static func rispondi(m: Classico, p: int, d: Dictionary) -> Array:
	var tipo := str(d.get("tipo", ""))
	if tipo == "visto":
		return []
	var scelte := []
	for o in d.get("opz", []):
		scelte.append(str(o["k"]))
	var giocatori := []
	if tipo == "giocatori":
		for k in scelte:
			giocatori.append(int(k))
	var titolo := str(d.get("titolo", ""))
	var s := stima(m, p)
	var lupo := m.e_lupo(p) or m.squadra(p) == "lupi"
	var amici := _lupi_noti(m, p)
	match titolo:
		"Il voto":
			var b := int(m.S["voto"].get("b", -1))
			var si := false
			if lupo and b in amici:
				si = randf() < 0.2
			elif lupo:
				si = randf() < 0.75
			else:
				# il villaggio deve giustiziare qualcuno: SÌ se è fra i più sospetti
				var mx := 0.0
				for q in s:
					mx = maxf(mx, float(s[q]))
				var v := float(s.get(b, 0.3))
				si = v >= 0.45 or (v >= mx - 0.05 and int(m.S["giorno"]) >= 1)
			return ["si" if si else "no"]
		"Lupi Mannari":
			var t := _minaccia(m, p, giocatori)
			return [str(t if t >= 0 else giocatori[randi() % giocatori.size()])]
		"Strega":
			if tipo == "scelta":
				return ["si"] if randf() < 0.45 else ["no"]
			var t := _migliore(s, [p])
			if t >= 0 and float(s.get(t, 0)) > 0.8:
				return [str(t)]
			return []
		"Guardia del Corpo":
			for k in m.S["dich"]:
				var q := int(k)
				if q in giocatori and str(m.S["dich"][k].get("r", "")) in ["seer", "lt_veggente"] and float(s.get(q, 0.5)) < 0.5:
					return [str(q)]
		"Investigatore":
			if int(m.S["giorno"]) < 2:
				return []
	if tipo == "giocatori" and giocatori.size() > 0:
		var esclusi := []
		var preferisci_sospetti := titolo in ["Veggente", "Gufo", "Cacciatore", "I sospettati", "Il ballottaggio", "Investigatore", "Veggente dell'Aura"]
		if titolo == "Veggente":
			for f in _fatti(m, p):
				if f["t"] in ["lupo", "umano"]:
					esclusi.append(int(f["p"]))
		if lupo and titolo in ["Cacciatore", "I sospettati", "Il ballottaggio"]:
			esclusi += amici
		var cand := {}
		for q in giocatori:
			if not q in esclusi and q != p:
				cand[q] = float(s.get(q, 0.3)) if preferisci_sospetti else randf()
		if lupo and titolo in ["I sospettati", "Il ballottaggio"]:
			# i Lupi non votano tutti insieme (si farebbero notare): un po' seguono la folla, un po' a caso
			for q in cand:
				cand[q] = float(cand[q]) + randf() * 0.6
		if cand.is_empty():
			return [str(giocatori[randi() % giocatori.size()])] if int(d.get("min", 1)) > 0 else []
		return [str(_migliore(cand, []))]
	if tipo == "scelta":
		return [scelte[0]]
	return []

# ------------------------------------------------------------------ di giorno
static func turno_giorno(m: Classico, p: int, frazione: float) -> Array:
	var g := m.G(p)
	var chiave := "ia_%d" % int(m.S["giorno"])
	if not g.has(chiave):
		g[chiave] = {"detto": false, "accusato": false, "sospetto": false}
	var st: Dictionary = g[chiave]
	var fuori := []
	var s := stima(m, p)
	var lupo := m.e_lupo(p) or m.squadra(p) == "lupi"
	var amici := _lupi_noti(m, p)
	# 1. dichiarazione
	if not st["detto"] and frazione > randf_range(0.05, 0.5):
		st["detto"] = true
		var d := _dichiarazione(m, p, s, lupo, amici)
		if not d.is_empty():
			fuori.append({"k": "dichiara", "p": p, "d": d})
	# 2. un sospetto ad alta voce
	elif not st["sospetto"] and frazione > randf_range(0.35, 0.75):
		st["sospetto"] = true
		var t := _migliore(s, [p] + amici)
		if t >= 0 and (float(s[t]) > 0.3 or lupo or randf() < 0.7):
			fuori.append({"k": "dichiara", "p": p, "d": {"r": "", "info": [{"t": "sospetto", "p": t}]}})
	# 3. Ultimate Werewolf: un'accusa (si vota subito)
	elif not m.lupus() and not st["accusato"] and frazione > randf_range(0.4, 0.95):
		st["accusato"] = true
		var t := _migliore(s, [p] + amici + m.S["nominati"])
		if t >= 0 and (float(s[t]) > 0.5 or frazione > 0.85):
			fuori.append({"k": "accusa", "a": p, "b": t})
	return fuori

static func _dichiarazione(m: Classico, p: int, s: Dictionary, lupo: bool, amici: Array) -> Dictionary:
	var r := m.ruolo_di(p)
	var veggente := r in ["seer", "lt_veggente"]
	var info := []
	if veggente:
		var trovato := false
		for f in _fatti(m, p):
			if f["t"] in ["lupo", "umano"] and m.vivo(int(f["p"])):
				info.append({"t": f["t"], "p": int(f["p"])})
				if f["t"] == "lupo":
					trovato = true
		# la Veggente si rivela quando ha trovato un Lupo, o più tardi nella partita
		if trovato or int(m.S["giorno"]) >= 3:
			return {"r": r, "info": info.slice(-4)}
		return {"r": "villager" if not m.lupus() else "lt_villico", "info": []}
	if r in ["lt_medium"]:
		for f in _fatti(m, p):
			info.append({"t": f["t"], "p": int(f["p"])})
		if info.size() > 0 and randf() < 0.6:
			return {"r": r, "info": info.slice(-2)}
	if lupo:
		# a volte un Lupo si finge Veggente e accusa un innocente
		var gia := false
		for k in m.S["dich"]:
			if str(m.S["dich"][k].get("r", "")) in ["seer", "lt_veggente"]:
				gia = true
		if not gia and randf() < 0.18 and m.ruolo_di(p) != "minion":
			var t := _migliore(s, [p] + amici)
			if t >= 0:
				return {"r": "seer" if not m.lupus() else "lt_veggente", "info": [{"t": "lupo", "p": t}]}
		return {"r": "villager" if not m.lupus() else "lt_villico", "info": []}
	if r == "tanner":
		return {"r": "werewolf", "info": []} if randf() < 0.2 else {"r": "", "info": [{"t": "sospetto", "p": _migliore(s, [p])}]}
	if r in ["villager", "lt_villico", "mason", "lt_massone", "hunter", "prince"] or randf() < 0.3:
		return {"r": r if r in ["villager", "lt_villico", "mason", "lt_massone", "hunter", "prince"] else ("villager" if not m.lupus() else "lt_villico"), "info": []}
	return {"r": "", "info": [{"t": "sospetto", "p": _migliore(s, [p])}]}
