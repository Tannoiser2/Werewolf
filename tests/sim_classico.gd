extends SceneTree
## Partite automatiche della versione a più notti. Uso:
## PARTITE=200 REGOLE=ultimate|lupus GIOCATORI=10 godot --headless --path . --script tests/sim_classico.gd

func _init() -> void:
	var partite := int(OS.get_environment("PARTITE")) if OS.get_environment("PARTITE") != "" else 100
	var regole := OS.get_environment("REGOLE") if OS.get_environment("REGOLE") != "" else "ultimate"
	var ng := int(OS.get_environment("GIOCATORI")) if OS.get_environment("GIOCATORI") != "" else 0
	var vittorie := {}
	var errori := 0
	var giorni := 0
	var t0 := Time.get_ticks_msec()
	for k in partite:
		var n := ng if ng > 0 else (6 if regole == "lupus" else 5) + k % 10
		var m := Classico.new()
		m.attendi = func(_s): pass
		m.domanda.connect(func(p, d): m.rispondi(p, int(d["id"]), IaClassico.rispondi(m, p, d)))
		var gl := []
		for i in n:
			gl.append({"n": "G%d" % i, "bot": true})
		m.prepara(gl, Classico.mazzo(regole, n), regole)
		m.partita()
		var giri := 0
		while m.S["fase"] != "fine" and giri < 40:
			giri += 1
			if m.S["fase"] != "giorno":
				print("bloccata in ", m.S["fase"], " passo ", m.S["passo"], " domande ", m.domande.keys())
				errori += 1
				break
			for f in [0.1, 0.3, 0.5, 0.7, 0.9, 1.0]:
				for i in m.vivi():
					if m.S["fase"] != "giorno":
						break
					for c in IaClassico.turno_giorno(m, i, f):
						m.comando(c)
			if m.S["fase"] == "giorno":
				m.comando({"k": "voto"})
		giorni += int(m.S["giorno"])
		var sq: Array = m.S["esito"].get("squadre", ["?"])
		var ch := "+".join(sq)
		vittorie[ch] = int(vittorie.get(ch, 0)) + 1
		if k == 0 or OS.get_environment("STORIA") != "":
			for t in m.S["storia"]:
				print("  ", t)
			print("  -> ", m.S["esito"])
	print(vittorie, "  giorni medi: %.1f" % (giorni / float(partite)))
	print("tempo: %d ms, errori: %d" % [Time.get_ticks_msec() - t0, errori])
	quit()
