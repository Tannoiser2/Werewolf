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
const CICLICHE := ["attesa", "sonnecchia", "fermo", "parla", "litiga", "dorme", "furtivo", "paura", "no_dito", "idle1", "idle2", "idle3", "idle4",
	"seduto", "sonnecchia_seduto", "abbattuto", "cammina", "corre"]
## posture da seduto: il bacino va sopra la panca, 22 cm dietro i piedi
const SEDUTE := ["seduto", "sonnecchia_seduto"]
## in piedi tutti con la stessa attesa tranquilla (ognuno col suo ritmo e da un punto diverso):
## le altre animazioni da fermo allargano le braccia e piegano le ginocchia in modo strano
const IDLE := ["attesa"]
const DIETRO := 0.22
## velocità a cui l'animazione fa avanzare i piedi (m/s): il personaggio si sposta a quella velocità, così non scivola
var PASSO := {"cammina": 1.15, "corre": 3.3, "abbattuto": 0.55, "furtivo": 0.9}
## animazioni che camminano: si toglie lo spostamento del bacino e si muove il personaggio
const CAMMINANO := ["furtivo", "balzo", "assalto", "paura", "trionfo", "no_dito", "litiga", "muore", "atterrato"]

var cam: Camera3D
var luce: DirectionalLight3D
var env: Environment
var fondo_a: TextureRect
var fondo_b: TextureRect
var fondale := ""
var libreria: AnimationLibrary
var _src_rest := {}     # osso -> [riposo locale, riposo globale del padre] dello scheletro su cui sono fatte le animazioni
var _librerie := {}     # modello -> AnimationLibrary adattata al suo scheletro
var modelli := {}  # nome -> scena modello già pronta, da duplicare
var pronta := false
var caricando := false
signal caricata
var fondali := {}  # nome -> Texture2D
var attori := {}  # id -> {"nodo": Node3D, "ap": AnimationPlayer}
# camera: rotazione e zoom limitati, perché dietro c'è un quadro
var yaw := 0.0
var zoom := 1.0
const ALZO_GRADI := 3.5
## tutta la scena (fondale e personaggi insieme) scende di questa frazione dello schermo:
## in alto resta spazio per la narrazione e le dichiarazioni
const ABBASSA := 0.08
var lontano := 1.0   # quanto allontanare la camera per far stare tutti (dipende dal numero di giocatori)
var guardo_z := 0.0
## Gesti con le dita (iPad): un dito gira la piazza, due dita pizzicano e girano nello stesso verso delle dita.
var tocco := ToccoMappa.new()
## true: le figure sono le illustrazioni 2D intere (teatrino di carta), non i modelli 3D
var piatto := false
var figure := {}   # id ruolo -> Texture2D (versione 2D)
const RUOLI_2D := ["alpha_wolf", "apprentice_seer", "aura_seer", "bodyguard", "curator", "cursed", "doppelganger", "dream_wolf",
	"drunk", "hunter", "insomniac", "mason", "minion", "mystic_wolf", "paranormal_investigator", "prince", "revealer", "robber",
	"seer", "sentinel", "tanner", "troublemaker", "village_idiot", "villager", "werewolf", "witch"]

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
	if piatto:
		nomi = ["panca"]
		tot = FONDALI.size() + RUOLI_2D.size() + 1
	var anims: Node = Node.new() if piatto else await _gltf("3d/animazioni.glb")
	libreria = AnimationLibrary.new()
	var sks := anims.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		_src_rest = _riposi(sks[0])
	var aps := anims.find_children("*", "AnimationPlayer", true, false)
	for n in (aps[0].get_animation_list() if aps.size() > 0 else []):
		var ap: AnimationPlayer = aps[0]
		if "|" in n:
			continue
		var a: Animation = ap.get_animation(n).duplicate(true)
		a.loop_mode = Animation.LOOP_LINEAR if n in CICLICHE else Animation.LOOP_NONE
		if n in CAMMINANO:
			_togli_avanzamento(a, n)
		if n in SEDUTE:
			_allinea_bacino(a, 0)
		elif n == "siede":
			_allinea_bacino(a, -1)
		elif n == "alza":
			_allinea_bacino(a, 0)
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
	if piatto:
		for r in RUOLI_2D:
			if figure.has(r):
				continue
			var b := await _scarica("2d/%s.webp" % r)
			var im := Image.new()
			if im.load_webp_from_buffer(b) == OK:
				im.generate_mipmaps()
				figure[r] = ImageTexture.create_from_image(im)
			fatti += 1
			l.text = "Arrivano gli abitanti... %d%%" % (100 * fatti / tot)
	cl.queue_free()
	pronta = true
	caricando = false
	caricata.emit()

## sposta in orizzontale il bacino di tutta l'animazione così che al fotogramma k (0 il primo, -1 l'ultimo)
## stia seduto sulla panca: al centro, DIETRO metri dietro i piedi
func _allinea_bacino(a: Animation, k: int) -> void:
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with("Hips"):
			var nk := a.track_get_key_count(t)
			var rif: Vector3 = a.track_get_key_value(t, 0 if k == 0 else nk - 1)
			var d := Vector3(-rif.x, 0, -DIETRO - rif.z)
			for j in nk:
				a.track_set_key_value(t, j, a.track_get_key_value(t, j) + d)

## il bacino resta sul posto in orizzontale: lo spostamento lo fa il nodo del personaggio
func _togli_avanzamento(a: Animation, nome := "") -> void:
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with("Hips"):
			var p0: Vector3 = a.track_get_key_value(t, 0)
			var p1: Vector3 = a.track_get_key_value(t, a.track_get_key_count(t) - 1)
			var d := Vector2(p1.x - p0.x, p1.z - p0.z).length()
			if nome != "" and a.length > 0.1 and d > 0.05:
				PASSO[nome] = d / a.length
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
	if piatto:
		_aggiungi_figura(id, modello, pos)
		return
	var n: Node3D = modelli[modello].duplicate()
	add_child(n)
	n.position = pos
	_guarda(n, guarda)
	var mats := []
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
				var gm := ShaderMaterial.new()
				gm.shader = _shader_grigio()
				gm.set_shader_parameter("tex", sm.albedo_texture)
				mats.append([mi, s, sm, gm])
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
	# le animazioni sono state fatte sul Villico: il bacino si sposta in proporzione alle gambe di ciascuno
	# (così i piedi poggiano a terra, non scivolano e da seduti toccano il suolo)
	for x in n.find_children("*", "Skeleton3D", true, false):
		var skl: Skeleton3D = x
		var hb := skl.find_bone("mixamorig_Hips")
		if hb >= 0:
			skl.motion_scale = skl.get_bone_global_rest(hb).origin.y / 0.8394
	var ap := AnimationPlayer.new()
	n.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", _libreria_per(modello, n))
	attori[id] = {"nodo": n, "ap": ap, "idle": IDLE[randi() % IDLE.size()], "vel": randf_range(0.85, 1.15), "mats": mats, "ombra": sm}
	var sks := n.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		var tm := Testa.new()
		sks[0].add_child(tm)
		attori[id]["capo"] = tm
	fai(id, "fermo")

var _sh_grigio: Shader = null
func _shader_grigio() -> Shader:
	if _sh_grigio == null:
		_sh_grigio = Shader.new()
		_sh_grigio.code = """shader_type spatial;
render_mode specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = vec3(g) * 0.95;
	ROUGHNESS = 0.9;
}"""
	return _sh_grigio

## in bianco e nero chi non ha ancora detto chi è
func grigio(id: String, on: bool) -> void:
	if not attori.has(id) or bool(attori[id].get("grigio", false)) == on:
		return
	attori[id]["grigio"] = on
	if piatto:
		attori[id]["mat"].set_shader_parameter("grigio", 1.0 if on else 0.0)
		return
	for x in attori[id]["mats"]:
		x[0].set_surface_override_material(x[1], x[3] if on else x[2])

func _guarda(n: Node3D, verso: Vector3) -> void:
	if piatto:
		_specchia(n, verso)
		return
	var d := verso - n.position
	d.y = 0
	if d.length() > 0.01:
		n.rotation.y = atan2(d.x, d.z)

func fai(id: String, anim: String, fusione := 0.35, velocita := 1.0) -> void:
	if not attori.has(id):
		return
	var a: Dictionary = attori[id]
	if piatto:
		if anim == "fermo":
			anim = a.get("idle", "fermo")
		a["seduto"] = anim in SEDUTE or anim == "siede"
		a["a_terra"] = anim in ["muore", "atterrato"]
		a["anim"] = anim
		a["t0"] = Time.get_ticks_msec() / 1000.0
		a["vel_a"] = velocita
		return
	var ap: AnimationPlayer = a["ap"]
	if anim == "fermo":
		anim = a.get("idle", "fermo")
	a["seduto"] = anim in SEDUTE or anim == "siede"
	a["a_terra"] = anim in ["muore", "atterrato"]
	if anim in CICLICHE and velocita == 1.0:
		# ognuno con il suo ritmo e da un punto diverso: niente movimenti all'unisono
		ap.play(anim, fusione, float(a.get("vel", 1.0)))
		if ap.current_animation == anim and fusione > 0.0 and anim in SEDUTE + IDLE:
			ap.seek(randf() * ap.get_animation(anim).length, false)
	else:
		ap.play(anim, fusione, velocita)

## aspetta la fine di un'animazione non ciclica
func fai_e_aspetta(id: String, anim: String, velocita := 1.0) -> void:
	fai(id, anim, 0.3, velocita)
	if piatto:
		await get_tree().create_timer(float(DURATE_2D.get(anim, 1.0)) / velocita).timeout
		return
	var ap: AnimationPlayer = attori[id]["ap"]
	await get_tree().create_timer(maxf(0.1, ap.get_animation(anim).length / velocita - 0.05)).timeout

## cammina (con l'animazione data) fino a una posizione, girandosi verso di essa
func cammina(id: String, verso: Vector3, anim := "furtivo", _velocita := 0.9, lento := 1.0) -> void:
	var n: Node3D = attori[id]["nodo"]
	var dist := n.position.distance_to(verso)
	if dist < 0.02:
		return
	# prima si gira sul posto, poi cammina alla velocità dei suoi passi (niente scivolate)
	await guarda(id, verso)
	if lento != 1.0:
		fai(id, anim, 0.25, lento * float(attori[id].get("vel", 1.0)))
	else:
		fai(id, anim, 0.25)
	var v: float = float(PASSO.get(anim, 1.0)) * float(attori[id].get("vel", 1.0)) * lento
	var t := dist / maxf(v, 0.2)
	var tw := _sposta(id)
	tw.tween_property(n, "position", verso, t)
	await tw.finished

## un solo spostamento alla volta per personaggio: quello nuovo ferma il vecchio
func _sposta(id: String) -> Tween:
	var a: Dictionary = attori[id]
	if a.has("tw_pos") and a["tw_pos"] is Tween and a["tw_pos"].is_valid():
		a["tw_pos"].kill()
		a["tw_pos"].finished.emit()
	var tw := create_tween()
	a["tw_pos"] = tw
	return tw

## un passo avanti o indietro senza girarsi (indietro: la camminata al contrario)
func passo(id: String, d: Vector3, indietro := false) -> void:
	if not attori.has(id):
		return
	var n: Node3D = attori[id]["nodo"]
	var lento := 0.7
	var v: float = float(PASSO.get("cammina", 1.15)) * lento
	if piatto:
		fai(id, "cammina", 0.2, lento)
	else:
		var a: Dictionary = attori[id]
		a["seduto"] = false
		a["a_terra"] = false
		a["ap"].play("cammina", 0.2, -lento if indietro else lento, indietro)
	var tw := _sposta(id)
	tw.tween_property(n, "position", n.position + d, d.length() / v)
	await tw.finished
	fai(id, "fermo", 0.25)

## testa china (0..1) e, con scuoti, che fa «no»
func china(id: String, quanto: float, scuoti := 0.0) -> void:
	if not attori.has(id):
		return
	var a: Dictionary = attori[id]
	if piatto:
		a["chino"] = quanto
		a["scuoti"] = scuoti
		return
	if a.has("capo"):
		var tw := create_tween().set_parallel()
		tw.tween_property(a["capo"], "chino", quanto * 0.55, 0.5)
		tw.tween_property(a["capo"], "scuoti", scuoti * 0.4, 0.4)

## cammina piano, a testa bassa, scuotendo la testa
func cammina_mesto(id: String, verso: Vector3) -> void:
	china(id, 1.0, 1.0)
	await cammina(id, verso, "cammina", 0.9, 0.6)
	china(id, 1.0, 0.0)

func guarda(id: String, verso: Vector3) -> void:
	var n: Node3D = attori[id]["nodo"]
	if piatto:
		_specchia(n, verso)
		await get_tree().create_timer(0.15).timeout
		return
	var d := verso - n.position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	var diff := angle_difference(n.rotation.y, atan2(d.x, d.z))
	if absf(diff) < 0.05:
		return
	var tw := create_tween()
	tw.tween_property(n, "rotation:y", n.rotation.y + diff, 0.15 + absf(diff) * 0.22)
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
	# con tanti giocatori il cerchio è più grande: la camera si allontana e sale un poco
	r *= lontano
	# l'occhio è basso come quello del pittore: la camera guarda appena in su, così l'orizzonte della piazza 3D
	# cade dove cade quello dipinto (poco sotto la metà dello schermo) e panche e persone poggiano sul selciato
	var h := 1.15 + (lontano - 1.0) * 0.2
	var su := tan(deg_to_rad(ALZO_GRADI)) + 2.0 * ABBASSA * tan(deg_to_rad(cam.fov * 0.5))
	var c := Vector3(0, 0, guardo_z)
	cam.position = c + Vector3(sin(yaw) * r, h, cos(yaw) * r)
	cam.look_at(Vector3(c.x, h + r * su, c.z))
	# il quadro dietro si sposta appena, come se fosse lontano
	if fondo_a:
		for f in [fondo_a, fondo_b]:
			f.pivot_offset = f.size * 0.5
			f.scale = Vector2.ONE * (1.08 + 2.0 * ABBASSA + (zoom - 1.0) * 0.12)
			f.position = Vector2(-yaw * 260.0, f.size.y * ABBASSA)

func _unhandled_input(e: InputEvent) -> void:
	var g := tocco.evento(e)
	if not g.is_empty():
		# la piazza non si sposta e non si inclina (dietro c'è il quadro): un dito gira come il mouse,
		# due dita pizzicano e girano; dopo un gesto a due dita il dito rimasto non muove nulla
		zoom = clampf(zoom * g["zoom"], 0.8, 2.2)
		if g["dita"] >= 2:
			yaw = clampf(yaw + g["ruota"], -0.3, 0.3)
		else:
			yaw = clampf(yaw - g["sposta"].x * 0.004, -0.3, 0.3)
		_aggiorna_camera()
		return
	# gli eventi del mouse simulati dal tocco sono già gestiti sopra
	if ToccoMappa.mouse_finto(e):
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom * 1.08, 0.8, 2.2)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom / 1.08, 0.8, 2.2)
		_aggiorna_camera()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw = clampf(yaw - e.relative.x * 0.004, -0.3, 0.3)
		_aggiorna_camera()
	elif e is InputEventMagnifyGesture:
		zoom = clampf(zoom * e.factor, 0.8, 2.2)
		_aggiorna_camera()

# ------------------------------------------------------------------ la partita in piazza
## i modelli fatti con Meshy (i ruoli del gioco base, i villici in cinque varianti e la panca)
const VILLICI := ["villager", "villager_contadina", "villager_anziano", "villager_fornaia", "villager_ragazzo"]
const BASE := ["villager", "werewolf", "seer", "robber", "troublemaker", "tanner", "drunk", "hunter", "mason", "insomniac", "minion", "doppelganger", "dream_wolf", "curator", "revealer",
	"sentinel", "paranormal_investigator", "mystic_wolf", "alpha_wolf", "prince", "apprentice_seer", "village_idiot", "witch", "cursed", "aura_seer", "bodyguard"]
const MODELLI := BASE + ["villager_contadina", "villager_anziano", "villager_fornaia", "villager_ragazzo", "panca"]
## caricati subito quando si accende la piazza; gli altri solo se il mazzo della partita li usa
const SUBITO := ["villager", "villager_contadina", "villager_anziano", "villager_fornaia", "villager_ragazzo", "panca", "werewolf"]
## gli altri ruoli usano il modello più simile o un Villico
const SIMILI := {"werewolf_2": "werewolf",
	"lt_lupo": "werewolf", "lt_villico": "villager", "lt_veggente": "seer", "lt_massone": "mason", "lt_indemoniato": "minion",
	"lt_mitomane": "doppelganger", "lt_guardia": "bodyguard"}

var n_gioc := 0
static var _piatto_globale := false
var etichetta_cb: Callable  # func(i: int) -> Control: nome e selfie sopra la testa
var strato_nomi: CanvasLayer
var didascalia: Label
var lampo: ColorRect
var stato := {}   # id -> ultima animazione chiesta dalla partita (per non ripeterla a ogni aggiornamento)
var modello_att := {}  # id -> modello in uso
var in_replay := false
var in_scena := false
var _parla_fino := {}
var panche: Array = []
var centro_c := Vector3.ZERO   # centro del semicerchio: dove va chi è accusato
var raggio := 2.0
var larghezza := 2.0
var _film_visti := 0
var _coda: Array = []
var _ultimo_m = null

## il modello di un ruolo; i Villici hanno cinque facce diverse, una per giocatore
static func modello_di(r: String, i := 0) -> String:
	if r in RUOLI_2D and not r in BASE and _piatto_globale:
		return r
	var m := r if r in BASE else str(SIMILI.get(r, "villager"))
	if m == "villager":
		return VILLICI[(i * 3 + 1) % VILLICI.size()]
	return m

## mostra o nasconde la piazza (camera, nomi, fondale)
func mostra(on: bool) -> void:
	visible = on
	for c in get_children():
		if c is CanvasLayer:
			c.visible = on
	if cam:
		cam.current = on

func _dentro() -> void:
	if strato_nomi != null:
		return
	strato_nomi = CanvasLayer.new()
	strato_nomi.layer = 1
	add_child(strato_nomi)
	lampo = ColorRect.new()
	lampo.color = Color(0.7, 0.0, 0.0, 0.0)
	lampo.set_anchors_preset(Control.PRESET_FULL_RECT)
	lampo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strato_nomi.add_child(lampo)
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

# ------------------------------------------------------------------ semicerchio e panche
## il semicerchio si apre di più e si allarga con il numero di giocatori (circa 85 cm a testa)
func _geometria(n: int) -> void:
	# un semicerchio schiacciato: largo quanto serve, ma poco profondo, così nessuno finisce lontano sul fondale
	larghezza = clampf((0.3 if _due_file(n) else (0.42 if piatto else 0.36)) * n, 1.8, 4.4 if piatto else 3.9)
	raggio = clampf(0.2 * n, 1.2, 1.9)
	centro_c = Vector3(0, 0, 0.7)
	lontano = maxf(1.0, (1.5 * larghezza + 1.3) / 5.4)
	guardo_z = 0.0

func _angolo(i: int, n: int) -> float:
	var a := deg_to_rad(clampf(30.0 + 4.0 * n, 50.0, 80.0))
	return lerpf(-a, a, i / float(maxi(n - 1, 1))) if n > 1 else 0.0

func posto(i: int, n: int) -> Vector3:
	var a := _angolo(i, n)
	var p := centro_c + Vector3(sin(a) * larghezza, 0, -cos(a) * raggio)
	if _due_file(n) and i % 2 == 1:
		# la fila dietro: un po' più indietro e più larga, negli spazi tra quelli davanti
		p = centro_c + Vector3(sin(a) * (larghezza + 0.5), 0, -cos(a) * (raggio + 1.4) - 0.4)
	return p

func centro() -> Vector3:
	return centro_c

## dove si mette chi è accusato: al centro, uno accanto all'altro
func _al_centro(k: int) -> Vector3:
	# due candidati ai lati del centro, così tra loro si vede chi vota dalle panche (99: proprio al centro)
	var off: float = 0.0 if k == 99 else [-0.75, 0.75, -2.1, 2.1, 0.0][k % 5]
	return centro_c + Vector3(off, 0, 0.15)

func _panche() -> void:
	for b in panche:
		b.queue_free()
	panche.clear()
	# con due file di figure in piedi le panche coprirebbero le gambe di quelle dietro
	if not modelli.has("panca") or _due_file(n_gioc):
		return
	var modello: Node3D = modelli["panca"]
	var bb := AABB()
	var primo := true
	for m in modello.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = m.transform * m.mesh.get_aabb()
		bb = ab if primo else bb.merge(ab)
		primo = false
	# le panche uniscono due posti vicini della stessa fila
	var file := [range(n_gioc)]
	if _due_file(n_gioc):
		file = [range(0, n_gioc, 2), range(1, n_gioc, 2)]
	var coppie := []
	for f in file:
		var j := 0
		while j < f.size():
			coppie.append([f[j], f[j + 1] if j + 1 < f.size() else -1])
			j += 2
	for cp in coppie:
		var a := posto(cp[0], n_gioc)
		var ha_b: bool = int(cp[1]) >= 0
		var b := posto(cp[1], n_gioc) if ha_b else a
		var mezzo := (a + b) * 0.5
		var fuori := (mezzo - centro_c)
		fuori.y = 0
		fuori = fuori.normalized()
		var tang := (b - a) if ha_b else Vector3(fuori.z, 0, -fuori.x)
		tang.y = 0
		tang = tang.normalized()
		var lung := (a.distance_to(b) + 0.75) if ha_b else 0.85
		var nodo := Node3D.new()
		add_child(nodo)
		nodo.position = mezzo + fuori * DIETRO * 0.9
		nodo.rotation.y = atan2(-tang.z, tang.x)
		var copia: Node3D = modello.duplicate()
		nodo.add_child(copia)
		copia.scale = Vector3(lung / maxf(bb.size.x, 0.01), 0.47 / maxf(bb.size.y, 0.01), 0.46 / maxf(bb.size.z, 0.01))
		copia.position = -Vector3(bb.get_center().x * copia.scale.x, bb.position.y * copia.scale.y, bb.get_center().z * copia.scale.z)
		panche.append(nodo)

## con le figure dipinte e tanti giocatori si sta su due file sfalsate
func _due_file(n: int) -> bool:
	return piatto and n > 9

# ------------------------------------------------------------------ una partita nuova: tutti seduti in piazza come Villici
func nuova(n: int) -> void:
	_dentro()
	for id in attori.keys():
		_togli_tag(attori[id])
		attori[id]["nodo"].queue_free()
	attori.clear()
	stato.clear()
	modello_att.clear()
	_coda.clear()
	_film_visti = 0
	_slot.clear()
	_ronda = false
	ruolo_att.clear()
	in_alto.clear()
	morti_cambiati.emit()
	n_gioc = n
	in_replay = false
	in_scena = false
	didascalia.text = ""
	_geometria(n)
	zoom = 1.0
	yaw = 0.0
	_aggiorna_camera()
	_panche()
	for i in n:
		_metti(i, modello_di("villager", i))
		grigio(str(i), true)
		fai(str(i), "seduto", 0.0)
	_etichette()

## carica (se mancano) i modelli dei ruoli di questo mazzo
func carica_ruoli(ruoli: Array) -> void:
	if piatto:
		return
	var nomi := []
	for r in ruoli:
		var m := modello_di(str(r))
		if m.begins_with("villager"):
			continue
		if not modelli.has(m) and not m in nomi:
			nomi.append(m)
	if nomi.is_empty():
		return
	var cl := CanvasLayer.new()
	cl.layer = 6
	add_child(cl)
	var l := Label.new()
	l.add_theme_font_override("font", load("res://assets/font/LilitaOne.ttf"))
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color("f4c542"))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.08))
	l.add_theme_constant_override("outline_size", 12)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cl.add_child(l)
	var k := 0
	for n in nomi:
		l.text = "Arrivano gli abitanti... %d%%" % (100 * k / nomi.size())
		if not modelli.has(n):
			modelli[n] = await _gltf("3d/%s.glb" % n)
		k += 1
	cl.queue_free()

func _metti(i: int, modello: String) -> void:
	if not piatto and not modelli.has(modello):
		# modello non ancora caricato: intanto un villico
		modello = VILLICI[(i * 3 + 1) % VILLICI.size()]
	var id := str(i)
	var anim := ""
	var pos_v := posto(i, n_gioc)
	var rot := NAN
	var vecchi := {}
	if attori.has(id):
		if modello_att.get(id, "") == modello:
			return
		var vecchio: Node3D = attori[id]["nodo"]
		pos_v = vecchio.position
		rot = vecchio.rotation.y
		if attori[id].has("ap"):
			var ap: AnimationPlayer = attori[id]["ap"]
			anim = ap.current_animation
		vecchi = attori[id]
		vecchio.queue_free()
		attori.erase(id)
	aggiungi(id, modello, pos_v, centro())
	if not is_nan(rot):
		attori[id]["nodo"].rotation.y = rot
	for k in ["idle", "vel", "tag", "tag3d"]:
		if vecchi.has(k):
			attori[id][k] = vecchi[k]
	if vecchi.get("grigio", false):
		grigio(id, true)
	modello_att[id] = modello
	if not piatto:
		var sk: Skeleton3D = attori[id]["nodo"].find_children("*", "Skeleton3D", true, false)[0]
		attori[id]["sk"] = sk
		attori[id]["testa"] = sk.find_bone("mixamorig_HeadTop_End")
	elif vecchi.has("anim"):
		anim = str(vecchi["anim"])
	if anim != "":
		fai(id, anim, 0.0)

## nome e selfie sopra la testa: un cartellino nella scena 3D, alla profondità del personaggio
## (chi sta davanti lo copre), disegnato una volta in una piccola vista e sempre girato verso la camera
func _etichette() -> void:
	if strato_nomi == null:
		return
	for c in strato_nomi.get_children():
		if c != lampo and c != didascalia:
			c.queue_free()
	var sc := clampf(1.25 - 0.04 * n_gioc, 0.7, 1.0)
	for id in attori:
		_togli_tag(attori[id])
		if id == "ombra":
			continue
		if etichetta_cb.is_valid():
			var c: Control = etichetta_cb.call(int(id))
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var px := 2.0
			c.scale = Vector2(px, px)
			c.position = Vector2.ZERO
			var vp := SubViewport.new()
			vp.transparent_bg = true
			vp.disable_3d = true
			vp.size = Vector2i(int(c.size.x * px), int(c.size.y * px))
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			vp.add_child(c)
			var sp := Sprite3D.new()
			sp.texture = vp.get_texture()
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.shaded = false
			sp.double_sided = true
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sp.pixel_size = 0.0026 * sc
			sp.offset = Vector2(0, vp.size.y * 0.5)
			sp.add_child(vp)
			add_child(sp)
			attori[id]["tag"] = c
			attori[id]["tag3d"] = sp
			# la foto può arrivare dopo: ridisegna il cartellino ancora un paio di volte
			get_tree().create_timer(0.6).timeout.connect(func(): if is_instance_valid(vp): vp.render_target_update_mode = SubViewport.UPDATE_ONCE)
			get_tree().create_timer(2.0).timeout.connect(func(): if is_instance_valid(vp): vp.render_target_update_mode = SubViewport.UPDATE_ONCE)

func _togli_tag(a: Dictionary) -> void:
	if a.has("tag3d") and is_instance_valid(a["tag3d"]):
		a["tag3d"].queue_free()
	a.erase("tag3d")
	a.erase("tag")

func _process(_d: float) -> void:
	if piatto and visible:
		_anima_figure()
	# chi indica qualcuno gli tiene dietro con tutto il corpo mentre cammina (il braccio non si torce)
	for id in attori:
		var a: Dictionary = attori[id]
		if not a.has("segui") or not attori.has(str(a["segui"])):
			continue
		var n: Node3D = a["nodo"]
		var d := pos(str(a["segui"])) - n.position
		if Vector2(d.x, d.z).length() < 0.05:
			continue
		if piatto:
			_specchia(n, pos(str(a["segui"])))
			a["sporgi"] = -0.16 if d.x < 0 else 0.16
		else:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), minf(1.0, _d * 5.0))
	if strato_nomi == null or not visible:
		return
	for id in attori:
		var a: Dictionary = attori[id]
		if a.has("bersaglio") and a.has("punta"):
			a["punta"].bersaglio = a["bersaglio"].call()
		if not a.has("tag3d"):
			continue
		var c: Sprite3D = a["tag3d"]
		if a.get("via", false) or not a["nodo"].visible:
			c.visible = false
			continue
		var p: Vector3 = a["nodo"].global_position + Vector3(0, 1.95, 0)
		if piatto:
			p = a["perno"].global_transform * Vector3(0, float(a["alt"]) + 0.08, 0)
		elif int(a["testa"]) >= 0:
			var sk: Skeleton3D = a["sk"]
			p = sk.global_transform * sk.get_bone_global_pose(int(a["testa"])).origin + Vector3(0, 0.05, 0)
		c.visible = true
		c.global_position = p
	for id in _parla_fino.keys():
		if Time.get_ticks_msec() > int(_parla_fino[id]):
			_parla_fino.erase(id)
			if attori.has(id) and not in_scena:
				_torna_a_sedere(id)

# ------------------------------------------------------------------ gesti: alzarsi, sedersi, indicare
func alzati(id: String) -> void:
	if not attori.has(id) or attori[id].get("a_terra", false):
		return
	if attori[id].get("seduto", false):
		await fai_e_aspetta(id, "alza", 2.6)
	fai(id, "fermo", 0.3)

func _torna_a_sedere(id: String) -> void:
	if not attori.has(id) or attori[id].get("a_terra", false):
		return
	var casa := posto(int(id), n_gioc)
	var n: Node3D = attori[id]["nodo"]
	_slot.erase(id)
	china(id, 0.0, 0.0)
	if n.position.distance_to(casa) > 0.15:
		await cammina(id, casa, "cammina", 1.1)
	await guarda(id, centro())
	if not attori[id].get("seduto", false):
		await fai_e_aspetta(id, "siede", 2.4)
	fai(id, "seduto", 0.2)
	stato[id] = "seduto"

## punta il braccio destro verso un altro personaggio (o lo abbassa con verso = "")
func indica(id: String, verso: String) -> void:
	if not attori.has(id):
		return
	var a: Dictionary = attori[id]
	if piatto:
		# la figura si sporge verso chi accusa
		if verso != "" and attori.has(verso):
			_specchia(a["nodo"], pos(verso))
			a["sporgi"] = -0.16 if pos(verso).x < a["nodo"].position.x else 0.16
			a["segui"] = verso
		else:
			a["sporgi"] = 0.0
			a.erase("segui")
		await get_tree().create_timer(0.3).timeout
		return
	var sk: Skeleton3D = a["sk"]
	if not a.has("punta"):
		var pm := Punta.new()
		pm.influence = 0.0
		sk.add_child(pm)
		a["punta"] = pm
	var pm: Punta = a["punta"]
	var tw := create_tween()
	if verso != "" and attori.has(verso):
		a["segui"] = verso
		pm.alza = false
		a["bersaglio"] = func(): return pos(verso) + Vector3(0, 1.1, 0)
		pm.bersaglio = a["bersaglio"].call()
		tw.tween_property(pm, "influence", 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	else:
		a.erase("bersaglio")
		a.erase("segui")
		tw.tween_property(pm, "influence", 0.0, 0.35)
	await tw.finished

## alza la mano destra ben in alto, un po' verso chi si vota
func mano(id: String, verso: String) -> void:
	if not attori.has(id):
		return
	var a: Dictionary = attori[id]
	if piatto:
		fai(id, "mano_su", 0.2)
		return
	if not a.has("punta"):
		var pm := Punta.new()
		pm.influence = 0.0
		a["sk"].add_child(pm)
		a["punta"] = pm
	var pm: Punta = a["punta"]
	pm.alza = true
	a["bersaglio"] = func(): return pos(verso) + Vector3(0, 1.2, 0) if attori.has(verso) else pos(id) + Vector3(0, 1.2, 3)
	pm.bersaglio = a["bersaglio"].call()
	var tw := create_tween()
	tw.tween_property(pm, "influence", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	await tw.finished

func _scuoti(forza := 0.25) -> void:
	var base_y := yaw
	for k in 8:
		yaw = base_y + randf_range(-1, 1) * forza * 0.08 * (1.0 - k / 8.0)
		_aggiorna_camera()
		await get_tree().create_timer(0.04).timeout
	yaw = base_y
	_aggiorna_camera()

func _flash() -> void:
	if lampo == null:
		return
	lampo.color.a = 0.45
	var tw := create_tween()
	tw.tween_property(lampo, "color:a", 0.0, 0.6)

## qualcuno ha appena dichiarato: si alza, parla gesticolando e poi torna a sedere
func parla(i: int) -> void:
	var id := str(i)
	if in_replay or in_scena or not attori.has(id) or stato.get(id, "") != "seduto":
		return
	stato[id] = "parla"
	await alzati(id)
	fai(id, "parla" if randf() < 0.6 else "litiga", 0.3)
	_parla_fino[id] = Time.get_ticks_msec() + 4500

const FONDO_FASE := {"sala": "festa", "rivela": "rivelazione", "notte": "notte", "alba": "alba", "giorno": "giorno",
	"voto": "tramonto", "ballottaggio": "tramonto"}

func _vivo(m, i: int) -> bool:
	var S: Dictionary = m.S
	if m is Classico:
		return bool(S["g"][i].get("vivo", true))
	return not (S["fase"] == "fine" and i in S.get("morti", []))

## allinea la piazza a quello che è pubblico nella partita: chi ha dichiarato cosa, chi è morto, i voti
func sincronizza(m) -> void:
	_ultimo_m = m
	if in_replay:
		return
	var S: Dictionary = m.S
	var f: String = S["fase"]
	var classico: bool = m is Classico
	if not in_scena:
		if f == "fine":
			var lupi_vincono: bool = "lupi" in S["esito"].get("squadre", []) and not "villaggio" in S["esito"].get("squadre", [])
			imposta_fondale("luna_rossa" if lupi_vincono else "festa", 2.0)
		else:
			imposta_fondale(FONDO_FASE.get(f, "giorno"), 2.0)
	if not pronta or attori.is_empty():
		return
	if f == "notte" and not in_replay and not in_scena and _coda.is_empty():
		_ronda_notte()
	else:
		_ronda = false
	# le scene pubbliche nuove (accuse, ballottaggi, voti, morti): si recitano una dopo l'altra
	var film: Array = S.get("film", [])
	while _film_visti < film.size():
		var e: Dictionary = film[_film_visti]
		_film_visti += 1
		if str(e["t"]) in ["sospetti", "ballottaggio", "voti", "voto_finale", "muore", "spara"]:
			_coda.append(e)
	if not _coda.is_empty() and not in_scena:
		_regia(m)
		return
	if in_scena:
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
		if _cambia(i, r):
			cambiati = true
		var dichiarato: bool = S["dich"].has(id) and str(S["dich"][id].get("r", "")) != ""
		grigio(id, not (f == "fine" or dichiarato or (classico and bool(g.get("svelato", false)))))
		if not _vivo(m, i):
			if not attori[id].get("via", false):
				if not attori[id].get("a_terra", false):
					fai(id, "muore", 0.3)
				_sparisci(id, 2.0)
			continue
		# i sospettati del ballottaggio aspettano al centro
		if classico and i in S.get("sospetti", []) and f in ["giorno", "voto", "ballottaggio"]:
			var k_c := _posto_libero(id)
			if stato.get(id, "") != "centro" and pos(id).distance_to(_al_centro(k_c)) > 0.2:
				stato[id] = "centro"
				_vai_al_centro(id, k_c)
			continue
		var voglio := "sonnecchia_seduto" if f == "notte" else "seduto"
		if f == "fine" and i in S["esito"].get("vincitori", []):
			voglio = "trionfo"
		if stato.get(id, "") == "parla":
			continue
		if stato.get(id, "") != voglio:
			if voglio == "trionfo":
				stato[id] = voglio
				_esulta(id)
			elif attori[id]["nodo"].position.distance_to(posto(i, n_gioc)) > 0.15 or not attori[id].get("seduto", false):
				stato[id] = voglio
				_torna_e(id, voglio)
			else:
				stato[id] = voglio
				fai(id, voglio, 0.8)
	if cambiati:
		_etichette()

func _esulta(id: String) -> void:
	await alzati(id)
	fai(id, "trionfo", 0.3)

func _torna_e(id: String, anim: String) -> void:
	await _torna_a_sedere(id)
	fai(id, anim, 0.8)

## la piazza sta ancora recitando (o ha scene pubbliche da recitare)?
func occupata(m) -> bool:
	if not pronta or attori.is_empty() or in_replay:
		return false
	if in_scena or not _coda.is_empty():
		return true
	var film: Array = m.S.get("film", [])
	for k in range(_film_visti, film.size()):
		if str(film[k]["t"]) in ["sospetti", "ballottaggio", "voti", "voto_finale", "muore", "spara"]:
			return true
	return false

func _regia(m) -> void:
	in_scena = true
	_ronda = false
	var morti := {}
	while not _coda.is_empty():
		var e: Dictionary = _coda.pop_front()
		await _recita(e, m, morti)
	in_scena = false
	stato.clear()
	if _ultimo_m != null:
		sincronizza(_ultimo_m)

# ------------------------------------------------------------------ le scene del villaggio (in diretta e nel replay)
## gruppi: [[accusato, [accusatori...]], ...] dal più votato. Per ognuno: gli accusatori si alzano e lo indicano,
## lui si alza e va piano al centro della piazza a testa bassa, scuotendo la testa; poi tocca al gruppo dopo.
func _scena_accuse(gruppi: Array, morti: Dictionary) -> void:
	for gr in gruppi:
		var b := str(gr[0])
		if morti.has(int(b)) or not attori.has(b):
			continue
		var acc: Array = gr[1].filter(func(x): return not morti.has(int(x)) and str(x) != b)
		# 1. tutti gli accusatori si alzano e lo indicano (insieme), e restano così
		await _insieme(acc.map(func(x): return _alza_e_indica.bind(str(x), b)))
		await get_tree().create_timer(1.0).timeout
		# 2. solo allora l'accusato si alza e va al centro, mentre lo indicano ancora
		await _vai_al_centro(b, _posto_libero(b))
		await get_tree().create_timer(0.6).timeout
		# 3. gli accusatori abbassano il braccio e tornano a sedere
		await _insieme(acc.map(func(x): return _abbassa_e_siedi.bind(str(x))))
		await get_tree().create_timer(0.5).timeout

var _slot := {}   # id -> posto al centro occupato da un accusato

## il primo posto al centro libero (o quello che ha già)
func _posto_libero(b: String) -> int:
	if _slot.has(b):
		return int(_slot[b])
	var presi := _slot.values()
	var k := 0
	while k in presi:
		k += 1
	_slot[b] = k
	return k

## l'accusato si alza, va piano al centro a testa bassa e si gira verso il pubblico
func _vai_al_centro(b: String, k: int) -> void:
	if not attori.has(b):
		return
	_slot[b] = k
	var dove := _al_centro(k)
	if pos(b).distance_to(dove) > 0.2:
		await alzati(b)
		await cammina_mesto(b, dove)
	await guarda(b, dove + Vector3(0, 0, 3))
	_aspetta(b)

## in piedi, rassegnato, si muove appena e tiene la testa bassa
func _aspetta(b: String) -> void:
	if not attori.has(b):
		return
	if piatto or attori[b]["ap"].has_animation("attesa"):
		fai(b, "attesa", 0.4, 0.8)
	else:
		fai(b, "fermo", 0.4, 0.5)
	china(b, 1.0, 0.0)

func _abbassa_e_siedi(a: String) -> void:
	if _slot.has(a):
		await indica(a, "")
		await guarda(a, pos(a) + Vector3(0, 0, 3))
		_aspetta(a)
		return
	await indica(a, "")
	await _torna_a_sedere(a)

## esegue più azioni insieme e aspetta che finiscano tutte
func _insieme(azioni: Array) -> void:
	var resto := [azioni.size()]
	for f in azioni:
		_esegui(f, resto)
	while resto[0] > 0:
		await get_tree().process_frame

func _esegui(f: Callable, resto: Array) -> void:
	await f.call()
	resto[0] -= 1

func _alza_e_indica(a: String, b: String) -> void:
	if _slot.has(a):
		# è già al centro: indica da lì, senza tornare alla panca
		china(a, 0.0, 0.0)
		await guarda(a, pos(b))
		indica(a, b)
		return
	await alzati(a)
	await guarda(a, pos(b))
	indica(a, b)

## ballottaggio: i candidati stanno al centro uno accanto all'altro; a turno uno fa un passo avanti,
## chi lo vuole linciare si alza e alza una mano, poi lui torna indietro e tocca all'altro
func _scena_mani(sosp: Array, voti: Dictionary, morti: Dictionary) -> void:
	var cand := sosp.filter(func(x): return not morti.has(int(x)) and attori.has(str(x)))
	var azioni := []
	for s in cand:
		azioni.append(_vai_al_centro.bind(str(s), _posto_libero(str(s))))
	await _insieme(azioni)
	await get_tree().create_timer(0.6).timeout
	for s in cand:
		var chi := []
		for k in voti:
			if int(voti[k]) == int(s) and not morti.has(int(k)) and str(k) != str(s):
				chi.append(str(k))
		await _turno_voto(str(s), chi, cand.filter(func(x): return str(x) != str(s)))

## un candidato fa un passo avanti (l'altro uno indietro), i suoi votanti si alzano con una mano alzata,
## poi tornano a sedere e i due si rimettono uno accanto all'altro
func _turno_voto(b: String, chi: Array, altri: Array = []) -> void:
	var avanti := Vector3(0, 0, 0.6)
	var dietro := Vector3(0, 0, -0.45)
	var azioni := [_passo_e_aspetta.bind(b, avanti, false)]
	for o in altri:
		azioni.append(_passo_e_aspetta.bind(str(o), dietro, true))
	await _insieme(azioni)
	await get_tree().create_timer(0.6).timeout
	await _insieme(chi.map(func(c): return _alza_mano.bind(c, b)))
	await get_tree().create_timer(2.6 if chi.size() > 0 else 1.4).timeout
	await _insieme(chi.map(func(c): return _abbassa_e_siedi.bind(c)))
	await get_tree().create_timer(0.3).timeout
	azioni = [_passo_e_aspetta.bind(b, -avanti, true)]
	for o in altri:
		azioni.append(_passo_e_aspetta.bind(str(o), -dietro, false))
	await _insieme(azioni)
	await get_tree().create_timer(0.6).timeout

func _passo_e_aspetta(b: String, d: Vector3, indietro: bool) -> void:
	await passo(b, d, indietro)
	_aspetta(b)

func _alza_mano(c: String, b: String) -> void:
	await alzati(c)
	await guarda(c, pos(b))
	await mano(c, b)

func _gruppi(voti: Dictionary, solo: Array = []) -> Array:
	var per := {}
	for k in voti:
		var t := int(voti[k])
		if t < 0:
			continue
		if solo.size() > 0 and not t in solo:
			continue
		if not per.has(t):
			per[t] = []
		per[t].append(int(k))
	var ord := per.keys()
	ord.sort_custom(func(x, y): return per[x].size() > per[y].size())
	var out := []
	for t in ord:
		out.append([t, per[t]])
	return out

func _muori(b: String, morti: Dictionary) -> void:
	if morti.has(int(b)) or not attori.has(b) or attori[b].get("via", false):
		return
	morti[int(b)] = true
	_slot.erase(b)
	china(b, 0.0, 0.0)
	indica(b, "")
	await fai_e_aspetta(b, "muore")
	await _sparisci(b, 0.9)

## recita un evento del film; morti tiene chi è già a terra
func _recita(e: Dictionary, m, morti: Dictionary) -> void:
	var t: String = e["t"]
	match t:
		"sospetti":
			imposta_fondale("tramonto", 1.2)
			var sosp: Array = e["sosp"]
			var gr := _gruppi(e["v"], sosp)
			for s in sosp:
				var c := false
				for g in gr:
					c = c or int(g[0]) == int(s)
				if not c:
					gr.append([s, []])
			await _scena_accuse(gr, morti)
		"ballottaggio":
			imposta_fondale("tramonto", 1.2)
			await _scena_mani(e["sosp"], e["v"], morti)
			var b := str(e["b"])
			await get_tree().create_timer(0.6).timeout
			for s in e["sosp"]:
				if str(s) != b:
					_torna_a_sedere(str(s))
			await _muori(b, morti)
			await get_tree().create_timer(1.0).timeout
		"voti":
			imposta_fondale("tramonto", 1.2)
			var a := int(e.get("a", -1))
			var b := int(e["b"])
			_slot[str(b)] = 99
			await _scena_accuse([[b, [a] if a >= 0 else []]], morti)
			await _vai_al_centro(str(b), _posto_libero(str(b)))
			var v: Dictionary = e["v"]
			var si: Array = v.keys().filter(func(k): return v[k] and not morti.has(int(k)) and int(k) != b)
			await _turno_voto(str(b), si.map(func(k): return str(k)))
			# chi non viene giustiziato torna al suo posto (se muore, arriva subito l'evento "muore")
			if not _prossimo_muore(m, e, b):
				await _torna_a_sedere(str(b))
		"voto_finale":
			imposta_fondale("tramonto", 1.2)
			var v: Dictionary = e["v"]
			var gr := _gruppi(v)
			await _scena_accuse(gr, morti)
			var sosp := []
			for g in gr:
				sosp.append(g[0])
			await _scena_mani(sosp, v, morti)
			for s in sosp:
				if not int(s) in e.get("morti", []):
					_torna_a_sedere(str(s))
			for b in e.get("morti", []):
				await _muori(str(b), morti)
			await get_tree().create_timer(1.2).timeout
		"muore":
			if not in_replay and not morti.has(int(e["b"])) and _sbranato(m, e):
				await _attacco_ombra(str(e["b"]), morti)
			else:
				await _muori(str(e["b"]), morti)
		"spara":
			var a := str(e["a"])
			var b := str(e["b"])
			await guarda(a, pos(b))
			await indica(a, b)
			_flash()
			_scuoti(0.6)
			await get_tree().create_timer(0.8).timeout
			indica(a, "")
			await _muori(b, morti)

## morto stanotte per mano dei Lupi? (l'attacco è nel film, prima dell'alba)
func _sbranato(m, e: Dictionary) -> bool:
	if m == null:
		return false
	var film: Array = m.S.get("film", [])
	var k := film.find(e)
	while k > 0:
		k -= 1
		var x: Dictionary = film[k]
		if str(x["t"]) in ["notte", "giorno"]:
			return false
		if str(x["t"]) == "attacco" and int(x.get("b", -1)) == int(e["b"]) and str(x.get("esito", "")) == "morto":
			return true
	return false

# ------------------------------------------------------------------ la notte: l'ombra del lupo dietro le panche
var _ronda := false

func _ombra() -> String:
	if not attori.has("ombra"):
		aggiungi("ombra", "werewolf", Vector3(0, 0, -6), centro())
		var a: Dictionary = attori["ombra"]
		a["mats"] = []
		if piatto:
			a["tinta"] = Color(0.07, 0.06, 0.11)
			a["mat"].set_shader_parameter("alfa", 0.0)
		else:
			var nero := StandardMaterial3D.new()
			nero.albedo_color = Color(0.02, 0.02, 0.04, 0.0)
			nero.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			nero.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			for x in a["nodo"].find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = x
				for k in mi.mesh.get_surface_count():
					mi.set_surface_override_material(k, nero)
			a["nero"] = nero
			var sks: Array = a["nodo"].find_children("*", "Skeleton3D", true, false)
			a["sk"] = sks[0]
			a["testa"] = -1
		a["nodo"].visible = false
	return "ombra"

## l'ombra compare (on) o svanisce
func _ombra_vista(on: bool, t := 1.0) -> void:
	var a: Dictionary = attori[_ombra()]
	var n: Node3D = a["nodo"]
	if on:
		n.visible = true
	var tw := create_tween()
	if piatto:
		var m: ShaderMaterial = a["mat"]
		tw.tween_method(func(v): m.set_shader_parameter("alfa", v), float(m.get_shader_parameter("alfa")), 1.0 if on else 0.0, t)
	else:
		var nero: StandardMaterial3D = a["nero"]
		tw.tween_property(nero, "albedo_color:a", 0.88 if on else 0.0, t)
	await tw.finished
	if not on and is_instance_valid(n):
		n.visible = false

## dove passeggia l'ombra: dietro l'ultima fila
func _dietro_z() -> float:
	return centro_c.z - raggio - (3.8 if _due_file(n_gioc) else 2.4)

## mentre tutti dormono, l'ombra del lupo va su e giù dietro le panche
func _ronda_notte() -> void:
	if _ronda:
		return
	_ronda = true
	var id := _ombra()
	var n: Node3D = attori[id]["nodo"]
	var verso := 1.0 if randf() < 0.5 else -1.0
	n.position = Vector3(-verso * (larghezza + 1.6), 0, _dietro_z())
	_ombra_vista(true, 1.5)
	while _ronda and visible and attori.has(id):
		var x := randf_range(0.2, 1.0) * (larghezza + 0.6) * verso
		await cammina(id, Vector3(x, 0, _dietro_z() + randf_range(-0.3, 0.3)), "furtivo", 0.9)
		if not _ronda or not attori.has(id) or attori[id].get("attacca", false):
			break
		await guarda(id, centro())
		fai(id, "fermo", 0.4)
		await get_tree().create_timer(randf_range(0.8, 2.0)).timeout
		verso = -verso
	if attori.has(id) and not attori[id].get("attacca", false):
		_ombra_vista(false, 1.2)

## l'alba di una vittima dei Lupi: l'ombra arriva da dietro, ulula e le salta addosso
func _attacco_ombra(b: String, morti: Dictionary) -> void:
	if not attori.has(b):
		return
	_ronda = false
	var id := _ombra()
	var a: Dictionary = attori[id]
	a["attacca"] = true
	var n: Node3D = a["nodo"]
	var vp := pos(b)
	var fuori := vp - centro_c
	fuori.y = 0
	fuori = fuori.normalized() if fuori.length() > 0.05 else Vector3(0, 0, -1)
	if not n.visible:
		n.position = vp + fuori * 4.5
		_ombra_vista(true, 0.8)
	await cammina(id, vp + fuori * 2.0, "furtivo", 0.9)
	await guarda(id, vp)
	await fai_e_aspetta(id, "ululato", 1.3)
	await cammina(id, vp + fuori * 1.0, "corre", 4.0)
	fai(id, "assalto", 0.1)
	var tw := _sposta(id)
	tw.tween_property(n, "position", vp + fuori * 0.35, 0.5)
	await get_tree().create_timer(0.45).timeout
	_flash()
	_scuoti()
	morti[int(b)] = true
	_slot.erase(b)
	china(b, 0.0, 0.0)
	_guarda(attori[b]["nodo"], n.position)
	fai(b, "atterrato", 0.1)
	await get_tree().create_timer(1.4).timeout
	# l'ombra torna nel buio
	cammina(id, vp + fuori * 5.0, "corre", 3.0)
	_ombra_vista(false, 1.0)
	await _sparisci(b, 0.8)
	a["attacca"] = false

func _prossimo_muore(m, e: Dictionary, b: int) -> bool:
	var film: Array = m.S.get("film", [])
	var k := film.find(e)
	return k >= 0 and k + 1 < film.size() and str(film[k + 1]["t"]) == "muore" and int(film[k + 1]["b"]) == b

## il morto sprofonda e sparisce dalla piazza: il suo ritratto va in alto, accanto al riquadro della narrazione
signal morti_cambiati
var in_alto: Array = []      # id dei morti tolti dalla piazza, in ordine
var ruolo_att := {}          # id -> ruolo che la piazza mostra per lui

func _sparisci(id: String, attesa := 1.2) -> void:
	if not attori.has(id) or attori[id].get("via", false):
		return
	var a: Dictionary = attori[id]
	a["via"] = true
	_slot.erase(id)
	await get_tree().create_timer(attesa).timeout
	if not attori.has(id) or attori[id] != a:
		return
	var n: Node3D = a["nodo"]
	var tw := create_tween()
	if piatto:
		tw.tween_method(func(x): a["mat"].set_shader_parameter("alfa", x), 1.0, 0.0, 0.9)
	else:
		# svanisce: i materiali diventano trasparenti (anche l'ombra)
		var ms: Array = []
		for x in a["mats"]:
			var sm: StandardMaterial3D = x[2]
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			x[0].set_surface_override_material(x[1], sm)
			ms.append(sm)
		if a.has("ombra"):
			ms.append(a["ombra"])
		tw.tween_method(func(v):
			for q in ms:
				q.albedo_color.a = v, 1.0, 0.0, 1.0)
	await tw.finished
	if attori.has(id) and attori[id] == a:
		n.visible = false
	if not id in in_alto:
		in_alto.append(id)
		morti_cambiati.emit()

## rimette in piazza chi era stato tolto (per il replay)
func _ritorna(id: String) -> void:
	if not attori.has(id):
		return
	var a: Dictionary = attori[id]
	a.erase("via")
	a["nodo"].visible = true
	if piatto:
		a["mat"].set_shader_parameter("alfa", 1.0)
		return
	for x in a["mats"]:
		x[2].transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		x[2].albedo_color.a = 1.0
	if a.has("ombra"):
		a["ombra"].albedo_color.a = 1.0

## cambia il personaggio mostrato per un giocatore (chi è già stato tolto cambia solo il ritratto in alto)
func _cambia(i: int, r: String) -> bool:
	var id := str(i)
	var prima := str(ruolo_att.get(id, ""))
	ruolo_att[id] = r
	if attori.has(id) and attori[id].get("via", false):
		if prima != r:
			morti_cambiati.emit()
		return false
	var mod := modello_di(r, i)
	if modello_att.get(id, "") != mod:
		_metti(i, mod)
		return true
	return false

## il ritratto per un ruolo: il volto della figura dipinta (assets/ritratti)
const RITRATTI_SIMILI := {"lt_lupo": "werewolf", "lt_villico": "villager", "lt_veggente": "seer", "lt_massone": "mason",
	"lt_indemoniato": "minion", "lt_mitomane": "doppelganger", "lt_guardia": "bodyguard", "lt_medium": "aura_seer",
	"lt_gufo": "revealer", "lt_criceto": "village_idiot", "werewolf_2": "werewolf"}
static func ritratto_di(r: String) -> String:
	if r.begins_with("villager"):
		return "villager"
	if r in RUOLI_2D:
		return r
	return str(RITRATTI_SIMILI.get(r, SIMILI.get(r, "villager")))

func aggiorna_etichette() -> void:
	_etichette()

# ------------------------------------------------------------------ il replay: la partita rifatta dai personaggi veri
func _visita(id: String, verso_id: String, anim_la := "fermo", sosta := 0.8) -> void:
	var casa_p: Vector3 = posto(int(id), n_gioc)
	await alzati(id)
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
	await _torna_a_sedere(id)
	fai(id, "sonnecchia_seduto", 0.6)

## l'attacco dei Lupi: il primo corre verso la vittima, ulula e le salta addosso; lei viene travolta
func _attacco(e: Dictionary, morti: Dictionary) -> void:
	var b := str(e["b"])
	var l: Array = e.get("l", [])
	imposta_fondale("luna_rossa", 1.0)
	var capo := ""
	for x in l:
		if not morti.has(int(x)):
			capo = str(x)
			break
	var esito := str(e.get("esito", ""))
	if capo != "":
		var altri := l.filter(func(x): return str(x) != capo and not morti.has(int(x)))
		await alzati(capo)
		for x in altri:
			alzati(str(x))
		var vp := pos(b)
		var dir := pos(capo) - vp
		dir.y = 0
		dir = dir.normalized()
		await cammina(capo, vp + dir * 2.2, "furtivo", 1.0)
		await guarda(capo, vp)
		await fai_e_aspetta(capo, "ululato")
		# la vittima si sveglia di soprassalto
		fai(b, "paura", 0.2)
		_guarda(attori[b]["nodo"], pos(capo))
		await cammina(capo, vp + dir * 1.2, "corre", 4.0)
		fai(capo, "assalto", 0.1)
		var tw := create_tween()
		tw.tween_property(attori[capo]["nodo"], "position", vp + dir * 0.45, 0.5)
		await get_tree().create_timer(0.45).timeout
		_flash()
		_scuoti()
		if esito == "morto":
			morti[int(b)] = true
			_guarda(attori[b]["nodo"], pos(capo))
			fai(b, "atterrato", 0.1)
		else:
			fai(b, "paura", 0.2)
		await get_tree().create_timer(1.4).timeout
		if esito == "morto":
			_sparisci(b, 1.6)
		await fai_e_aspetta(capo, "trionfo", 1.4)
		_a_casa(capo)
		for x in altri:
			_a_casa(str(x))
		await get_tree().create_timer(1.2).timeout
	elif esito == "morto":
		morti[int(b)] = true
		fai(b, "atterrato", 0.1)
		_sparisci(b, 1.6)
	if esito != "morto":
		await get_tree().create_timer(1.0).timeout
		fai(b, "sonnecchia_seduto", 0.6)
	if esito == "maledetto":
		_metti(int(b), "werewolf")
		_etichette()
	imposta_fondale("notte", 1.0)

func replay(m) -> void:
	if not pronta:
		return
	in_replay = true
	in_scena = false
	_coda.clear()
	var S: Dictionary = m.S
	var classico: bool = m is Classico
	var n: int = S["n"]
	n_gioc = n
	_geometria(n)
	_aggiorna_camera()
	# all'inizio ognuno ha il suo personaggio vero (quello della carta ricevuta), seduto al suo posto
	for i in n:
		var r: String = str(S["g"][i]["iniz"]["r"]) if not classico else str(S["g"][i]["iniz"])
		_ritorna(str(i))
		_cambia(i, r)
		china(str(i), 0.0, 0.0)
		var nodo: Node3D = attori[str(i)]["nodo"]
		nodo.position = posto(i, n)
		_guarda(nodo, centro())
		indica(str(i), "")
		grigio(str(i), false)
		fai(str(i), "sonnecchia_seduto", 0.0)
	_etichette()
	_slot.clear()
	in_alto.clear()
	morti_cambiati.emit()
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
						_a_casa(str(i))
				await get_tree().create_timer(2.5).timeout
			"giorno":
				imposta_fondale("alba", 1.2)
				await get_tree().create_timer(1.2).timeout
				imposta_fondale("giorno", 1.2)
				for i in n:
					if not morti.has(i):
						fai(str(i), "seduto", 0.8)
				await get_tree().create_timer(1.6).timeout
			"lupi":
				imposta_fondale("luna_rossa", 1.0)
				for p in e["l"]:
					alzati(str(p))
				await get_tree().create_timer(1.4).timeout
				for p in e["l"]:
					var altri: Array = e["l"].filter(func(x): return x != p)
					if altri.size() > 0:
						guarda(str(p), pos(str(altri[0])))
				for p in e["l"]:
					fai(str(p), "ululato", 0.3)
				await get_tree().create_timer(2.2).timeout
				for p in e["l"]:
					_a_casa(str(p))
				await get_tree().create_timer(2.0).timeout
				imposta_fondale("notte", 1.0)
			"guarda", "visita", "sveglia", "protegge":
				var a := str(e["a"])
				imposta_fondale("magia", 1.0)
				if t == "sveglia":
					await alzati(a)
					await get_tree().create_timer(1.5).timeout
					await _a_casa(a)
				else:
					await _visita(a, str(e["b"]), "mano_su" if t == "protegge" else "fermo", 1.2)
					if t == "guarda" and str(e["b"]) != "-1":
						await indica(a, str(e["b"]))
						await get_tree().create_timer(0.8).timeout
						indica(a, "")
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
				await _attacco(e, morti)
			_:
				await _recita(e, m, morti)
	# le carte finali: chi è stato scambiato cambia personaggio
	if not classico:
		for i in n:
			_cambia(i, m.ruolo_finale(i))
		_etichette()
	didascalia.text = "Vince il Villaggio!" if "villaggio" in S["esito"].get("squadre", []) else ("Vincono i Lupi Mannari!" if "lupi" in S["esito"].get("squadre", []) else "Fine della partita")
	var lupi_vincono: bool = "lupi" in S["esito"].get("squadre", []) and not "villaggio" in S["esito"].get("squadre", [])
	imposta_fondale("luna_rossa" if lupi_vincono else "festa", 2.0)
	for p in S["esito"].get("vincitori", []):
		if not morti.has(int(p)):
			_esulta(str(p))
	await get_tree().create_timer(5.0).timeout
	didascalia.text = ""
	in_replay = false
	stato.clear()
	_film_visti = S.get("film", []).size()

# ------------------------------------------------------------------ prova (?piazza3d): tutti i personaggi in piazza
var quanti_prova := 16

func prova() -> void:
	await prepara(MODELLI)
	var nomi := BASE + ["villager_contadina", "villager_anziano", "villager_fornaia", "villager_ragazzo"]
	if piatto:
		nomi = ["villager", "werewolf", "seer", "witch", "bodyguard", "hunter", "villager_contadina", "prince", "cursed", "mason",
			"villager_anziano", "drunk", "alpha_wolf", "village_idiot", "insomniac", "villager_fornaia"]
	_dentro()
	nomi = nomi.slice(0, quanti_prova)
	n_gioc = nomi.size()
	_geometria(n_gioc)
	_aggiorna_camera()
	_panche()
	for k in nomi.size():
		aggiungi(str(k), nomi[k], posto(k, n_gioc), centro())
		modello_att[str(k)] = nomi[k]
		if not piatto:
			var sk: Skeleton3D = attori[str(k)]["nodo"].find_children("*", "Skeleton3D", true, false)[0]
			attori[str(k)]["sk"] = sk
			attori[str(k)]["testa"] = sk.find_bone("mixamorig_HeadTop_End")
		fai(str(k), "seduto", 0.0)
	var lupo := "1"
	var vitt := "0"
	while true:
		imposta_fondale("notte", 1.5)
		for id in attori:
			fai(id, "sonnecchia_seduto", 0.8)
		_ronda_notte()
		await get_tree().create_timer(7.0).timeout
		_ronda = false
		imposta_fondale("alba", 2.0)
		await _attacco_ombra(vitt, {})
		await get_tree().create_timer(1.0).timeout
		imposta_fondale("giorno", 1.5)
		for id in attori:
			if id != vitt:
				fai(id, "seduto", 0.8)
		await get_tree().create_timer(2.0).timeout
		var n6 := n_gioc - 1
		await _recita({"t": "sospetti", "v": {"2": 1, "3": 1, str(mini(4, n6)): 5 if n6 >= 5 else 2}, "sosp": [1, mini(5, n6)]}, null, {vitt.to_int(): true})
		await _recita({"t": "ballottaggio", "v": {"2": 1, "3": 1, str(mini(4, n6)): mini(5, n6)}, "sosp": [1, mini(5, n6)], "b": 1}, null, {vitt.to_int(): true})
		await get_tree().create_timer(3.0).timeout
		_slot.clear()
		in_alto.clear()
		morti_cambiati.emit()
		for id in attori:
			_ritorna(id)
			china(id, 0.0, 0.0)
			attori[id]["nodo"].position = posto(int(id), n_gioc)
			_guarda(attori[id]["nodo"], centro())
			fai(id, "seduto", 0.0)

# ------------------------------------------------------------------ le figure 2D: un teatrino di carta sulla stessa piazza
const DURATE_2D := {"alza": 0.35, "siede": 0.35, "muore": 1.0, "atterrato": 0.9, "ululato": 1.8, "trionfo": 1.6, "mano_su": 1.2,
	"assalto": 0.8, "balzo": 0.5}
var _sh_figura: Shader = null

func _shader_figura() -> Shader:
	if _sh_figura == null:
		_sh_figura = Shader.new()
		_sh_figura.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tinta : source_color = vec4(1.0);
uniform float grigio = 0.0;
uniform float specchio = 0.0;
uniform float alfa = 1.0;
void fragment() {
	vec2 uv = UV;
	if (specchio > 0.5) { uv.x = 1.0 - uv.x; }
	vec4 c = texture(tex, uv);
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(c.rgb, vec3(g) * 0.95, grigio) * tinta.rgb;
	// chi muore si dissolve a puntini
	if (alfa < 1.0 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) > alfa) { discard; }
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}"""
	return _sh_figura

func _aggiungi_figura(id: String, ruolo: String, pos: Vector3) -> void:
	var r := ruolo
	var variante := 0
	if r.begins_with("villager"):
		variante = VILLICI.find(r)
		r = "villager"
	if not figure.has(r):
		r = "villager"
	var tex: Texture2D = figure.get(r)
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	var perno := Node3D.new()
	n.add_child(perno)
	var alt := 1.72 if not "wolf" in r else 1.85
	alt *= [1.0, 0.95, 1.02, 0.93, 0.9][maxi(variante, 0) % 5]
	var lar := alt * float(tex.get_width()) / float(tex.get_height()) if tex else alt * 0.5
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(lar, alt)
	mi.mesh = q
	mi.position = Vector3(0, alt * 0.5, 0)
	var mat := ShaderMaterial.new()
	mat.shader = _shader_figura()
	mat.set_shader_parameter("tex", tex)
	# i cinque villici: stessa figura, ma girata e con una tinta diversa
	var tinte := [Color(1, 1, 1), Color(1.0, 0.9, 0.85), Color(0.9, 0.95, 1.0), Color(1.0, 0.97, 0.85), Color(0.92, 1.0, 0.9)]
	mat.set_shader_parameter("tinta", tinte[maxi(variante, 0) % 5])
	mi.material_override = mat
	perno.add_child(mi)
	# ombra morbida sotto i piedi
	var om := MeshInstance3D.new()
	var qo := QuadMesh.new()
	qo.size = Vector2(lar * 0.9, 0.5)
	qo.orientation = PlaneMesh.FACE_Y
	om.mesh = qo
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.5))
	gr.set_color(1, Color(0, 0, 0, 0))
	g.gradient = gr
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = g
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.material_override = sm
	om.position.y = 0.01
	n.add_child(om)
	attori[id] = {"nodo": n, "perno": perno, "fig": mi, "mat": mat, "alt": alt, "tinta": tinte[maxi(variante, 0) % 5],
		"idle": IDLE[randi() % IDLE.size()], "vel": randf_range(0.85, 1.15), "fase": randf() * TAU, "anim": "fermo",
		"t0": 0.0, "sporgi": 0.0, "mats": [], "specchio": variante % 2 == 1}
	mat.set_shader_parameter("specchio", 1.0 if variante % 2 == 1 else 0.0)

func _specchia(n: Node3D, verso: Vector3) -> void:
	for id in attori:
		if attori[id]["nodo"] == n:
			var a: Dictionary = attori[id]
			var dx := verso.x - n.position.x
			if absf(dx) > 0.05:
				# le illustrazioni guardano verso destra: a sinistra si girano
				a["mat"].set_shader_parameter("specchio", 1.0 if dx < 0 else 0.0)
			return

## i movimenti delle figure: respiro, passi, salti, cadute (calcolati a ogni fotogramma)
func _anima_figure() -> void:
	var ora := Time.get_ticks_msec() / 1000.0
	# le figure dipinte prendono appena il colore della luce della scena (più scure di notte, mai buie)
	var luce_c: Color = Color.WHITE.lerp(luce.light_color, 0.35) * clampf(luce.light_energy + 0.3, 0.7, 1.0)
	luce_c.a = 1.0
	for id in attori:
		var a: Dictionary = attori[id]
		if not a.has("perno"):
			continue
		var p: Node3D = a["perno"]
		var t := (ora - float(a["t0"])) * float(a.get("vel_a", 1.0))
		var c := ora * float(a["vel"]) + float(a["fase"])
		var an := str(a["anim"])
		var y := 0.0
		var rz := float(a["sporgi"])
		var sy := 1.0 + 0.012 * sin(c * 2.4)
		var sx := 1.0
		match an:
			"seduto", "fermo", "idle1", "idle2", "idle3", "idle4", "attesa":
				rz += 0.02 * sin(c * 0.9)
			"sonnecchia_seduto", "sonnecchia", "dorme":
				rz += 0.07 + 0.015 * sin(c * 0.6)
				sy = 0.97 + 0.01 * sin(c * 1.2)
			"parla", "litiga":
				y = 0.035 * absf(sin(c * 5.0))
				rz += 0.05 * sin(c * 3.0) * (1.6 if an == "litiga" else 1.0)
			"paura":
				rz += 0.03 * sin(ora * 38.0)
				sy = 0.94
			"no_dito":
				rz += 0.09 * sin(ora * 7.0)
			"mano_su":
				y = 0.12 * maxf(0.0, sin(minf(t, 0.6) / 0.6 * PI))
				sy = 1.05
			"trionfo":
				y = 0.18 * absf(sin(t * 4.5))
				sy = 1.04
			"cammina", "furtivo", "abbattuto", "corre":
				var f := 7.0 if an == "corre" else (3.0 if an == "abbattuto" else 4.5)
				y = (0.06 if an != "abbattuto" else 0.02) * absf(sin(t * f))
				rz += 0.05 * sin(t * f) + (0.12 if an == "abbattuto" else (0.08 if an == "furtivo" else 0.0))
				if an == "furtivo":
					sy = 0.93
			"ululato":
				sy = 1.0 + 0.08 * sin(minf(t, 1.6) / 1.6 * PI)
				rz += 0.04 * sin(ora * 25.0) * sin(minf(t, 1.6) / 1.6 * PI)
			"assalto", "balzo":
				y = 0.35 * sin(minf(t, 0.6) / 0.6 * PI)
				rz += -0.35 if bool(a["mat"].get_shader_parameter("specchio") > 0.5) else 0.35
			"muore", "atterrato":
				# cade di lato e resta a terra
				var k := clampf(t / 0.8, 0.0, 1.0)
				var lato := 1.0 if int(id) % 2 == 0 else -1.0
				rz = lato * (PI * 0.5) * (k * k)
				y = 0.0
			"alza", "siede":
				sy = 0.96
		# a testa bassa (si piega un po' in avanti) e, se scuote, ondeggia come a dire no
		var ch := float(a.get("chino", 0.0))
		if ch > 0.0 and not an in ["muore", "atterrato"]:
			var avanti := -1.0 if bool(a["mat"].get_shader_parameter("specchio") > 0.5) else 1.0
			rz += avanti * 0.07 * ch + float(a.get("scuoti", 0.0)) * 0.035 * sin(ora * 9.0)
			sy *= 1.0 - 0.03 * ch
		p.position.y = y
		p.rotation.z = -rz
		p.scale = Vector3(sx, sy, 1.0)
		var morto: bool = an in ["muore", "atterrato"]
		a["mat"].set_shader_parameter("tinta", Color(a["tinta"]) * (luce_c * (0.75 if morto else 1.0)))

# ------------------------------------------------------------------ animazioni adattate a ogni scheletro
## Meshy dà a ogni personaggio uno scheletro Mixamo con una posa di riposo un po' diversa (braccia più alte o più basse,
## schiena più o meno dritta): copiare le rotazioni del Villico così come sono li storcerebbe. Qui ogni rotazione viene
## riportata da un riposo all'altro conservando il movimento nello spazio:
##   L_t = A * (L_s * R_s^-1) * A^-1 * R_t,  con A = (riposo globale del padre, bersaglio)^-1 * (idem, sorgente)
func _riposi(sk: Skeleton3D) -> Dictionary:
	var out := {}
	for b in sk.get_bone_count():
		var par := sk.get_bone_parent(b)
		var gp := Quaternion.IDENTITY if par < 0 else sk.get_bone_global_rest(par).basis.get_rotation_quaternion()
		out[sk.get_bone_name(b)] = [sk.get_bone_rest(b).basis.get_rotation_quaternion(), gp]
	return out

func _libreria_per(modello: String, nodo: Node3D) -> AnimationLibrary:
	if _librerie.has(modello):
		return _librerie[modello]
	var sks := nodo.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty() or _src_rest.is_empty():
		return libreria
	var dst := _riposi(sks[0])
	var conv := {}
	var uguale := true
	for osso in dst:
		if not _src_rest.has(osso):
			continue
		var rs: Quaternion = _src_rest[osso][0]
		var gs: Quaternion = _src_rest[osso][1]
		var rt: Quaternion = dst[osso][0]
		var gt: Quaternion = dst[osso][1]
		var a := gt.inverse() * gs
		conv[osso] = [a, rs.inverse(), a.inverse(), rt]
		if rs.angle_to(rt) > 0.01 or gs.angle_to(gt) > 0.01:
			uguale = false
	if uguale:
		_librerie[modello] = libreria
		return libreria
	var lib := AnimationLibrary.new()
	for nome in libreria.get_animation_list():
		var an: Animation = libreria.get_animation(nome).duplicate(true)
		for t in an.get_track_count():
			if an.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var osso := str(an.track_get_path(t)).get_slice(":", 1)
			if not conv.has(osso):
				continue
			var c: Array = conv[osso]
			var A: Quaternion = c[0]
			var Rsi: Quaternion = c[1]
			var Ai: Quaternion = c[2]
			var Rt: Quaternion = c[3]
			for k in an.track_get_key_count(t):
				var q: Quaternion = an.track_get_key_value(t, k)
				an.track_set_key_value(t, k, (A * (q * Rsi) * Ai * Rt).normalized())
		lib.add_animation(nome, an)
	_librerie[modello] = lib
	return lib

# ------------------------------------------------------------------ il braccio che indica o si alza, la testa china
## Assi del corpo nello spazio dello scheletro (dalla posa di riposo): su, verso la sua sinistra, davanti
static func assi_corpo(sk: Skeleton3D) -> Array:
	var su := Vector3.UP
	var sx := Vector3.RIGHT
	var h := sk.find_bone("mixamorig_Hips")
	var t := sk.find_bone("mixamorig_Head")
	var l := sk.find_bone("mixamorig_LeftArm")
	var r := sk.find_bone("mixamorig_RightArm")
	if h >= 0 and t >= 0:
		su = (sk.get_bone_global_rest(t).origin - sk.get_bone_global_rest(h).origin).normalized()
	if l >= 0 and r >= 0:
		sx = sk.get_bone_global_rest(l).origin - sk.get_bone_global_rest(r).origin
		sx = (sx - su * sx.dot(su)).normalized()
	return [su, sx, sx.cross(su).normalized()]

## gira un osso (in coordinate dello scheletro) della rotazione minima che porta il suo asse verso un punto
static func _verso(sk: Skeleton3D, b: int, t: Vector3) -> void:
	var par := sk.get_bone_parent(b)
	var g := sk.get_bone_global_pose(b)
	var asse := g.basis.y.normalized()
	var d := (t - g.origin).normalized()
	if asse.dot(d) > 0.9999:
		return
	var nuova := Basis(Quaternion(asse, d)) * g.basis
	var pg := sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
	sk.set_bone_pose_rotation(b, (pg.inverse() * nuova).get_rotation_quaternion())

## Braccio destro dritto verso un punto (indicare qualcuno, alzare la mano) e il sinistro disteso lungo il fianco:
## la rotazione è la più piccola possibile a partire dalla posa dell'animazione, quindi niente gomiti storti.
class Punta extends SkeletonModifier3D:
	var bersaglio := Vector3.ZERO      # in coordinate globali
	var alza := false                  # true: mano alzata ben in alto, appena inclinata verso il bersaglio
	var ossa := ["mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand"]
	var sinistro := ["mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand"]
	var _assi := []
	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		if _assi.is_empty():
			_assi = Piazza3D.assi_corpo(sk)
		var t := sk.global_transform.affine_inverse() * bersaglio
		if alza:
			var sd := sk.find_bone(ossa[0])
			if sd >= 0:
				var spd := sk.get_bone_global_pose(sd).origin
				var verso := t - spd
				verso -= _assi[0] * verso.dot(_assi[0])
				verso = verso.normalized() if verso.length() > 0.01 else _assi[2]
				# mano alzata «da voto»: il braccio sale di lato a 45 gradi, l'avambraccio va dritto in su
				# (un braccio tutto verticale tira su maniche e mantelli in modo innaturale)
				var t1: Vector3 = spd + _assi[0] * 0.55 - _assi[1] * 0.45 + verso * 0.25
				Piazza3D._verso(sk, sd, t1)
				for nome in [ossa[1], ossa[2]]:
					var b := sk.find_bone(nome)
					if b >= 0:
						var o := sk.get_bone_global_pose(b).origin
						Piazza3D._verso(sk, b, o + _assi[0] * 1.0 + verso * 0.08)
		else:
			for nome in ossa:
				var b := sk.find_bone(nome)
				if b >= 0:
					Piazza3D._verso(sk, b, t)
		# l'altro braccio giù, appena staccato dal fianco
		var sp := sk.find_bone(sinistro[0])
		if sp < 0:
			return
		var spalla := sk.get_bone_global_pose(sp).origin
		var giu: Vector3 = spalla - _assi[0] * 1.2 + _assi[1] * 0.14 + _assi[2] * 0.03
		for nome in sinistro:
			var b := sk.find_bone(nome)
			if b >= 0:
				Piazza3D._verso(sk, b, giu)

## La testa: china in avanti (chino, in radianti) e, se scuoti > 0, che fa «no» girandosi a destra e a sinistra
class Testa extends SkeletonModifier3D:
	var chino := 0.0
	var scuoti := 0.0
	var _t := 0.0
	var _assi := []
	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		if sk == null or (chino < 0.001 and scuoti < 0.001):
			return
		if _assi.is_empty():
			_assi = Piazza3D.assi_corpo(sk)
		_t += delta
		var su: Vector3 = _assi[0]
		var avanti: Vector3 = _assi[2]
		var perno := su.cross(avanti).normalized()   # girando attorno a questo asse la testa va verso il davanti
		var giri := [["mixamorig_Neck", Quaternion(perno, chino * 0.45)],
			["mixamorig_Head", Quaternion(perno, chino * 0.55) * Quaternion(su, scuoti * sin(_t * 7.0))]]
		for x in giri:
			var b := sk.find_bone(x[0])
			if b < 0:
				continue
			var par := sk.get_bone_parent(b)
			var g := sk.get_bone_global_pose(b)
			var nuova := Basis(x[1]) * g.basis
			var pg := sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
			sk.set_bone_pose_rotation(b, (pg.inverse() * nuova).get_rotation_quaternion())
