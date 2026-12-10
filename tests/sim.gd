extends SceneTree
## Partite automatiche con soli giocatori finti: controlla che il Narratore arrivi sempre in fondo
## e conta chi vince. Uso: PARTITE=200 GIOCATORI=6 MAZZO=classico godot --headless --path . --script tests/sim.gd

var vittorie := {}
var errori := 0

func _init() -> void:
	var partite := int(OS.get_environment("PARTITE")) if OS.get_environment("PARTITE") != "" else 100
	var mz := OS.get_environment("MAZZO") if OS.get_environment("MAZZO") != "" else "classico"
	var ng := int(OS.get_environment("GIOCATORI")) if OS.get_environment("GIOCATORI") != "" else 0
	var t0 := Time.get_ticks_msec()
	for k in partite:
		var n := ng if ng > 0 else 3 + k % 8
		var m := Motore.new()
		m.attendi = func(_s): pass
		m.domanda.connect(func(p, d): m.rispondi(p, int(d["id"]), Ia.rispondi(m, p, d)))
		var gl := []
		for i in n:
			gl.append({"n": "G%d" % i, "bot": true})
		var tipo: String = mz if mz != "tutti" else ["classico", "daybreak", "misto"][k % 3]
		m.prepara(gl, Dati.mazzo(tipo, n))
		m.partita()
		if m.S["fase"] != "giorno":
			errori += 1
			print("bloccata in ", m.S["fase"], " passo ", m.S["passo"])
			continue
		for f in [0.1, 0.3, 0.5, 0.7, 0.95, 1.0]:
			for i in n:
				for c in Ia.turno_giorno(m, i, f):
					m.comando(c)
		m.comando({"k": "voto"})
		if m.S["fase"] != "fine":
			errori += 1
			print("voto non concluso")
			continue
		var sq: Array = m.S["esito"]["squadre"]
		var chiave := "+".join(sq) if sq.size() > 0 else "nessuno"
		vittorie[chiave] = int(vittorie.get(chiave, 0)) + 1
		if k == 0 or OS.get_environment("STORIA") != "":
			for t in m.S["storia"]:
				print("  ", t)
			for t in m.S["log"]:
				print("  ", t)
			print("  -> ", m.S["esito"])
	print(vittorie)
	print("tempo: %d ms, errori: %d" % [Time.get_ticks_msec() - t0, errori])
	quit()
