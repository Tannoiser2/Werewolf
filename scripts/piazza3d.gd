class_name Piazza3D
extends Node3D
## La piazza del villaggio in 3D: fondale dipinto dietro, personaggi Meshy animati davanti.
## Per ora è la prova (Villico e Lupo Mannaro): si apre con ?piazza3d nell'indirizzo.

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
	"luna_rossa": [Color(1.0, 0.35, 0.3), 0.7, Color(0.5, 0.15, 0.15), 0.45],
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
	var anims: Node = load("res://assets/3d/animazioni.glb").instantiate()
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
	imposta_fondale("notte", 0.0)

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
	var tex: Texture2D = load("res://assets/fondali/%s.webp" % nome)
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

## un personaggio in piazza: modello = nome del file in assets/3d (villico, lupo, ...)
func aggiungi(id: String, modello: String, pos: Vector3, guarda := Vector3(0, 0, 4)) -> void:
	var n: Node3D = load("res://assets/3d/%s.glb" % modello).instantiate()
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

# ------------------------------------------------------------------ prova: una notte e un giorno raccontati dai personaggi
func prova() -> void:
	aggiungi("anna", "villico", Vector3(-1.6, 0, 0.3))
	aggiungi("bruno", "villico", Vector3(-0.4, 0, -0.6))
	aggiungi("carlo", "villico", Vector3(1.6, 0, 0.3))
	aggiungi("lupo", "lupo", Vector3(0.6, 0, 1.3))
	while true:
		imposta_fondale("notte", 1.5)
		for id in attori:
			fai(id, "sonnecchia", 0.8)
		await get_tree().create_timer(2.5).timeout
		imposta_fondale("luna_rossa", 1.2)
		fai("lupo", "fermo", 0.6)
		await get_tree().create_timer(0.8).timeout
		await cammina("lupo", pos("carlo") + Vector3(-0.9, 0, 0.6), "furtivo", 0.7)
		await guarda("lupo", pos("carlo"))
		await fai_e_aspetta("lupo", "ululato")
		fai("lupo", "balzo")
		await get_tree().create_timer(0.35).timeout
		await fai_e_aspetta("carlo", "muore")
		await cammina("lupo", Vector3(0.6, 0, 1.3), "furtivo", 0.9)
		await guarda("lupo", Vector3(0, 0, 4))
		fai("lupo", "sonnecchia", 0.8)
		imposta_fondale("alba", 2.0)
		await get_tree().create_timer(2.0).timeout
		imposta_fondale("giorno", 1.5)
		for id in ["anna", "bruno", "lupo"]:
			fai(id, "fermo", 0.8)
		await get_tree().create_timer(1.2).timeout
		fai("anna", "paura")
		fai("bruno", "fermo")
		fai("lupo", "fermo")
		await get_tree().create_timer(2.0).timeout
		await guarda("anna", pos("lupo"))
		fai("anna", "litiga")
		await guarda("lupo", pos("anna"))
		fai("lupo", "no_dito")
		fai("bruno", "parla")
		await get_tree().create_timer(4.0).timeout
		imposta_fondale("tramonto", 1.5)
		await guarda("anna", Vector3(0, 0, 4))
		await guarda("bruno", Vector3(0, 0, 4))
		fai("anna", "mano_su")
		await get_tree().create_timer(0.4).timeout
		fai("bruno", "mano_su")
		await get_tree().create_timer(2.0).timeout
		await fai_e_aspetta("lupo", "muore")
		await get_tree().create_timer(2.0).timeout
		# di nuovo in piedi per ricominciare
		for id in attori:
			fai(id, "fermo", 0.0)
		attori["lupo"]["nodo"].position = Vector3(0.6, 0, 1.3)
		for id in attori:
			_guarda(attori[id]["nodo"], Vector3(0, 0, 4))
