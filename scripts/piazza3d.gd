class_name Piazza3D
extends Node3D
## La piazza del villaggio in 3D: fondale dipinto dietro, personaggi Meshy animati davanti.
## Durante la partita ognuno è un Villico finché non dichiara un ruolo; alla fine si può rivedere
## l'intera partita con i personaggi veri (replay continuo). Con ?piazza3d si vede la prova a ciclo.

const FONDALI := ["alba", "aurora", "autunno", "festa", "giorno", "incendio", "luna_rossa", "magia", "notte", "pioggia", "rivelazione", "tramonto"]
## luce e ambiente per ogni fondale: [colore luce, energia, colore ambiente, energia ambiente]
const LUCI := {
	"giorno": [Color(1.0, 0.95, 0.85), 1.0, Color(0.75, 0.8, 0.9), 0.55],
	"festa": [Color(1.0, 0.93, 0.8), 1.0, Color(0.8, 0.78, 0.85), 0.55],
	"autunno": [Color(1.0, 0.9, 0.75), 0.9, Color(0.75, 0.72, 0.7), 0.5],
	"alba": [Color(1.0, 0.8, 0.8), 0.75, Color(0.8, 0.7, 0.8), 0.5],
	"tramonto": [Color(1.0, 0.65, 0.4), 0.85, Color(0.6, 0.45, 0.5), 0.45],
	"notte": [Color(0.55, 0.65, 1.0), 0.55, Color(0.3, 0.35, 0.55), 0.45],
	"pioggia": [Color(1.0, 0.75, 0.5), 0.6, Color(0.4, 0.4, 0.55), 0.45],
	"incendio": [Color(1.0, 0.5, 0.25), 0.8, Color(0.5, 0.25, 0.2), 0.45],
	"luna_rossa": [Color(1.0, 0.55, 0.5), 0.95, Color(0.6, 0.3, 0.3), 0.6],
	"aurora": [Color(0.5, 1.0, 0.75), 0.6, Color(0.25, 0.45, 0.4), 0.45],
	"magia": [Color(0.8, 0.55, 1.0), 0.65, Color(0.4, 0.25, 0.55), 0.45],
	"rivelazione": [Color(1.0, 0.85, 0.55), 0.85, Color(0.35, 0.3, 0.3), 0.4],
	"nebbia": [Color(1.0, 0.85, 0.9), 0.7, Color(0.75, 0.7, 0.75), 0.55],
}
## animazioni che si ripetono; le altre si fermano sull'ultimo fotogramma
const CICLICHE := ["sonnecchia", "fermo", "parla", "litiga", "dorme", "furtivo", "paura", "no_dito"]
## animazioni che camminano: si toglie lo spostamento del bacino e si muove il personaggio
const CAMMINANO := ["furtivo", "balzo"]

var cam: Camera3D
var luce: DirectionalLight3D
var env: Environment
var fondo_a: TextureRect
var fondo_b: TextureRect
var fondale := ""
var libreria: AnimationLibrary
var modelli := {}  # nome -> scena modello già pronta, da duplicare
var pronta := false
var caricando := false
signal caricata
var fondali := {}  # nome -> Texture2D
var attori := {}  # id -> {"nodo": Node3D, "ap": AnimationPlayer}
# camera: rotazione e zoom limitati, perché dietro c'è un quadro
var yaw := 0.0
var zoom := 1.0
var tocchi := {}
var dist0 := 0.0
var ang0 := 0.0

func _ready() -> void:
	var cl := CanvasLayer.new()
	cl.layer = -1
	add_child(cl)
	for k in 2:
		var t := TextureRect.new()
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(t)
		if k == 0:
			fondo_a = t
		else:
			fondo_b = t
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	we.environment = env
	add_child(we)
	luce = DirectionalLight3D.new()
	luce.rotation_degrees = Vector3(-50, 35, 0)
	add_child(luce)
	cam = Camera3D.new()
	cam.fov = 42
	add_child(cam)
	_aggiorna_camera()
	get_viewport().size_changed.connect(_aggiorna_camera)

## scarica (sul web) o legge (in Godot) un file degli asset 3D: non stanno nel pacchetto del gioco
func _scarica(rel: String) -> PackedByteArray:
	if not OS.has_feature("web"):
		return FileAccess.get_file_as_bytes("res://assets/" + rel)
	var url := str(JavaScriptBridge.eval("new URL('%s', location.href).href" % rel))
	var h := HTTPRequest.new()
	# sul web il browser decomprime già da sé (GitHub Pages manda i .glb compressi): Godot non deve rifarlo
	h.accept_gzip = false
	add_child(h)
	h.request(url)
	var r: Array = await h.request_completed
	h.queue_free()
	return r[3] if int(r[1]) == 200 else PackedByteArray()

func _gltf(rel: String) -> Node:
	var b := await _scarica(rel)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if b.is_empty() or doc.append_from_buffer(b, "", st) != OK:
		push_error("piazza3d: non riesco a caricare " + rel)
		return Node3D.new()
	return doc.generate_scene(st)

## carica animazioni, fondali e i modelli richiesti; va atteso prima di aggiungere personaggi
func prepara(nomi: Array) -> void:
	if pronta:
		return
	if caricando:
		await caricata
		return
	caricando = true
	var cl := CanvasLayer.new()
	cl.layer = 2
	add_child(cl)
	var l := Label.new()
	l.add_theme_font_override("font", load("res://assets/font/LilitaOne.ttf"))
	l.add_theme_font_size_override("font_size", 30 if not visible else 54)
	l.add_theme_color_override("font_color", Color("f4c542"))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.08))
	l.add_theme_constant_override("outline_size", 14)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if visible else VERTICAL_ALIGNMENT_BOTTOM
	if not visible:
		l.offset_bottom = -40
	cl.add_child(l)
	var tot := FONDALI.size() + nomi.size() + 1
	var fatti := 0
	l.text = "Il villaggio si prepara..."
	var anims: Node = await _gltf("3d/animazioni.glb")
	var ap: AnimationPlayer = anims.find_children("*", "AnimationPlayer", true, false)[0]
	libreria = AnimationLibrary.new()
	for n in ap.get_animation_list():
		if "|" in n:
			continue
		var a: Animation = ap.get_animation(n).duplicate(true)
		a.loop_mode = Animation.LOOP_LINEAR if n in CICLICHE else Animation.LOOP_NONE
		if n in CAMMINANO:
			_togli_avanzamento(a)
		libreria.add_animation(n, a)
	anims.free()
	for f in ["notte"] + FONDALI:
		if fondali.has(f):
			continue
		var b := await _scarica("fondali/%s.webp" % f)
		var im := Image.new()
		if im.load_webp_from_buffer(b) == OK:
			fondali[f] = ImageTexture.create_from_image(im)
			if f == "notte":
				imposta_fondale("notte", 0.0)
		fatti += 1
		l.text = "Il villaggio si prepara... %d%%" % (100 * fatti / tot)
	for n in nomi:
		if not modelli.has(n):
			modelli[n] = await _gltf("3d/%s.glb" % n)
		fatti += 1
		l.text = "Arrivano gli abitanti... %d%%" % (100 * fatti / tot)
	cl.queue_free()
	pronta = true
	caricando = false
	caricata.emit()

## il bacino resta sul posto in orizzontale: lo spostamento lo fa il nodo del personaggio
func _togli_avanzamento(a: Animation) -> void:
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with("Hips"):
			var p0: Vector3 = a.track_get_key_value(t, 0)
			for k in a.track_get_key_count(t):
				var p: Vector3 = a.track_get_key_value(t, k)
				a.track_set_key_value(t, k, Vector3(p0.x, p.y, p0.z))

func imposta_fondale(nome: String, durata := 1.5) -> void:
	if nome == fondale:
		return
	fondale = nome
	var tex: Texture2D = fondali.get(nome)
	if tex == null:
		fondale = ""
		return
	fondo_b.texture = fondo_a.texture
	fondo_b.modulate.a = 1.0
	fondo_a.texture = tex
	var l: Array = LUCI.get(nome, LUCI["giorno"])
	if durata <= 0.0:
		fondo_b.modulate.a = 0.0
		luce.light_color = l[0]
		luce.light_energy = l[1]
		env.ambient_light_color = l[2]
		env.ambient_light_energy = l[3]
		return
	# il nuovo fondale sta sotto, quello vecchio sopra sfuma via
	fondo_a.get_parent().move_child(fondo_b, 1)
	var tw := create_tween().set_parallel()
	tw.tween_property(fondo_b, "modulate:a", 0.0, durata)
	tw.tween_property(luce, "light_color", l[0], durata)
	tw.tween_property(luce, "light_energy", l[1], durata)
	tw.tween_property(env, "ambient_light_color", l[2], durata)
	tw.tween_property(env, "ambient_light_energy", l[3], durata)

## un personaggio in piazza: modello = id del ruolo (villager, werewolf, seer, ...), già caricato con prepara()
func aggiungi(id: String, modello: String, pos: Vector3, guarda := Vector3(0, 0, 4)) -> void:
	var n: Node3D = modelli[modello].duplicate()
	add_child(n)
	n.position = pos
	_guarda(n, guarda)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat.duplicate()
				sm.metallic = 0.0
				sm.roughness = 0.85
				sm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				mi.set_surface_override_material(s, sm)
	# ombra morbida sotto i piedi
	var om := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	q.orientation = PlaneMesh.FACE_Y
	om.mesh = q
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.55))
	gr.set_color(1, Color(0, 0, 0, 0))
	g.gradient = gr
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = g
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.material_override = sm
	om.position.y = 0.01
	n.add_child(om)
	var ap := AnimationPlayer.new()
	n.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", libreria)
	attori[id] = {"nodo": n, "ap": ap}
	fai(id, "fermo")

func _guarda(n: Node3D, verso: Vector3) -> void:
	var d := verso - n.position
	d.y = 0
	if d.length() > 0.01:
		n.rotation.y = atan2(d.x, d.z)

func fai(id: String, anim: String, fusione := 0.35) -> void:
	var ap: AnimationPlayer = attori[id]["ap"]
	ap.play(anim, fusione)

## aspetta la fine di un'animazione non ciclica
func fai_e_aspetta(id: String, anim: String) -> void:
	fai(id, anim)
	var ap: AnimationPlayer = attori[id]["ap"]
	await get_tree().create_timer(ap.get_animation(anim).length - 0.05).timeout

## cammina (con l'animazione data) fino a una posizione, girandosi verso di essa
func cammina(id: String, verso: Vector3, anim := "furtivo", velocita := 0.9) -> void:
	var n: Node3D = attori[id]["nodo"]
	_guarda(n, verso)
	fai(id, anim)
	var t := n.position.distance_to(verso) / velocita
	var tw := create_tween()
	tw.tween_property(n, "position", verso, t)
	await tw.finished

func guarda(id: String, verso: Vector3) -> void:
	var n: Node3D = attori[id]["nodo"]
	var d := verso - n.position
	var r := atan2(d.x, d.z)
	var tw := create_tween()
	tw.tween_property(n, "rotation:y", lerp_angle(n.rotation.y, r, 1.0), 0.4)
	await tw.finished

func pos(id: String) -> Vector3:
	return attori[id]["nodo"].position

# ------------------------------------------------------------------ camera: trascina per girare, pizzica o rotella per lo zoom
func _aggiorna_camera() -> void:
	var r := 5.4 / zoom
	# su schermi più stretti del 16:9 (iPad, telefono in verticale) ci si allontana per tenere tutti dentro
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var aspetto := vs.x / maxf(vs.y, 1.0)
	if aspetto < 16.0 / 9.0:
		r *= (16.0 / 9.0) / maxf(aspetto, 0.5)
	var c := Vector3(0, 0.95, 0)
	cam.position = c + Vector3(sin(yaw) * r, 0.75, cos(yaw) * r)
	cam.look_at(c + Vector3(0, 0.15, 0))
	# il quadro dietro si sposta appena, come se fosse lontano
	if fondo_a:
		for f in [fondo_a, fondo_b]:
			f.pivot_offset = f.size * 0.5
			f.scale = Vector2.ONE * (1.08 + (zoom - 1.0) * 0.12)
			f.position = Vector2(-yaw * 260.0, 0)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom * 1.08, 0.8, 2.2)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom / 1.08, 0.8, 2.2)
		_aggiorna_camera()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and tocchi.size() < 2:
		yaw = clampf(yaw - e.relative.x * 0.004, -0.3, 0.3)
		_aggiorna_camera()
	elif e is InputEventMagnifyGesture:
		zoom = clampf(zoom * e.factor, 0.8, 2.2)
		_aggiorna_camera()
	elif e is InputEventScreenTouch:
		if e.pressed:
			tocchi[e.index] = e.position
		else:
			tocchi.erase(e.index)
		if tocchi.size() == 2:
			var p: Array = tocchi.values()
			dist0 = p[0].distance_to(p[1])
			ang0 = (p[1] - p[0]).angle()
	elif e is InputEventScreenDrag:
		tocchi[e.index] = e.position
		if tocchi.size() == 2:
			var p: Array = tocchi.values()
			var d: float = p[0].distance_to(p[1])
			var a: float = (p[1] - p[0]).angle()
			if dist0 > 0:
				zoom = clampf(zoom * d / dist0, 0.8, 2.2)
			yaw = clampf(yaw + angle_difference(ang0, a), -0.3, 0.3)
			dist0 = d
			ang0 = a
			_aggiorna_camera()

# ------------------------------------------------------------------ la partita in piazza
## i modelli fatti con Meshy (i ruoli del gioco base); gli altri ruoli usano il più simile o il Villico
const BASE := ["villager", "werewolf", "seer", "robber", "troublemaker", "tanner", "drunk", "hunter", "mason", "insomniac", "minion", "doppelganger"]
const SIMILI := {"alpha_wolf": "werewolf", "mystic_wolf": "werewolf", "dream_wolf": "werewolf", "werewolf_2": "werewolf",
	"apprentice_seer": "seer", "aura_seer": "seer", "paranormal_investigator": "robber", "village_idiot": "drunk",
	"lt_lupo": "werewolf", "lt_villico": "villager", "lt_veggente": "seer", "lt_massone": "mason", "lt_indemoniato": "minion",
	"lt_mitomane": "doppelganger"}

var n_gioc := 0
var etichetta_cb: Callable  # func(i: int) -> Control: nome e selfie sopra la testa
var strato_nomi: CanvasLayer
var didascalia: Label
var stato := {}   # id -> ultima animazione chiesta dalla partita (per non ripeterla a ogni aggiornamento)
var modello_att := {}  # id -> modello in uso
var in_replay := false
var _parla_fino := {}

static func modello_di(r: String) -> String:
	if r in BASE:
		return r
	return str(SIMILI.get(r, "villager"))

func _dentro() -> void:
	if strato_nomi != null:
		return
	strato_nomi = CanvasLayer.new()
	strato_nomi.layer = 1
	add_child(strato_nomi)
	didascalia = Label.new()
	didascalia.add_theme_font_override("font", load("res://assets/font/LilitaOne.ttf"))
	didascalia.add_theme_font_size_override("font_size", 34)
	didascalia.add_theme_color_override("font_color", Color("fff3d6"))
	didascalia.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.06))
	didascalia.add_theme_constant_override("outline_size", 12)
	didascalia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	didascalia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	didascalia.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	didascalia.offset_top = -120
	didascalia.offset_bottom = -30
	didascalia.offset_left = 120
	didascalia.offset_right = -120
	strato_nomi.add_child(didascalia)

## posti in semicerchio aperto verso la camera; con tanti giocatori su due file sfalsate
func posto(i: int, n: int) -> Vector3:
	var larg := clampf(0.4 * n, 1.6, 2.9)
	var a := lerpf(-PI * 0.46, PI * 0.46, i / float(maxi(n - 1, 1))) if n > 1 else 0.0
	var p := Vector3(sin(a) * larg, 0, 0.9 - cos(a) * 2.1)
	if n > 10 and i % 2 == 1:
		p.z -= 0.7
	return p

func centro() -> Vector3:
	return Vector3(0, 0, 0.2)

## mostra o nasconde la piazza (fondale, personaggi e nomi)
func mostra(on: bool) -> void:
	visible = on
	for c in get_children():
		if c is CanvasLayer:
			c.visible = on
	if cam:
		cam.current = on

## una partita nuova: tutti in piazza come Villici
func nuova(n: int) -> void:
	_dentro()
	for id in attori.keys():
		attori[id]["nodo"].queue_free()
	attori.clear()
	stato.clear()
	modello_att.clear()
	n_gioc = n
	in_replay = false
	didascalia.text = ""
	zoom = 1.0 if n <= 5 else (0.9 if n <= 9 else 0.84)
	yaw = 0.0
	_aggiorna_camera()
	for i in n:
		_metti(i, "villager")
		fai(str(i), "fermo", 0.0)
	_etichette()

func _metti(i: int, modello: String) -> void:
	var id := str(i)
	var anim := ""
	var pos_v := posto(i, n_gioc)
	var rot := 0.0
	if attori.has(id):
		if modello_att.get(id, "") == modello:
			return
		if attori[id].has("tag"):
			attori[id]["tag"].queue_free()
		var vecchio: Node3D = attori[id]["nodo"]
		pos_v = vecchio.position
		rot = vecchio.rotation.y
		var ap: AnimationPlayer = attori[id]["ap"]
		anim = ap.current_animation
		vecchio.queue_free()
		attori.erase(id)
	aggiungi(id, modello, pos_v, centro())
	if attori[id].has("nodo") and rot != 0.0:
		attori[id]["nodo"].rotation.y = rot
	modello_att[id] = modello
	var sk: Skeleton3D = attori[id]["nodo"].find_children("*", "Skeleton3D", true, false)[0]
	attori[id]["sk"] = sk
	attori[id]["testa"] = sk.find_bone("mixamorig_HeadTop_End")
	if anim != "":
		fai(id, anim, 0.0)

func _etichette() -> void:
	if strato_nomi == null:
		return
	for id in attori:
		if attori[id].has("tag"):
			attori[id]["tag"].queue_free()
			attori[id].erase("tag")
		if etichetta_cb.is_valid():
			var c: Control = etichetta_cb.call(int(id))
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			strato_nomi.add_child(c)
			attori[id]["tag"] = c

func _process(_d: float) -> void:
	if strato_nomi == null or not visible:
		return
	for id in attori:
		var a: Dictionary = attori[id]
		if not a.has("tag"):
			continue
		var c: Control = a["tag"]
		var sk: Skeleton3D = a["sk"]
		var p: Vector3 = a["nodo"].global_position + Vector3(0, 1.95, 0)
		if int(a["testa"]) >= 0:
			p = sk.global_transform * sk.get_bone_global_pose(int(a["testa"])).origin + Vector3(0, 0.12, 0)
		if cam.is_position_behind(p):
			c.visible = false
			continue
		c.visible = true
		var sp := cam.unproject_position(p)
		c.position = sp - Vector2(c.size.x * 0.5, c.size.y)
	for id in _parla_fino.keys():
		if Time.get_ticks_msec() > int(_parla_fino[id]):
			_parla_fino.erase(id)
			if attori.has(id) and stato.get(id, "") == "fermo":
				fai(id, "fermo", 0.5)

func _stato(id: String, anim: String, fusione := 0.4) -> void:
	if stato.get(id, "") == anim:
		return
	stato[id] = anim
	fai(id, anim, fusione)

## qualcuno ha appena dichiarato: gesticola per qualche secondo
func parla(i: int) -> void:
	var id := str(i)
	if in_replay or not attori.has(id) or stato.get(id, "") != "fermo":
		return
	fai(id, "parla" if randf() < 0.6 else "litiga", 0.3)
	_parla_fino[id] = Time.get_ticks_msec() + 4500

const FONDO_FASE := {"sala": "festa", "rivela": "rivelazione", "notte": "notte", "alba": "alba", "giorno": "giorno",
	"voto": "tramonto", "ballottaggio": "tramonto"}

## allinea la piazza a quello che è pubblico nella partita: chi ha dichiarato cosa, chi è morto, i voti
func sincronizza(m) -> void:
	if in_replay:
		return
	var S: Dictionary = m.S
	var f: String = S["fase"]
	var classico: bool = m is Classico
	if f == "fine":
		var lupi_vincono: bool = "lupi" in S["esito"].get("squadre", []) and not "villaggio" in S["esito"].get("squadre", [])
		imposta_fondale("luna_rossa" if lupi_vincono else "festa", 2.0)
	else:
		imposta_fondale(FONDO_FASE.get(f, "giorno"), 2.0)
	if not pronta or attori.is_empty():
		return
	var cambiati := false
	for i in S["n"]:
		var id := str(i)
		var g: Dictionary = S["g"][i]
		# il personaggio: quello vero se la carta è scoperta (o a fine partita), altrimenti quello dichiarato
		var r := "villager"
		if f == "fine":
			r = m.ruolo_finale(i) if not classico else m.ruolo_di(i)
		elif classico and bool(g.get("svelato", false)):
			r = m.ruolo_di(i)
		elif S["dich"].has(id) and str(S["dich"][id].get("r", "")) != "":
			r = str(S["dich"][id]["r"])
		var mod := modello_di(r)
		if modello_att.get(id, "") != mod:
			_metti(i, mod)
			stato.erase(id)
			cambiati = true
		var vivo: bool = bool(g.get("vivo", true)) if classico else not (f == "fine" and i in S.get("morti", []))
		var anim := "fermo"
		if not vivo:
			anim = "muore"
		elif f == "notte" or f == "rivela":
			anim = "sonnecchia" if f == "notte" else "fermo"
		elif classico:
			var v: Dictionary = S["voto"]
			if f in ["voto", "giorno"] and int(v.get("b", -1)) == i and v.get("aperto", false):
				anim = "paura"
			elif f == "ballottaggio" and i in S["sospetti"]:
				anim = "paura"
			elif v.has("voti") and not v.get("aperto", false) and v["voti"].has(id) and f == "voto":
				var x = v["voti"][id]
				anim = ("mano_su" if x else "no_dito") if typeof(x) == TYPE_BOOL else "mano_su"
		elif f == "fine" and S["voti"].has(id):
			anim = "mano_su"
		if f == "fine" and vivo:
			guarda(id, pos(str(S["voti"][id])) if (not classico and S["voti"].has(id) and int(S["voti"][id]) >= 0 and int(S["voti"][id]) < S["n"]) else centro())
		_stato(id, anim)
	if cambiati:
		_etichette()

func aggiorna_etichette() -> void:
	_etichette()

# ------------------------------------------------------------------ il replay: la partita rifatta dai personaggi veri
func _visita(id: String, verso_id: String, anim_la := "fermo", sosta := 0.8) -> void:
	var casa_p: Vector3 = posto(int(id), n_gioc)
	fai(id, "fermo", 0.4)
	await get_tree().create_timer(0.4).timeout
	var meta: Vector3 = centro() if verso_id == "-1" else pos(verso_id)
	var dir := (casa_p - meta)
	dir.y = 0
	var dove := meta + dir.normalized() * 0.75 if verso_id != "-1" else meta
	await cammina(id, dove, "furtivo", 1.1)
	if verso_id != "-1":
		await guarda(id, meta)
	fai(id, anim_la, 0.3)
	await get_tree().create_timer(sosta).timeout

func _a_casa(id: String) -> void:
	await cammina(id, posto(int(id), n_gioc), "furtivo", 1.2)
	await guarda(id, centro())
	fai(id, "sonnecchia", 0.6)

func replay(m) -> void:
	if not pronta:
		return
	in_replay = true
	var S: Dictionary = m.S
	var classico: bool = m is Classico
	var n: int = S["n"]
	n_gioc = n
	# all'inizio ognuno ha il suo personaggio vero (quello della carta ricevuta)
	for i in n:
		var r: String = str(S["g"][i]["iniz"]["r"]) if not classico else str(S["g"][i]["iniz"])
		_metti(i, modello_di(r))
		var nodo: Node3D = attori[str(i)]["nodo"]
		nodo.position = posto(i, n)
		_guarda(nodo, centro())
		fai(str(i), "sonnecchia", 0.0)
	_etichette()
	var morti := {}
	didascalia.text = "La partita, com'è andata davvero"
	imposta_fondale("rivelazione", 1.0)
	await get_tree().create_timer(2.0).timeout
	imposta_fondale("notte", 1.5)
	await get_tree().create_timer(1.5).timeout
	for e in S.get("film", []):
		if not in_replay:
			return
		var t: String = e["t"]
		var testo := str(e.get("testo", ""))
		if testo != "":
			didascalia.text = testo
		match t:
			"notte":
				imposta_fondale("notte", 1.5)
				for i in n:
					if not morti.has(i):
						fai(str(i), "sonnecchia", 0.8)
				await get_tree().create_timer(1.8).timeout
			"giorno":
				imposta_fondale("alba", 1.2)
				await get_tree().create_timer(1.2).timeout
				imposta_fondale("giorno", 1.2)
				for i in n:
					if not morti.has(i):
						fai(str(i), "fermo", 0.8)
				await get_tree().create_timer(1.6).timeout
			"lupi":
				imposta_fondale("luna_rossa", 1.0)
				for p in e["l"]:
					fai(str(p), "fermo", 0.5)
				await get_tree().create_timer(0.8).timeout
				for p in e["l"]:
					var altri: Array = e["l"].filter(func(x): return x != p)
					if altri.size() > 0:
						guarda(str(p), pos(str(altri[0])))
				for p in e["l"]:
					fai(str(p), "ululato", 0.3)
				await get_tree().create_timer(2.2).timeout
				for p in e["l"]:
					await guarda(str(p), centro())
					fai(str(p), "sonnecchia", 0.6)
				imposta_fondale("notte", 1.0)
			"guarda", "visita", "sveglia", "protegge":
				var a := str(e["a"])
				imposta_fondale("magia", 1.0)
				if t == "sveglia":
					fai(a, "fermo", 0.5)
					await get_tree().create_timer(2.0).timeout
					fai(a, "sonnecchia", 0.6)
				else:
					await _visita(a, str(e["b"]), "mano_su" if t == "protegge" else "fermo", 1.2)
					await _a_casa(a)
				imposta_fondale("notte", 1.0)
			"ruba":
				var a := str(e["a"])
				imposta_fondale("magia", 1.0)
				await _visita(a, str(e["b"]), "fermo", 1.0)
				await _a_casa(a)
				imposta_fondale("notte", 1.0)
			"scambia":
				var a := str(e["a"])
				imposta_fondale("magia", 1.0)
				await _visita(a, str(e["b"]), "fermo", 0.7)
				await _visita(a, str(e["c"]), "fermo", 0.7)
				await _a_casa(a)
				imposta_fondale("notte", 1.0)
			"attacco":
				var b := str(e["b"])
				var l: Array = e.get("l", [])
				imposta_fondale("luna_rossa", 1.0)
				var capo := str(l[0]) if l.size() > 0 else ""
				if capo != "":
					await _visita(capo, b, "ululato", 1.8)
					fai(capo, "balzo", 0.2)
					await get_tree().create_timer(0.4).timeout
				if str(e.get("esito", "")) == "morto":
					pass  # muore subito dopo, con l'evento "muore"
				else:
					fai(b, "paura", 0.3)
					await get_tree().create_timer(2.0).timeout
					fai(b, "sonnecchia", 0.6)
				if capo != "":
					await _a_casa(capo)
				if str(e.get("esito", "")) == "maledetto":
					_metti(int(b), "werewolf")
					_etichette()
				imposta_fondale("notte", 1.0)
			"muore":
				var b := int(e["b"])
				if not morti.has(b):
					morti[b] = true
					await fai_e_aspetta(str(b), "muore")
			"spara":
				var a := str(e["a"])
				var b := str(e["b"])
				fai(a, "fermo", 0.2)
				await guarda(a, pos(b))
				fai(a, "no_dito", 0.3)
				await get_tree().create_timer(1.2).timeout
			"voti":
				imposta_fondale("tramonto", 1.2)
				var v: Dictionary = e["v"]
				var b := int(e.get("b", -1))
				if b >= 0:
					fai(str(b), "paura", 0.3)
				for k in v:
					var x = v[k]
					var chi := str(k)
					if morti.has(int(k)):
						continue
					if typeof(x) == TYPE_BOOL:
						if b >= 0:
							guarda(chi, pos(str(b)))
						fai(chi, "mano_su" if x else "no_dito", 0.3)
					else:
						guarda(chi, pos(str(int(x))))
						fai(chi, "mano_su", 0.3)
					await get_tree().create_timer(0.12).timeout
				await get_tree().create_timer(2.5).timeout
				for i in n:
					if not morti.has(i):
						fai(str(i), "fermo", 0.6)
	# One Night: il giorno, il voto e chi muore vengono dal risultato finale
	if not classico:
		imposta_fondale("alba", 1.2)
		didascalia.text = "Al mattino si discute"
		await get_tree().create_timer(1.2).timeout
		imposta_fondale("giorno", 1.2)
		for i in n:
			fai(str(i), "fermo", 0.8)
		await get_tree().create_timer(2.0).timeout
		imposta_fondale("tramonto", 1.2)
		didascalia.text = "Il voto"
		for k in S["voti"]:
			var t := int(S["voti"][k])
			if t >= 0 and t < n:
				guarda(str(k), pos(str(t)))
			fai(str(k), "mano_su", 0.3)
			await get_tree().create_timer(0.15).timeout
		await get_tree().create_timer(2.5).timeout
		for p in S.get("morti", []):
			didascalia.text = "%s viene ucciso" % m.nome(int(p))
			await fai_e_aspetta(str(p), "muore")
			morti[int(p)] = true
		# le carte finali: chi è stato scambiato cambia personaggio
		for i in n:
			var rf := modello_di(m.ruolo_finale(i))
			if rf != modello_att.get(str(i), ""):
				_metti(i, rf)
		_etichette()
	didascalia.text = "Vince il Villaggio!" if "villaggio" in S["esito"].get("squadre", []) else ("Vincono i Lupi Mannari!" if "lupi" in S["esito"].get("squadre", []) else "Fine della partita")
	var lupi_vincono: bool = "lupi" in S["esito"].get("squadre", []) and not "villaggio" in S["esito"].get("squadre", [])
	imposta_fondale("luna_rossa" if lupi_vincono else "festa", 2.0)
	for p in S["esito"].get("vincitori", []):
		if not morti.has(int(p)):
			fai(str(p), "mano_su", 0.3)
	await get_tree().create_timer(4.0).timeout
	didascalia.text = ""
	in_replay = false
	stato.clear()

# ------------------------------------------------------------------ prova (?piazza3d): i ruoli base raccontano una notte e un giorno
var casa := {}

func prova() -> void:
	await prepara(BASE)
	zoom = 0.9
	_aggiorna_camera()
	n_gioc = BASE.size()
	for k in BASE.size():
		var p := posto(k, BASE.size())
		aggiungi(BASE[k], BASE[k], p, centro())
		casa[BASE[k]] = p
	var c := centro()
	while true:
		imposta_fondale("notte", 1.5)
		await get_tree().create_timer(1.5).timeout
		for id in attori:
			fai(id, "sonnecchia", 0.8)
		await get_tree().create_timer(2.0).timeout
		imposta_fondale("luna_rossa", 1.2)
		fai("werewolf", "fermo", 0.6)
		await get_tree().create_timer(0.8).timeout
		await cammina("werewolf", casa["villager"] + Vector3(0.8, 0, 0.5), "furtivo", 0.8)
		await guarda("werewolf", pos("villager"))
		await fai_e_aspetta("werewolf", "ululato")
		fai("werewolf", "balzo")
		await get_tree().create_timer(0.35).timeout
		await fai_e_aspetta("villager", "muore")
		await cammina("werewolf", casa["werewolf"], "furtivo", 1.0)
		await guarda("werewolf", c)
		fai("werewolf", "sonnecchia", 0.8)
		imposta_fondale("alba", 2.0)
		await get_tree().create_timer(2.0).timeout
		imposta_fondale("giorno", 1.5)
		for id in attori:
			if id != "villager":
				fai(id, "fermo", 0.8)
		await get_tree().create_timer(1.0).timeout
		await guarda("seer", pos("werewolf"))
		fai("seer", "litiga")
		await guarda("werewolf", pos("seer"))
		fai("werewolf", "no_dito")
		await get_tree().create_timer(4.0).timeout
		imposta_fondale("tramonto", 1.5)
		for id in attori:
			if id in ["villager", "werewolf"]:
				continue
			fai(id, "mano_su")
		await get_tree().create_timer(1.5).timeout
		await fai_e_aspetta("werewolf", "muore")
		await get_tree().create_timer(2.0).timeout
		for id in attori:
			fai(id, "fermo", 0.0)
			attori[id]["nodo"].position = casa[id]
			_guarda(attori[id]["nodo"], c)
