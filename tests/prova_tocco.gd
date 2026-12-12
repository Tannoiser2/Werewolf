extends SceneTree
## Prova dei gesti con le dita sulla vista 3D:
## la rotazione segue le dita, la piazza non salta quando si staccano le dita, un dito gira, il pizzico ingrandisce.
## godot --headless --path . -s tests/prova_tocco.gd

var errori := 0
var verifiche := 0
var n

func controlla(ok: bool, cosa: String) -> void:
	verifiche += 1
	print(("OK    " if ok else "ERRORE ") + cosa)
	if not ok:
		errori += 1

func invia(e: InputEvent) -> void:
	n._unhandled_input(e)

func tocca(i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = giu
	invia(e)

func trascina(i: int, da: Vector2, a: Vector2) -> void:
	# a piccoli passi, come le dita vere
	var passi := 10
	for k in passi:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p0 := da.lerp(a, float(k) / passi)
		var p1 := da.lerp(a, float(k + 1) / passi)
		e.position = p1
		e.relative = p1 - p0
		invia(e)

## due dita che girano insieme attorno al loro centro (il punto medio resta fermo: niente spostamento)
func gira_due(c: Vector2, a: Vector2, b: Vector2, gradi: float) -> void:
	var passi := 10
	for k in passi:
		for coppia in [[0, a], [1, b]]:
			var e := InputEventScreenDrag.new()
			e.index = coppia[0]
			var p0 := ruota_intorno(c, coppia[1], gradi * k / passi)
			var p1 := ruota_intorno(c, coppia[1], gradi * (k + 1) / passi)
			e.position = p1
			e.relative = p1 - p0
			invia(e)

func ruota_intorno(c: Vector2, p: Vector2, gradi: float) -> Vector2:
	return c + (p - c).rotated(deg_to_rad(gradi))

func cam() -> Camera3D:
	return n.cam

## posizione sullo schermo (coordinate degli eventi) di un punto del mondo
func schermo(w: Vector3) -> Vector2:
	n._aggiorna_camera()
	return n.cam.unproject_position(w)

func stato() -> Transform3D:
	n._aggiorna_camera()
	return cam().global_transform

func _initialize() -> void:
	n = Piazza3D.new()
	root.add_child(n)
	await process_frame
	n.yaw = 0.0
	n.zoom = 1.0
	n._aggiorna_camera()
	await process_frame
	await process_frame
	var c: Vector2 = schermo(Vector3(0, 0, n.guardo_z))
	# ---------------------------------------------------------------- rotazione
	var terra: Vector3 = Vector3(1.5, 0, n.guardo_z + 0.5)
	var s0 := schermo(terra)
	var a := c + Vector2(-150, 0)
	var b := c + Vector2(150, 0)
	tocca(0, a, true)
	tocca(1, b, true)
	gira_due(c, a, b, 20)
	var s1 := schermo(terra)
	var giro := (s0 - c).angle_to(s1 - c)
	# la rotazione è limitata a 0.3 rad e la camera è bassa: lo spostamento apparente è piccolo, conta il verso
	controlla(giro > 0.01, "3D: la piazza gira nello stesso verso delle dita (%.1f gradi, dita +20)" % rad_to_deg(giro))
	# ---------------------------------------------------------------- niente salto
	tocca(0, ruota_intorno(c, a, 20), false)
	var prima := stato()
	var b2 := ruota_intorno(c, b, 20)
	trascina(1, b2, b2 + Vector2(-90, 120))
	await process_frame
	controlla(stato().origin.distance_to(prima.origin) < 0.001 and stato().basis.is_equal_approx(prima.basis), "3D: staccando un dito la mappa non salta")
	tocca(1, b2 + Vector2(-90, 120), false)
	# ---------------------------------------------------------------- un dito
	# la piazza non si sposta: un dito che trascina in orizzontale la gira, come il mouse
	var y0: float = n.yaw
	var p0 := c + Vector2(30, 20)
	tocca(0, p0, true)
	trascina(0, p0, p0 + Vector2(60, 0))
	tocca(0, p0 + Vector2(60, 0), false)
	controlla(absf(n.yaw - y0) > 0.05, "3D: un dito gira la piazza (yaw %.2f -> %.2f)" % [y0, n.yaw])
	# ---------------------------------------------------------------- pizzico
	var d0 := stato().origin.distance_to(Vector3(0, 0, n.guardo_z))
	tocca(0, c + Vector2(-100, 0), true)
	tocca(1, c + Vector2(100, 0), true)
	trascina(0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(0, c + Vector2(-160, 0), false)
	tocca(1, c + Vector2(100, 0), false)
	await process_frame
	var d1 := stato().origin.distance_to(Vector3(0, 0, n.guardo_z))
	controlla(d1 < d0 * 0.9, "3D: il pizzico ingrandisce (distanza %.2f -> %.2f)" % [d0, d1])
	# la piazza non ha l'inclinazione (l'occhio resta all'altezza del quadro dipinto dietro)

	print("PROVA TOCCO: %d verifiche, " % verifiche, "tutto a posto" if errori == 0 else "%d errori" % errori)
	quit(1 if errori > 0 else 0)
