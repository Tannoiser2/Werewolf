class_name Vista
extends Control
## Tutto quello che si vede sulla TV: sala d'attesa con QR code e il villaggio con le carte dei giocatori.
## Lo sfondo è un villaggio disegnato che cambia colore con la fase (notte, alba, giorno, voto, fine);
## sopra, le carte dei giocatori attorno al bordo, il racconto del Narratore e le carte del centro.

const GIALLO := Color("f6c344")
const GIALLO_SCURO := Color("8a6d2a")
const ROSSO := Color("e0453a")
const TEAL := Color("4fc3c7")
const BIANCO := Color("fff6e6")
const TENUE := Color("a8b3c7")
const FONDO := Color(0.04, 0.06, 0.12, 0.88)
const F_TITOLO := "LilitaOne"
const F_TESTO := "Nunito"
const F_NOME := "NunitoBlack"
const RAPPORTO := 526.0 / 379.0

const SEZIONI_AIUTO := [["tutorial", "TUTORIAL"], ["regole", "REGOLE"], ["ruoli", "RUOLI"], ["notte", "LA NOTTE"], ["artefatti", "ARTEFATTI"]]

var main
var _font := {}
var _img := {}
var _qr_testo := ""
var _qr_tex: Texture2D = null
var sfondo: Sfondo
var strato: Control
var lampo_rect: ColorRect
var _aiuto_dati := {}
var alto: CanvasLayer          # sopra i nomi dei personaggi in piazza: narrazione, comandi, dichiarazioni
var _alto_c: Control
var _pan_ann: Control = null
var _ann_id := ""
var _ann_chiude := false

func _ready() -> void:
	sfondo = Sfondo.new()
	add_child(sfondo)
	sfondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato = Control.new()
	strato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strato)
	alto = CanvasLayer.new()
	alto.layer = 5
	add_child(alto)
	_alto_c = Control.new()
	_alto_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alto_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alto.add_child(_alto_c)
	strato.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(ridisegna)

func fase_sfondo(f: String) -> void:
	sfondo.vai(f)

func font(n: String) -> Font:
	if not _font.has(n):
		_font[n] = load("res://assets/font/%s.ttf" % n)
	return _font[n]

func carta_img(a: String) -> Texture2D:
	var k := "c_" + a
	if not _img.has(k):
		var p := "res://assets/carte/%s.webp" % a
		_img[k] = load(p) if ResourceLoader.exists(p) else load("res://assets/carte/_retro.webp")
	return _img[k]

func artefatto_img(a: String) -> Texture2D:
	var k := "a_" + a
	if not _img.has(k):
		var p := "res://assets/artefatti/%s.webp" % a
		_img[k] = load(p) if ResourceLoader.exists(p) else load("res://assets/artefatti/_forziere.webp")
	return _img[k]

## carta con bordo arrotondato: a = immagine (ruolo, "_retro"), larghezza w
func carta(a: String, w: float, bordo := Color(0, 0, 0, 0.0), spess := 0) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.03, 0.06, 1)
	st.border_color = bordo
	st.set_border_width_all(spess)
	st.set_corner_radius_all(int(w * 0.07))
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 8
	st.content_margin_left = spess
	st.content_margin_right = spess
	st.content_margin_top = spess
	st.content_margin_bottom = spess
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := figura(carta_img(a), w - spess * 2, (w - spess * 2) * RAPPORTO)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.add_child(t)
	p.clip_contents = true
	return p

## bianco e nero sfumato, per i morti
var _mat_morto: ShaderMaterial = null
func mat_morto() -> ShaderMaterial:
	if _mat_morto == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(vec3(g * 0.7 + 0.08), c.a * 0.85);
}"""
		_mat_morto = ShaderMaterial.new()
		_mat_morto.shader = sh
	return _mat_morto

# ------------------------------------------------------------------ mattoni
func testo(t: String, dim: int, col: Color, f: String, larg := 0.0, allinea := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font(f))
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = allinea
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if larg > 0.0:
		# testo su più righe solo dentro una larghezza minima garantita (mai lettere in colonna)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = larg
	return l

func stile(col: Color, bordo: Color, spess := 2, raggio := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = bordo
	s.set_border_width_all(spess)
	s.set_corner_radius_all(raggio)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 8
	return s

func pannello(col := FONDO, bordo := GIALLO_SCURO, spess := 2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", stile(col, bordo, spess))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func bottone(t: String, dim: int, azione: Callable, acceso := true, larg := 0.0, colore := Color(0.62, 0.16, 0.12)) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", font(F_TITOLO))
	b.add_theme_font_size_override("font_size", dim)
	b.add_theme_color_override("font_color", BIANCO)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", TENUE.darkened(0.4))
	b.add_theme_stylebox_override("normal", stile(colore, GIALLO, 3, 14))
	b.add_theme_stylebox_override("hover", stile(colore.lightened(0.15), Color.WHITE, 3, 14))
	b.add_theme_stylebox_override("pressed", stile(colore.lightened(0.25), Color.WHITE, 3, 14))
	b.add_theme_stylebox_override("disabled", stile(Color(0.1, 0.1, 0.14, 0.85), TENUE.darkened(0.5), 2, 14))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.disabled = not acceso
	b.custom_minimum_size = Vector2(larg if larg > 0.0 else dim * 5.0, dim * 2.0)
	b.pressed.connect(azione)
	return b

func figura(tex: Texture2D, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(w, h)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func scatola(verticale: bool, spazio := 12) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if verticale else HBoxContainer.new()
	b.add_theme_constant_override("separation", spazio)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func metti(c: Control, pos: Vector2, dim := Vector2.ZERO) -> Control:
	strato.add_child(c)
	c.position = pos
	if dim != Vector2.ZERO:
		c.size = dim
	return c

func ridisegna() -> void:
	if strato == null:
		return
	for c in strato.get_children():
		strato.remove_child(c)
		c.queue_free()
	if _alto_c != null:
		for c in _alto_c.get_children():
			_alto_c.remove_child(c)
			c.queue_free()
	_pan_ann = null
	var tre_d: bool = main.vista_3d() and main.aiuto.is_empty()
	sfondo.visible = not tre_d
	mouse_filter = Control.MOUSE_FILTER_IGNORE if tre_d else Control.MOUSE_FILTER_STOP
	if not main.aiuto.is_empty():
		_aiuto()
	elif main.schermo == "sala":
		_sala()
	else:
		_tavolo()

# ------------------------------------------------------------------ QR
func _qr() -> Texture2D:
	var url: String = main.rete.url
	if url == "":
		return null
	if url == _qr_testo and _qr_tex != null:
		return _qr_tex
	var s: String = main.rete.qr(url)
	var n := int(round(sqrt(float(s.length()))))
	if n < 10:
		return null
	var q := 4
	var im := Image.create(n + q * 2, n + q * 2, false, Image.FORMAT_RGB8)
	im.fill(BIANCO)
	for y in n:
		for x in n:
			if s[y * n + x] == "1":
				im.set_pixel(x + q, y + q, Color("101425"))
	im.resize((n + q * 2) * 8, (n + q * 2) * 8, Image.INTERPOLATE_NEAREST)
	_qr_testo = url
	_qr_tex = ImageTexture.create_from_image(im)
	return _qr_tex

# ------------------------------------------------------------------ sala d'attesa
func _sala() -> void:
	var W := size.x
	var H := size.y
	sfondo.vai("sala")
	var tit := scatola(true, 0)
	var titoli := {"notte": ["LUPI MANNARI PER UNA NOTTE", "One Night Ultimate Werewolf + Daybreak: una notte, un giorno, un voto."],
		"ultimate": ["LUPI MANNARI", "Ultimate Werewolf: notti e giorni finché un branco non resta solo."],
		"lupus": ["LUPUS IN TABULA", "Il classico italiano dei Lupi Mannari: notti, sospetti e ballottaggi."]}
	var tk: String = main.opz["regole"] if main.classico() else "notte"
	tit.add_child(testo(titoli[tk][0], 66, GIALLO, F_TITOLO, 0, HORIZONTAL_ALIGNMENT_CENTER))
	tit.add_child(testo(titoli[tk][1], 26, BIANCO, F_TESTO, 0, HORIZONTAL_ALIGNMENT_CENTER))
	metti(tit, Vector2(0, 14), Vector2(W, 120))
	var alto := 146.0
	var basso := H * 0.565
	# ---------------- QR
	var pq := pannello()
	var cq := scatola(true, 8)
	cq.add_child(testo("Entra dal telefono", 32, GIALLO, F_TITOLO, 0, HORIZONTAL_ALIGNMENT_CENTER))
	var lato := minf(300.0, basso - alto - 170.0)
	var qr := _qr()
	if qr != null:
		cq.add_child(figura(qr, lato, lato))
	else:
		cq.add_child(testo(main.errore if main.errore != "" else "Collegamento in corso...", 24, TENUE, F_TESTO, lato, HORIZONTAL_ALIGNMENT_CENTER))
	cq.add_child(testo("Codice: " + (main.rete.codice if main.rete.codice != "" else "...."), 40, BIANCO, F_TITOLO, 0, HORIZONTAL_ALIGNMENT_CENTER))
	pq.add_child(cq)
	metti(pq, Vector2(40, alto), Vector2(lato + 60, 0))
	# ---------------- giocatori
	var x0 := lato + 130.0
	var wg := W - x0 - 600.0
	var pg := pannello()
	var cg := scatola(true, 10)
	var gl: Array = main.giocatori_sala()
	cg.add_child(testo("Giocatori: %d   (da %d a %d)" % [gl.size(), main.min_posti(), main.max_posti()], 34, GIALLO, F_TITOLO, 0, HORIZONTAL_ALIGNMENT_CENTER))
	var griglia := GridContainer.new()
	griglia.columns = 2 if wg < 620 else 3
	griglia.add_theme_constant_override("h_separation", 14)
	griglia.add_theme_constant_override("v_separation", 8)
	for g in gl:
		var r := scatola(false, 8)
		var fs: Texture2D = null if g["bot"] else main.foto_posto(int(g["slot"]))
		r.add_child(_tondo(fs, str(g["nome"]), 46))
		var pt := int(main.punti.get(g["nome"], 0))
		r.add_child(testo(str(g["nome"]) + (" (%d)" % pt if pt > 0 else ""), 24, TENUE if g["bot"] else BIANCO, F_NOME, 0))
		r.custom_minimum_size.x = (wg - 60) / griglia.columns - 14
		griglia.add_child(r)
	cg.add_child(griglia)
	if gl.size() > main.posti.size():
		cg.add_child(testo("In grigio i giocatori finti. Tra parentesi le partite vinte stasera.", 19, TENUE, F_TESTO, 0, HORIZONTAL_ALIGNMENT_CENTER))
	elif gl.size() < main.min_posti():
		cg.add_child(testo("Servono almeno %d giocatori: aggiungi giocatori finti se siete in pochi." % main.min_posti(), 21, TENUE, F_TESTO, wg - 60, HORIZONTAL_ALIGNMENT_CENTER))
	pg.add_child(cg)
	metti(pg, Vector2(x0, alto), Vector2(wg, 0))
	# ---------------- opzioni
	var po := pannello()
	var co := scatola(true, 7)
	var o: Dictionary = main.opz
	# il gioco: una notte sola, oppure il classico a più notti con uno dei due regolamenti
	var modo := "notte" if o["modo"] == "notte" else str(o["regole"])
	var rg := scatola(false, 8)
	for x in [["lupus", "LUPUS IN TABULA"], ["ultimate", "ULTIMATE"], ["notte", "UNA NOTTE"]]:
		var mm: String = x[0]
		rg.add_child(bottone(x[1], 16, func(): main.cambia_modo(mm), true, 162 if mm != "lupus" else 164,
			Color(0.62, 0.16, 0.12) if modo == mm else Color(0.16, 0.2, 0.32)))
	co.add_child(rg)
	var spiega := {"notte": "Una notte sola, carte che si scambiano, un solo voto.", "ultimate": "Classico a più notti: accuse e voto a maggioranza.", "lupus": "Classico a più notti: sospettati e ballottaggio."}
	co.add_child(testo(spiega[modo], 18, TENUE, F_TESTO, 504, HORIZONTAL_ALIGNMENT_CENTER))
	var rm := GridContainer.new()
	rm.columns = 2
	rm.add_theme_constant_override("h_separation", 8)
	rm.add_theme_constant_override("v_separation", 8)
	var mazzi := [["classico", "CLASSICO"], ["daybreak", "DAYBREAK"], ["misto", "MISTO A SORPRESA"], ["scelto", "SCELTO DA VOI"]]
	if modo != "notte":
		mazzi = [["auto", "MAZZO CONSIGLIATO"], ["scelto", "SCELTO DA VOI"]]
	for x in mazzi:
		var tt: String = x[0]
		var b := bottone(x[1], 17, func(): main.cambia_mazzo(tt), true, 248,
			Color(0.75, 0.5, 0.08) if o["mazzo"] == tt else Color(0.16, 0.2, 0.32))
		rm.add_child(b)
	co.add_child(rm)
	co.add_child(_riga_piu_meno("Giocatori finti: %d" % int(o["finti"]), func(): main.cambia_finti(-1), func(): main.cambia_finti(1)))
	co.add_child(_riga_piu_meno("Discussione: %d minuti" % int(o["durata"]), func(): main.cambia_durata(-1), func(): main.cambia_durata(1)))
	var rv := scatola(false, 8)
	rv.add_child(bottone("VOCE: " + ("SÌ" if o["voce"] else "NO"), 17, func(): _voce_locale(), true, 248, Color(0.16, 0.2, 0.32)))
	rv.add_child(bottone("TUTORIAL E REGOLE", 17, func(): main.apri_aiuto("tutorial", 0), true, 248, Color(0.16, 0.2, 0.32)))
	co.add_child(rv)
	var pz := "NO" if not o.get("tre_d", false) else ("2D, FIGURE DIPINTE" if o.get("piatto", false) else "3D")
	co.add_child(bottone("PIAZZA ANIMATA: " + pz, 17, main.cicla_piazza, true, 504, Color(0.42, 0.2, 0.5) if o.get("tre_d", false) else Color(0.16, 0.2, 0.32)))
	co.add_child(bottone("INIZIA LA PARTITA", 26, main.inizia, main.puo_iniziare(), 504, Color(0.15, 0.5, 0.25)))
	po.add_child(co)
	metti(po, Vector2(W - 580, alto), Vector2(544, 0))
	# ---------------- carte del mazzo: si toccano per sceglierle
	var n := maxi(gl.size(), main.min_posti())
	var scelte: Array = main.mazzo_attuale()
	var serve := n + (0 if main.classico() else 3)
	var y := basso + 10.0
	var info := ""
	if o["mazzo"] == "misto":
		info = "Mazzo misto: %d carte a sorpresa (almeno due Lupi). Tocca una carta per scegliere tu il mazzo." % serve
	elif main.classico():
		info = "Carte in gioco: %d su %d (una per giocatore). Tocca una carta per aggiungerla o toglierla, più volte per averne di più." % [scelte.size(), serve]
	else:
		info = "Carte in gioco: %d su %d (una per giocatore e 3 al centro)%s. Tocca una carta per aggiungerla o toglierla." % [scelte.size(), serve, ", più il Lupo in più del Lupo Alfa" if "alpha_wolf" in scelte else ""]
	var col_info := BIANCO if (o["mazzo"] == "misto" or scelte.size() == serve) else ROSSO.lightened(0.3)
	metti(testo(info, 23, col_info, F_TESTO, W - 80, HORIZONTAL_ALIGNMENT_CENTER), Vector2(40, y), Vector2(W - 80, 34))
	var ruoli: Array = Dati.ruoli() if not main.classico() else Classico.dati()[o["regole"]]["ruoli"]
	var per_riga := 13
	var cw := minf((W - 80) / per_riga - 10, (H - y - 70) / 2.0 / RAPPORTO - 8)
	for k in ruoli.size():
		var r: Dictionary = ruoli[k]
		var id: String = r["id"]
		var cnt: int = scelte.count(id)
		var xx := 40 + (k % per_riga) * (W - 80) / per_riga + ((W - 80) / per_riga - cw) * 0.5
		var yy := y + 44 + (k / per_riga) * (cw * RAPPORTO + 12)
		var b := Button.new()
		b.flat = true
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var c := carta(id, cw, GIALLO if cnt > 0 else Color(0, 0, 0, 0), 4 if cnt > 0 else 0)
		if cnt == 0:
			c.modulate = Color(0.45, 0.45, 0.5)
		b.add_child(c)
		var idd := id
		b.pressed.connect(func(): main.tocca_ruolo(idd))
		metti(b, Vector2(xx, yy), Vector2(cw, cw * RAPPORTO))
		c.size = Vector2(cw, cw * RAPPORTO)
		if cnt > 1:
			var bad := _bollino("x%d" % cnt, 30)
			metti(bad, Vector2(xx + cw - 40, yy - 8))

func _voce_locale() -> void:
	main.opz["voce"] = not main.opz["voce"]
	main._pubblica_sala()

func _bollino(t: String, dim: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := stile(ROSSO, BIANCO, 2, 20)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(testo(t, dim, BIANCO, F_TITOLO))
	return p

var _menu_t := -10000
## torna alla sala durante la partita: serve un secondo tocco entro 3 secondi, per non perdere la partita per sbaglio
func _bottone_menu(dim: int, larg: float) -> Control:
	var sicuro := Time.get_ticks_msec() - _menu_t < 3000
	return bottone("SICURO?" if sicuro else "MENU", dim, func():
		if Time.get_ticks_msec() - _menu_t < 3000:
			_menu_t = -10000
			main.torna_al_menu()
		else:
			_menu_t = Time.get_ticks_msec()
			ridisegna()
			get_tree().create_timer(3.1).timeout.connect(ridisegna), true, larg, Color(0.55, 0.14, 0.12) if sicuro else Color(0.16, 0.2, 0.32))

## la carta di un giocatore: i Villici in piazza sono di cinque tipi, e la carta mostra il suo
func arte_giocatore(_m, i: int, a: String) -> String:
	if not a in ["villager", "lt_villico"]:
		return a
	if main.opz.get("tre_d", false) and main.opz.get("piatto", false):
		return a
	var v: String = Piazza3D.VILLICI[(i * 3 + 1) % Piazza3D.VILLICI.size()]
	if v == "villager":
		return a
	return a + "_" + v.substr(9)

## sulla carta: il ruolo che il giocatore dice di avere (non è detto che sia vero)
func _bollino_dice(pw: float, ph: float) -> PanelContainer:
	var p := PanelContainer.new()
	var s := stile(Color(0.55, 0.4, 0.05, 0.95), BIANCO, 2, 20)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(testo("DICE", int(clampf(pw * 0.14, 14, 24)), BIANCO, F_TITOLO))
	p.position = Vector2(pw * 0.42, ph * 0.83)
	return p

func _riga_piu_meno(t: String, meno: Callable, piu: Callable) -> HBoxContainer:
	var r := scatola(false, 10)
	r.add_child(bottone("-", 20, meno, true, 64, Color(0.16, 0.2, 0.32)))
	var l := testo(t, 22, BIANCO, F_TESTO, 0, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 340
	r.add_child(l)
	r.add_child(bottone("+", 20, piu, true, 64, Color(0.16, 0.2, 0.32)))
	return r

## selfie (o iniziale) in un cerchio
func _tondo(tex: Texture2D, nome: String, d: float, morto := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pan := Panel.new()
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(0.12, 0.16, 0.28)
	sc.border_color = GIALLO if not morto else Color(0.45, 0.45, 0.5)
	sc.set_border_width_all(3)
	sc.set_corner_radius_all(int(d * 0.5 + 4))
	sc.shadow_color = Color(0, 0, 0, 0.7)
	sc.shadow_size = 6
	pan.add_theme_stylebox_override("panel", sc)
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(pan)
	pan.position = Vector2(-3, -3)
	pan.size = Vector2(d + 6, d + 6)
	if tex != null:
		# l'immagine resta dentro il cerchio: un disco che ritaglia ciò che contiene
		var disco := Panel.new()
		var sd := StyleBoxFlat.new()
		sd.bg_color = Color(0.12, 0.16, 0.28)
		sd.set_corner_radius_all(int(d * 0.5 + 2))
		sd.anti_aliasing = true
		disco.add_theme_stylebox_override("panel", sd)
		disco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		disco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disco.size = Vector2(d, d)
		c.add_child(disco)
		var f := figura(tex, d, d)
		f.size = Vector2(d, d)
		if morto:
			f.material = mat_morto()
		disco.add_child(f)
	else:
		var ini := testo(nome.substr(0, 1).to_upper(), int(d * 0.55), BIANCO, F_TITOLO, 0, HORIZONTAL_ALIGNMENT_CENTER)
		ini.size = Vector2(d, d)
		c.add_child(ini)
	return c

# ------------------------------------------------------------------ il villaggio
func _tavolo() -> void:
	if main.vista_3d():
		_tavolo_3d()
		return
	if main.motore is Classico:
		_tavolo_classico()
		return
	var m: Motore = main.motore
	if m == null:
		return
	var S: Dictionary = m.S
	var W := size.x
	var H := size.y
	var fine: bool = S["fase"] == "fine"
	var n: int = S["n"]
	var destra := clampf(W * 0.24, 400.0, 470.0)
	# giocatori attorno al bordo, in senso orario: riga in alto, colonna a destra, riga in basso, colonna a sinistra
	var lati := 0 if n <= 4 else (1 if n <= 8 else 2)
	var sopra := int(ceil((n - 2 * lati) / 2.0))
	var sotto := n - 2 * lati - sopra
	var area := Rect2(16, 16, W - destra - 26, H - 26)
	var pw := 170.0
	pw = minf(pw, (area.size.x / maxi(sopra, 1) - 16.0) / (2.35 + 0.25))
	pw = minf(pw, (area.size.y - (lati + 1) * 10.0) / ((lati + 2) * (RAPPORTO + 0.25)))
	var ph := pw * RAPPORTO
	var tw := pw * 2.35
	var r := pw * 0.25
	var dentro := Rect2(area.position + Vector2(r, 0), area.size - Vector2(r, r))
	var pos := []
	for k in sopra:
		pos.append(Vector2(dentro.position.x + (k + 0.5) * dentro.size.x / sopra - tw * 0.5, dentro.position.y))
	var ylibero := dentro.size.y - 2.0 * ph - r
	var ycol := dentro.position.y + ph + r
	for k in lati:
		pos.append(Vector2(dentro.end.x - tw, ycol + (k + 0.5) * ylibero / lati - ph * 0.5))
	for k in sotto:
		pos.append(Vector2(dentro.position.x + (sotto - k - 0.5) * dentro.size.x / sotto - tw * 0.5, dentro.end.y - ph))
	for k in lati:
		pos.append(Vector2(dentro.position.x, ycol + (lati - k - 0.5) * ylibero / lati - ph * 0.5))
	for i in n:
		pos[i].x = clampf(pos[i].x, dentro.position.x, dentro.end.x - tw)
		_posto(m, i, pos[i], pw, fine)
	# centro: racconto, carte del centro, comandi del giorno
	var cx := dentro.position.x + dentro.size.x * 0.5
	var cy := dentro.position.y + dentro.size.y * 0.5
	var wc := minf(dentro.size.x - (2.0 * tw + 2.0 * r + 40.0 if lati > 0 else 80.0), 760.0)
	var hc := dentro.size.y - 2.0 * ph - 2.0 * r - 30.0
	_centro(m, Vector2(cx, cy), maxf(wc, 360.0), maxf(hc, 260.0))
	_colonna(m, W - destra + 4, 16, destra - 20, H - 32)
	if not main.annuncio.is_empty():
		_annuncio(m, Vector2(cx, cy))

func _posto(m: Motore, i: int, pos: Vector2, pw: float, fine: bool) -> void:
	var S: Dictionary = m.S
	var g: Dictionary = S["g"][i]
	var ph := pw * RAPPORTO
	var tw := pw * 2.35
	var morto: bool = fine and i in S["morti"]
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	metti(c, pos, Vector2(tw, ph))
	# cornice: chi vince a fine partita, chi sta ancora scegliendo di notte non si mostra (sarebbe un indizio)
	var col_c := Color(0, 0, 0, 0)
	if fine:
		col_c = GIALLO if i in S["esito"].get("vincitori", []) else Color(0.35, 0.35, 0.4)
	# la carta: coperta, scoperta dal Rivelatore, o a fine partita quella finale
	var a := "_retro"
	var dice := false
	if fine or i in S["scoperte"]:
		a = m.carta(i)["a"]
	elif S["dich"].has(str(i)) and str(S["dich"][str(i)].get("r", "")) != "":
		# la carta del ruolo che ha dichiarato
		a = str(S["dich"][str(i)]["r"])
		dice = true
	a = arte_giocatore(m, i, a)
	var bordo_c := col_c if fine else (TEAL if i in S["scoperte"] else (GIALLO if dice else Color(0, 0, 0, 0)))
	var cr := carta(a, pw, bordo_c, 4 if (fine or i in S["scoperte"]) else (3 if dice else 0))
	cr.size = Vector2(pw, ph)
	if morto:
		cr.get_child(0).material = mat_morto()
	c.add_child(cr)
	if dice:
		c.add_child(_bollino_dice(pw, ph))
	if i in S["scudi"]:
		var sc := figura(load("res://assets/carte/_scudo.webp"), pw * 0.42, pw * 0.42)
		sc.size = Vector2(pw * 0.42, pw * 0.42)
		sc.position = Vector2(pw * 0.55, ph - pw * 0.47)
		c.add_child(sc)
	if S["artefatti"].has(str(i)):
		var at := figura(artefatto_img(str(S["artefatti"][str(i)]) if fine else "_forziere"), pw * 0.4, pw * 0.4)
		at.size = Vector2(pw * 0.4, pw * 0.4)
		at.position = Vector2(pw * 0.56, ph * 0.36)
		c.add_child(at)
	if fine and morto:
		var mm := _bollino("MORTO", int(pw * 0.17))
		c.add_child(mm)
		mm.position = Vector2(pw * 0.12, ph * 0.42)
	# riquadro accanto: nome, ciò che ha dichiarato
	var pq := PanelContainer.new()
	var sq := stile(Color(0.04, 0.06, 0.12, 0.9), GIALLO_SCURO if not morto else Color(0.3, 0.3, 0.35), 2, 12)
	sq.content_margin_left = 8
	sq.content_margin_right = 8
	sq.content_margin_top = 6
	sq.content_margin_bottom = 6
	pq.add_theme_stylebox_override("panel", sq)
	pq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pq.clip_contents = true
	var lw := tw - pw - 8.0 - 16.0
	var vb := scatola(true, 2)
	var fn := int(clampf(pw * 0.17, 18, 28))
	vb.add_child(testo(str(g["n"]), fn, BIANCO if not morto else TENUE, F_NOME, lw))
	var fs := int(clampf(pw * 0.115, 14, 20))
	if fine:
		var col := GIALLO if i in S["esito"]["vincitori"] else TENUE
		vb.add_child(testo(("HA VINTO" if i in S["esito"]["vincitori"] else "ha perso"), int(clampf(pw * 0.14, 16, 24)), col, F_TITOLO, lw))
		var iniz: String = Dati.nome(g["iniz"]["r"])
		var fin := Dati.nome(m.ruolo_finale(i))
		vb.add_child(testo(("Era %s" % fin) if iniz == fin else ("Era %s, ora %s" % [iniz, fin]), fs, BIANCO, F_TESTO, lw))
		var conta := m.conta_voti()
		var voto := int(S["voti"].get(str(i), -1))
		vb.add_child(testo("Voti presi: %d%s" % [int(conta.get(i, 0)), (" - ha votato %s" % m.nome(voto)) if voto >= 0 else ""], fs, TENUE, F_TESTO, lw))
	elif S["dich"].has(str(i)):
		var d: Dictionary = S["dich"][str(i)]
		if str(d.get("r", "")) != "":
			vb.add_child(testo("Dice: " + Dati.nome(str(d["r"])), int(clampf(pw * 0.14, 16, 24)), GIALLO, F_TITOLO, lw))
		var righe := []
		for x in d.get("info", []):
			righe.append(m.frase_info(x).replace("«", "").replace("»", ""))
		if righe.size() > 0:
			var l := testo("\n".join(righe), fs, BIANCO, F_TESTO, lw)
			l.max_lines_visible = int((ph - 70) / (fs * 1.35))
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			vb.add_child(l)
	else:
		vb.add_child(testo("Non ha ancora detto chi è", fs, TENUE, F_TESTO, lw))
	if S["fase"] == "voto":
		var ha := not m.domande.has(i)
		vb.add_child(testo("Ha votato" if ha else "Sta votando...", int(clampf(pw * 0.13, 16, 22)), Color("7fe08a") if ha else GIALLO, F_TITOLO, lw))
	pq.add_child(vb)
	c.add_child(pq)
	pq.position = Vector2(pw + 8, 0)
	pq.size = Vector2(tw - pw - 8, ph)
	# selfie (o iniziale) in un cerchio centrato sull'angolo in basso a sinistra della carta (in alto c'è il nome)
	var rr := pw * 0.25
	var t := _tondo(main.foto_di(i), str(g["n"]), rr * 2.0, morto)
	t.position = Vector2(-rr, ph - rr)
	c.add_child(t)

func _centro(m: Motore, centro: Vector2, w: float, h: float) -> void:
	var S: Dictionary = m.S
	var nar: Dictionary = main.narrazione
	var f: String = S["fase"]
	var p := pannello(Color(0.04, 0.06, 0.12, 0.86), GIALLO_SCURO, 2)
	var c := scatola(true, 10)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var tit := str(nar.get("titolo", ""))
	if f == "notte" and str(S["passo"]) != "":
		# il ruolo chiamato: la sua carta (tutti i ruoli del mazzo vengono chiamati, anche se sono al centro)
		var r := scatola(false, 18)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		var cw := minf(150.0, h * 0.42)
		r.add_child(carta(str(S["passo"]), cw, GIALLO, 3))
		var v := scatola(true, 6)
		v.add_child(testo(Dati.nome(str(S["passo"])), 40, GIALLO, F_TITOLO, w - cw - 90))
		v.add_child(testo(str(nar.get("testo", "")), 25, BIANCO, F_TESTO, w - cw - 90))
		r.add_child(v)
		c.add_child(r)
	else:
		if tit != "":
			c.add_child(testo(tit, 44 if w > 560 else 36, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		c.add_child(testo(str(nar.get("testo", "")), 27 if w > 560 else 23, BIANCO, F_TESTO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
	# le carte del centro
	var nc := 4 if S["alfa"] else 3
	var rc := scatola(false, 12)
	rc.alignment = BoxContainer.ALIGNMENT_CENTER
	var ccw := minf(110.0, (w - 80) / nc - 12)
	if f == "notte" or f == "giorno" or f == "voto" or f == "fine":
		ccw = minf(ccw, h * 0.3)
		for k in nc:
			var v := scatola(true, 2)
			var a := "_retro"
			if f == "fine":
				a = m.carta(m.centro(k))["a"]
			v.add_child(carta(a, ccw, GIALLO_SCURO, 2))
			v.add_child(testo("Lupo dell'Alfa" if k == 3 else "Centro %d" % (k + 1), 16, TENUE, F_TESTO, ccw, HORIZONTAL_ALIGNMENT_CENTER))
			rc.add_child(v)
		c.add_child(rc)
	if f == "giorno":
		var t := int(maxf(main.tempo, 0.0))
		c.add_child(testo(("Si vota tra %d:%02d" % [t / 60, t % 60]) + ("  (in pausa)" if main.pausa else ""), 34, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		var rb := scatola(false, 10)
		rb.alignment = BoxContainer.ALIGNMENT_CENTER
		rb.add_child(bottone("VOTIAMO ORA", 22, func(): main.comando_tavolo("voto"), true, 220, Color(0.62, 0.16, 0.12)))
		rb.add_child(bottone("+1 MINUTO", 22, func(): main.comando_tavolo("piu"), true, 170, Color(0.16, 0.2, 0.32)))
		rb.add_child(bottone("RIPRENDI" if main.pausa else "PAUSA", 22, func(): main.comando_tavolo("pausa"), true, 170, Color(0.16, 0.2, 0.32)))
		c.add_child(rb)
	elif f == "voto":
		c.add_child(testo("Mancano %d voti" % m.domande.size(), 32, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
	elif f == "rivela":
		c.add_child(testo("Devono ancora guardare: %d" % m.domande.size(), 30, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
	elif f == "fine":
		var rb := scatola(false, 12)
		rb.alignment = BoxContainer.ALIGNMENT_CENTER
		rb.add_child(bottone("NUOVA PARTITA", 26, main.nuova_partita, true, 300, Color(0.15, 0.5, 0.25)))
		c.add_child(rb)
	p.add_child(c)
	p.custom_minimum_size = Vector2(w, 0)
	metti(p, Vector2(centro.x - w * 0.5, centro.y - 150), Vector2(w, 0))
	p.resized.connect(func(): p.position.y = centro.y - p.size.y * 0.5)

func _colonna(m: Motore, x: float, y: float, w: float, h: float) -> void:
	var S: Dictionary = m.S
	var col := scatola(true, 12)
	var fine: bool = S["fase"] == "fine"
	# carte in gioco (sono pubbliche: tutti sanno quali ruoli ci sono, non chi li ha)
	if not fine:
		var pc := pannello()
		var cc := scatola(true, 8)
		cc.add_child(testo("Ruoli in gioco", 28, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		var gr := GridContainer.new()
		var mz: Array = S["mazzo"].duplicate()
		mz.sort_custom(func(a, b): return Dati.notte().find(a) < Dati.notte().find(b))
		gr.columns = 7 if mz.size() > 10 else 6
		gr.add_theme_constant_override("h_separation", 5)
		gr.add_theme_constant_override("v_separation", 5)
		var cw := (w - 40 - 5 * (gr.columns - 1)) / gr.columns
		for r in mz:
			gr.add_child(carta(r, cw))
		cc.add_child(gr)
		cc.add_child(testo("Tocca AIUTO per leggere cosa fa ogni ruolo.", 17, TENUE, F_TESTO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		pc.add_child(cc)
		col.add_child(pc)
	# diario (a fine partita: cosa è successo stanotte)
	var pd := pannello()
	var cd := scatola(true, 4)
	var righe: Array = S["storia"] if fine else S["log"]
	cd.add_child(testo("Cosa è successo stanotte" if fine else "Diario", 28, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
	var quante := 18 if fine else 9
	var dim := 19 if fine else 20
	for t in righe.slice(-quante):
		cd.add_child(testo(str(t), dim, BIANCO, F_TESTO, w - 40))
	pd.add_child(cd)
	pd.clip_contents = true
	col.add_child(pd)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)
	var rb := scatola(false, 10)
	rb.add_child(bottone("AIUTO", 22, func(): main.apri_aiuto("ruoli", 0), true, (w - 10) * 0.5, Color(0.16, 0.2, 0.32)))
	rb.add_child(bottone("VOCE: " + ("SÌ" if main.opz["voce"] else "NO"), 22, func():
		main.opz["voce"] = not main.opz["voce"]
		if not main.opz["voce"]:
			main.rete.parla("", false)
		ridisegna(), true, (w - 10) * 0.5, Color(0.16, 0.2, 0.32)))
	col.add_child(rb)
	var rp := scatola(false, 10)
	rp.add_child(bottone("PIAZZA ANIMATA", 22, func(): main.attiva_3d(true), true, (w - 10) * 0.62, Color(0.42, 0.2, 0.5)))
	rp.add_child(_bottone_menu(22, (w - 10) * 0.38))
	col.add_child(rp)
	metti(col, Vector2(x, y), Vector2(w, h))

## una dichiarazione appena fatta, in grande
func _annuncio(m, centro: Vector2) -> void:
	var a: Dictionary = main.annuncio
	var p: int = a["p"]
	var d: Dictionary = a["d"]
	var pan := pannello(Color(0.04, 0.06, 0.12, 0.96), GIALLO, 3)
	var r := scatola(false, 24)
	var r_id := str(d.get("r", ""))
	if r_id != "":
		r.add_child(carta(arte_giocatore(m, p, m.arte(r_id) if m is Classico else r_id), 230, GIALLO, 3))
	else:
		r.add_child(_tondo(main.foto_di(p), m.nome(p), 160))
	var v := scatola(true, 10)
	var w := 520.0
	v.add_child(testo("%s dice:" % m.nome(p), 34, TENUE, F_TITOLO, w))
	for t in m.frasi(p, d):
		v.add_child(testo(t, 32 if r_id != "" else 30, BIANCO, F_TESTO, w))
	if r_id != "":
		var ab := Dati.abilita(r_id) if m is Motore else str(Classico.ruolo(m.S["regole"], r_id).get("abilita", ""))
		v.add_child(testo(ab, 22, Color("cfd8e8"), F_TESTO, w))
	r.add_child(v)
	pan.add_child(r)
	var lx := clampf(centro.x - 420, 16, size.x - 856)
	metti(pan, Vector2(lx, centro.y - 220), Vector2(840, 0))

# ------------------------------------------------------------------ la piazza 3D: sulla TV restano solo narrazione e comandi
func _nome_ruolo(m, r: String) -> String:
	return m.nome_ruolo(r) if m is Classico else Dati.nome(r)

## nome e selfie sopra la testa di un personaggio in piazza: il tondo con la foto (o l'iniziale)
## e sopra il nome scritto lungo la curva del cerchio
func etichetta_3d(i: int) -> Control:
	var m = main.motore
	var d := 68.0
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(d + 100.0, d + 48.0)
	c.custom_minimum_size = c.size
	if m == null:
		return c
	var g: Dictionary = m.S["g"][i]
	var t := _tondo(main.foto_di(i), str(g["n"]), d)
	t.position = Vector2((c.size.x - d) * 0.5, c.size.y - d - 3.0)
	c.add_child(t)
	var arco := NomeArco.new()
	arco.testo = str(g["n"])
	arco.font = font(F_NOME)
	arco.dim = 23
	arco.raggio = d * 0.5 + 19.0
	arco.centro = t.position + Vector2(d, d) * 0.5
	arco.size = c.size
	arco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(arco)
	return c

## un testo scritto lungo un arco di cerchio, sopra il centro
class NomeArco extends Control:
	var testo := ""
	var font: Font
	var dim := 18
	var raggio := 40.0
	var centro := Vector2.ZERO
	func _draw() -> void:
		if font == null or testo == "":
			return
		var larg := []
		var tot := 0.0
		for ch in testo:
			var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, dim).x
			larg.append(w)
			tot += w
		# angolo totale (al massimo poco più di mezzo cerchio)
		var r := maxf(raggio, tot / 3.4)
		var ang := -tot / r * 0.5
		var asc := font.get_ascent(dim) * 0.35
		for k in testo.length():
			var w: float = larg[k]
			var a := ang + w / r * 0.5
			var p := centro + Vector2(sin(a), -cos(a)) * r
			draw_set_transform(p, a)
			draw_char_outline(font, Vector2(-w * 0.5, asc), testo[k], dim, 7, Color(0.03, 0.04, 0.08))
			draw_char(font, Vector2(-w * 0.5, asc), testo[k], dim, Color("fff6e6"))
			ang += w / r
		draw_set_transform(Vector2.ZERO, 0.0)

var _sotto_narra := 120.0
func _tavolo_3d() -> void:
	var m = main.motore
	var S: Dictionary = m.S
	var W := size.x
	var H := size.y
	var f: String = S["fase"]
	var nar: Dictionary = main.narrazione
	var replay: bool = main.piazza.in_replay
	if not replay:
		var w := minf(W * 0.62, 1000.0)
		var p := pannello(Color(0.04, 0.06, 0.12, 0.78), GIALLO_SCURO, 2)
		var c := scatola(true, 6)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		var tit := str(nar.get("titolo", ""))
		if f == "notte" and str(S.get("passo", "")) != "":
			tit = ("Notte %d - " % int(S["notte"]) if m is Classico else "La notte - ") + _nome_ruolo(m, str(S["passo"]))
		if tit != "":
			c.add_child(testo(tit, 34, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		c.add_child(testo(str(nar.get("testo", "")), 22, BIANCO, F_TESTO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		if f == "giorno":
			var t := int(maxf(main.tempo, 0.0))
			c.add_child(testo("%d:%02d%s" % [t / 60, t % 60, "  (in pausa)" if main.pausa else ""], 26, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
			var rb := scatola(false, 10)
			rb.alignment = BoxContainer.ALIGNMENT_CENTER
			var fine_g := "VOTIAMO ORA" if m is Motore else ("AL VOTO" if m.lupus() else "FINE GIORNO")
			rb.add_child(bottone(fine_g, 20, func(): main.comando_tavolo("voto"), true, 200, Color(0.62, 0.16, 0.12)))
			rb.add_child(bottone("+1 MINUTO", 20, func(): main.comando_tavolo("piu"), true, 160, Color(0.16, 0.2, 0.32)))
			rb.add_child(bottone("RIPRENDI" if main.pausa else "PAUSA", 20, func(): main.comando_tavolo("pausa"), true, 160, Color(0.16, 0.2, 0.32)))
			c.add_child(rb)
		elif f in ["voto", "ballottaggio", "rivela"] and m.domande.size() > 0:
			c.add_child(testo("Mancano %d risposte" % m.domande.size(), 24, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		elif f == "fine":
			var rb := scatola(false, 12)
			rb.alignment = BoxContainer.ALIGNMENT_CENTER
			rb.add_child(bottone("RIVEDI LA PARTITA", 22, main.rivedi, true, 280, Color(0.42, 0.2, 0.5)))
			rb.add_child(bottone("NUOVA PARTITA", 22, main.nuova_partita, true, 260, Color(0.15, 0.5, 0.25)))
			c.add_child(rb)
		p.add_child(c)
		_alto_c.add_child(p)
		p.position = Vector2((W - w) * 0.5, 14)
		p.size = Vector2(w, 0)
		_sotto_narra = 14.0 + p.get_combined_minimum_size().y + 8.0
	else:
		_sotto_narra = 14.0
	# in basso a destra: aiuto, voce, ritorno al tavolo di carte
	var rb2 := scatola(false, 8)
	rb2.add_child(bottone("AIUTO", 18, func(): main.apri_aiuto("ruoli", 0), true, 130, Color(0.16, 0.2, 0.32)))
	rb2.add_child(bottone("VOCE: " + ("SÌ" if main.opz["voce"] else "NO"), 18, func():
		main.opz["voce"] = not main.opz["voce"]
		if not main.opz["voce"]:
			main.rete.parla("", false)
		ridisegna(), true, 150, Color(0.16, 0.2, 0.32)))
	rb2.add_child(bottone("TAVOLO DI CARTE", 18, func(): main.attiva_3d(false), true, 230, Color(0.16, 0.2, 0.32)))
	rb2.add_child(_bottone_menu(18, 130))
	_alto_c.add_child(rb2)
	rb2.position = Vector2(W - 678, H - 62)
	rb2.size = Vector2(664, 48)
	_morti_in_alto(m, W, minf(W * 0.62, 1000.0))
	if not main.annuncio.is_empty() and not replay:
		_annuncio_3d(m)

func ritratto_img(r: String) -> Texture2D:
	var k := "r_" + r
	if not _img.has(k):
		var p := "res://assets/ritratti/%s.webp" % r
		_img[k] = load(p) if ResourceLoader.exists(p) else null
	return _img[k]

var _medaglie_viste := {}
## i morti lasciano la piazza: il loro ritratto in un tondo in alto, ai lati del riquadro della narrazione
func _morti_in_alto(m, W: float, wpan: float) -> void:
	var pz: Piazza3D = main.piazza
	if pz == null or pz.in_alto.is_empty():
		_medaglie_viste.clear()
		return
	var S: Dictionary = m.S
	var d := clampf(size.y * 0.095, 74.0, 108.0)
	var passo := d + 24.0
	var libero := (W - wpan) * 0.5 - 18.0
	var per_riga := maxi(1, int(libero / passo))
	var conta := [0, 0]
	for j in pz.in_alto.size():
		var id: String = pz.in_alto[j]
		var i := int(id)
		if i >= int(S["n"]):
			continue
		var lato := j % 2
		var k: int = conta[lato]
		conta[lato] += 1
		var col := k % per_riga
		var riga := k / per_riga
		var x: float
		if lato == 0:
			x = (W - wpan) * 0.5 - 18.0 - (col + 1) * passo
		else:
			x = (W + wpan) * 0.5 + 18.0 + col * passo
		var y := 8.0 + riga * (d + 46.0)
		var g: Dictionary = S["g"][i]
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := str(pz.ruolo_att.get(id, "villager"))
		var key := Piazza3D.ritratto_di(r)
		if key == "villager" and not pz.piatto and str(pz.modello_att.get(id, "")).begins_with("villager"):
			key = str(pz.modello_att[id])
		var t := _tondo(ritratto_img(key), str(g["n"]), d, true)
		t.position = Vector2((passo - d) * 0.5, 0)
		c.add_child(t)
		var nm := testo(str(g["n"]), 18, BIANCO, F_NOME, passo, HORIZONTAL_ALIGNMENT_CENTER)
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		nm.clip_text = true
		nm.position = Vector2(0, d + 4)
		nm.size = Vector2(passo, 22)
		nm.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		nm.add_theme_constant_override("outline_size", 6)
		c.add_child(nm)
		var svelato: bool = S["fase"] == "fine" or (m is Classico and bool(g.get("svelato", false)))
		if svelato:
			var rr := testo(_nome_ruolo(m, m.ruolo_finale(i) if m is Motore else m.ruolo_di(i)), 13, GIALLO, F_TITOLO, passo, HORIZONTAL_ALIGNMENT_CENTER)
			rr.autowrap_mode = TextServer.AUTOWRAP_OFF
			rr.clip_text = true
			rr.position = Vector2(0, d + 24)
			rr.size = Vector2(passo, 18)
			rr.add_theme_color_override("font_outline_color", Color(0, 0, 0))
			rr.add_theme_constant_override("outline_size", 5)
			c.add_child(rr)
		_alto_c.add_child(c)
		c.position = Vector2(x, y)
		c.size = Vector2(passo, d + 44)
		if not _medaglie_viste.has(id):
			_medaglie_viste[id] = true
			c.pivot_offset = Vector2(passo * 0.5, d * 0.5)
			c.scale = Vector2(0.2, 0.2)
			c.modulate.a = 0.0
			var tw := c.create_tween().set_parallel()
			tw.tween_property(c, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "modulate:a", 1.0, 0.3)

## la dichiarazione compare in alto, appena sotto il riquadro della narrazione, e poi se ne va:
## così non copre mai i personaggi
func _annuncio_3d(m) -> void:
	var a: Dictionary = main.annuncio
	var p: int = a["p"]
	var d: Dictionary = a["d"]
	var W := size.x
	var pan := pannello(Color(0.04, 0.06, 0.12, 0.93), GIALLO, 3)
	var r := scatola(false, 16)
	var r_id := str(d.get("r", ""))
	if r_id != "":
		r.add_child(carta(arte_giocatore(m, p, m.arte(r_id) if m is Classico else r_id), 84, GIALLO, 2))
	else:
		r.add_child(_tondo(main.foto_di(p), m.nome(p), 70))
	var v := scatola(true, 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var w := minf(W * 0.62, 1000.0) - 84.0 - 60.0
	v.add_child(testo("%s dice:" % m.nome(p), 22, TENUE, F_TITOLO, w))
	for t in m.frasi(p, d):
		v.add_child(testo(t, 24, BIANCO, F_TESTO, w))
	if r_id != "":
		var ab := Dati.abilita(r_id) if m is Motore else str(Classico.ruolo(m.S["regole"], r_id).get("abilita", ""))
		v.add_child(testo(ab, 16, Color("cfd8e8"), F_TESTO, w))
	r.add_child(v)
	pan.add_child(r)
	_alto_c.add_child(pan)
	pan.custom_minimum_size.x = minf(W * 0.62, 1000.0)
	pan.reset_size()
	var lx := (W - pan.size.x) * 0.5
	var fine_y := _sotto_narra
	_pan_ann = pan
	var id := str(p) + JSON.stringify(d)
	if id != _ann_id:
		_ann_id = id
		_ann_chiude = false
		pan.position = Vector2(lx, fine_y - 30.0)
		pan.modulate.a = 0.0
		var tw := pan.create_tween().set_parallel()
		tw.tween_property(pan, "position:y", fine_y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(pan, "modulate:a", 1.0, 0.25)
	else:
		pan.position = Vector2(lx, fine_y)
		if _ann_chiude:
			pan.visible = false

func chiudi_annuncio() -> void:
	_ann_chiude = true
	if _pan_ann != null and is_instance_valid(_pan_ann):
		var tw := _pan_ann.create_tween().set_parallel()
		tw.tween_property(_pan_ann, "position:y", _pan_ann.position.y - 30.0, 0.3)
		tw.tween_property(_pan_ann, "modulate:a", 0.0, 0.3)

# ------------------------------------------------------------------ il villaggio della versione classica (più notti)
## disposizione dei giocatori attorno al bordo, in senso orario (la stessa della versione a una notte)
func _disponi(n: int, W: float, H: float, destra: float) -> Dictionary:
	var lati := 0 if n <= 4 else (1 if n <= 8 else (2 if n <= 12 else 3))
	var sopra := int(ceil((n - 2 * lati) / 2.0))
	var sotto := n - 2 * lati - sopra
	var area := Rect2(16, 16, W - destra - 26, H - 26)
	var pw := 170.0
	pw = minf(pw, (area.size.x / maxi(sopra, 1) - 16.0) / (2.35 + 0.25))
	pw = minf(pw, (area.size.y - (lati + 1) * 10.0) / ((lati + 2) * (RAPPORTO + 0.25)))
	var ph := pw * RAPPORTO
	var tw := pw * 2.35
	var r := pw * 0.25
	var dentro := Rect2(area.position + Vector2(r, 0), area.size - Vector2(r, r))
	var pos := []
	for k in sopra:
		pos.append(Vector2(dentro.position.x + (k + 0.5) * dentro.size.x / sopra - tw * 0.5, dentro.position.y))
	var ylibero := dentro.size.y - 2.0 * ph - r
	var ycol := dentro.position.y + ph + r
	for k in lati:
		pos.append(Vector2(dentro.end.x - tw, ycol + (k + 0.5) * ylibero / lati - ph * 0.5))
	for k in sotto:
		pos.append(Vector2(dentro.position.x + (sotto - k - 0.5) * dentro.size.x / sotto - tw * 0.5, dentro.end.y - ph))
	for k in lati:
		pos.append(Vector2(dentro.position.x, ycol + (lati - k - 0.5) * ylibero / lati - ph * 0.5))
	for i in n:
		pos[i].x = clampf(pos[i].x, dentro.position.x, dentro.end.x - tw)
	var wc := minf(dentro.size.x - (2.0 * tw + 2.0 * r + 40.0 if lati > 0 else 80.0), 760.0)
	return {"pos": pos, "pw": pw, "dentro": dentro, "wc": maxf(wc, 360.0), "hc": maxf(dentro.size.y - 2.0 * ph - 2.0 * r - 30.0, 260.0)}

func _tavolo_classico() -> void:
	var m: Classico = main.motore
	var S: Dictionary = m.S
	var W := size.x
	var H := size.y
	var n: int = S["n"]
	var destra := clampf(W * (0.24 if n <= 10 else 0.22), 400.0, 470.0)
	var d := _disponi(n, W, H, destra)
	for i in n:
		_posto_classico(m, i, d["pos"][i], d["pw"])
	var dentro: Rect2 = d["dentro"]
	var c := Vector2(dentro.position.x + dentro.size.x * 0.5, dentro.position.y + dentro.size.y * 0.5)
	_centro_classico(m, c, d["wc"], d["hc"])
	_colonna_classico(m, W - destra + 4, 16, destra - 20, H - 32)
	if not main.annuncio.is_empty():
		_annuncio(m, c)

func _posto_classico(m: Classico, i: int, pos: Vector2, pw: float) -> void:
	var S: Dictionary = m.S
	var g: Dictionary = S["g"][i]
	var ph := pw * RAPPORTO
	var tw := pw * 2.35
	var fine: bool = S["fase"] == "fine"
	var vivo: bool = g["vivo"]
	var v: Dictionary = S["voto"]
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	metti(c, pos, Vector2(tw, ph))
	# cornice: accusato (rosso), accusatore (oro), sospettato al ballottaggio (rosso), vincitore a fine partita
	var col_c := Color(0, 0, 0, 0)
	if fine:
		col_c = GIALLO if i in S["esito"].get("vincitori", []) else Color(0, 0, 0, 0)
	elif int(v.get("b", -1)) == i or i in S["sospetti"]:
		col_c = ROSSO
	elif int(v.get("a", -1)) == i:
		col_c = GIALLO
	if col_c.a > 0:
		var anello := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0)
		st.border_color = col_c
		st.set_border_width_all(6)
		st.set_corner_radius_all(14)
		st.shadow_color = col_c * Color(1, 1, 1, 0.7)
		st.shadow_size = 14
		anello.add_theme_stylebox_override("panel", st)
		anello.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(anello)
		anello.position = Vector2(-7, -7)
		anello.size = Vector2(tw + 14, ph + 14)
	var a := m.arte(m.ruolo_di(i)) if bool(g["svelato"]) else "_retro"
	var dice := false
	if not bool(g["svelato"]) and S["dich"].has(str(i)) and str(S["dich"][str(i)].get("r", "")) != "":
		# la carta del ruolo che ha dichiarato
		a = m.arte(str(S["dich"][str(i)]["r"]))
		dice = true
	a = arte_giocatore(m, i, a)
	var cr := carta(a, pw, GIALLO if dice else (TEAL if bool(g["svelato"]) and not fine else Color(0, 0, 0, 0)), 3 if (dice or (bool(g["svelato"]) and not fine)) else 0)
	cr.size = Vector2(pw, ph)
	if not vivo:
		cr.get_child(0).material = mat_morto()
	c.add_child(cr)
	if dice:
		c.add_child(_bollino_dice(pw, ph))
	if not vivo:
		var mm := _bollino("MORTO" if not m.lupus() else "FANTASMA", int(pw * 0.15))
		c.add_child(mm)
		mm.position = Vector2(pw * 0.08, ph * 0.42)
	# esito del voto su ogni giocatore (Ultimate: SÌ / NO; Lupus: per chi ha votato al ballottaggio)
	var segno := ""
	var fondo := Color(0.12, 0.08, 0.06, 0.92)
	if fine:
		pass
	elif v.has("voti") and not v.get("aperto", false):
		var vv: Dictionary = v["voti"]
		if vv.has(str(i)):
			if typeof(vv[str(i)]) == TYPE_BOOL:
				segno = "SÌ" if vv[str(i)] else "NO"
				fondo = Color(0.13, 0.5, 0.2, 0.96) if vv[str(i)] else Color(0.45, 0.07, 0.06, 0.96)
			else:
				segno = m.nome(int(vv[str(i)])).substr(0, 8)
	elif m.domande.has(i) and S["fase"] in ["voto", "ballottaggio"]:
		segno = "..."
	if segno != "":
		var ps := PanelContainer.new()
		var ss := stile(fondo, BIANCO, 3, 14)
		ss.content_margin_top = 0
		ss.content_margin_bottom = 0
		ss.content_margin_left = 6
		ss.content_margin_right = 6
		ps.add_theme_stylebox_override("panel", ss)
		ps.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ps.add_child(testo(segno, int(clampf(pw * (0.28 if segno.length() <= 3 else 0.16), 18, 46)), BIANCO, F_TITOLO, 0, HORIZONTAL_ALIGNMENT_CENTER))
		ps.custom_minimum_size = Vector2(pw * 0.86, 0)
		c.add_child(ps)
		ps.position = Vector2(pw * 0.07, ph * 0.18)
	# riquadro accanto: nome, ciò che ha detto, com'è finita
	var pq := PanelContainer.new()
	var sq := stile(Color(0.04, 0.06, 0.12, 0.9), GIALLO_SCURO if vivo else Color(0.3, 0.3, 0.35), 2, 12)
	sq.content_margin_left = 8
	sq.content_margin_right = 8
	sq.content_margin_top = 6
	sq.content_margin_bottom = 6
	pq.add_theme_stylebox_override("panel", sq)
	pq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pq.clip_contents = true
	var lw := tw - pw - 8.0 - 16.0
	var vb := scatola(true, 2)
	var fn := int(clampf(pw * 0.17, 18, 28))
	var fs := int(clampf(pw * 0.115, 14, 20))
	vb.add_child(testo(str(g["n"]), fn, BIANCO if vivo else TENUE, F_NOME, lw))
	if fine:
		var vinto: bool = i in S["esito"]["vincitori"]
		vb.add_child(testo("HA VINTO" if vinto else "ha perso", int(clampf(pw * 0.14, 16, 24)), GIALLO if vinto else TENUE, F_TITOLO, lw))
		vb.add_child(testo("Era " + m.nome_ruolo(m.ruolo_di(i)) + ("" if vivo else (" - morto (" + str(g.get("morto_quando", "")) + ")" if not str(g.get("morto_quando", "")).begins_with("colpito") else " - " + str(g["morto_quando"]))), fs, BIANCO, F_TESTO, lw))
	else:
		if bool(g["svelato"]):
			vb.add_child(testo(m.nome_ruolo(m.ruolo_di(i)), int(clampf(pw * 0.14, 16, 24)), TEAL, F_TITOLO, lw))
		if S["dich"].has(str(i)):
			var dd: Dictionary = S["dich"][str(i)]
			if str(dd.get("r", "")) != "":
				vb.add_child(testo("Dice: " + m.nome_ruolo(str(dd["r"])), int(clampf(pw * 0.13, 15, 22)), GIALLO, F_TITOLO, lw))
			var righe := []
			for x in dd.get("info", []):
				var fr := m.frase_info(x).replace("«", "").replace("»", "")
				righe.erase(fr)
				righe.append(fr)
			righe = righe.slice(-3)
			if righe.size() > 0:
				var l := testo("\n".join(righe), fs, BIANCO, F_TESTO, lw)
				l.max_lines_visible = maxi(1, int((ph - 80) / (fs * 1.35)))
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				vb.add_child(l)
		elif vivo:
			vb.add_child(testo("Non ha ancora parlato", fs, TENUE, F_TESTO, lw))
		if not vivo and not bool(g["svelato"]):
			vb.add_child(testo("Fantasma: non parla, vota solo i sospettati", fs, TENUE, F_TESTO, lw))
	pq.add_child(vb)
	c.add_child(pq)
	pq.position = Vector2(pw + 8, 0)
	pq.size = Vector2(tw - pw - 8, ph)
	var rr := pw * 0.25
	var t := _tondo(main.foto_di(i), str(g["n"]), rr * 2.0, not vivo)
	t.position = Vector2(-rr, ph - rr)
	c.add_child(t)

func _centro_classico(m: Classico, centro: Vector2, w: float, h: float) -> void:
	var S: Dictionary = m.S
	var nar: Dictionary = main.narrazione
	var f: String = S["fase"]
	var p := pannello(Color(0.04, 0.06, 0.12, 0.86), GIALLO_SCURO, 2)
	var c := scatola(true, 10)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var passo := str(S["passo"])
	if f == "notte" and passo != "" and passo != "hunter":
		var r := scatola(false, 18)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		var cw := minf(150.0, h * 0.5)
		r.add_child(carta(m.arte(passo), cw, GIALLO, 3))
		var v := scatola(true, 6)
		v.add_child(testo("Notte %d - %s" % [S["notte"], m.nome_ruolo(passo)], 36, GIALLO, F_TITOLO, w - cw - 90))
		v.add_child(testo(str(nar.get("testo", "")), 24, BIANCO, F_TESTO, w - cw - 90))
		r.add_child(v)
		c.add_child(r)
	else:
		var tit := str(nar.get("titolo", ""))
		if tit != "":
			c.add_child(testo(tit, 42 if w > 560 else 34, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		c.add_child(testo(str(nar.get("testo", "")), 26 if w > 560 else 22, BIANCO, F_TESTO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
	var vivi := m.vivi().size()
	if f == "giorno":
		var t := int(maxf(main.tempo, 0.0))
		var cosa := "si votano i sospettati" if m.lupus() else "cala la notte"
		c.add_child(testo(("Giorno %d - vivi: %d - %s tra %d:%02d" % [S["giorno"], vivi, cosa, t / 60, t % 60]) + ("  (in pausa)" if main.pausa else ""), 28, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		if not m.lupus():
			c.add_child(testo("Per giustiziare servono %d voti SÌ. Si accusa dal telefono (scheda VILLAGGIO)." % (vivi / 2 + 1), 20, BIANCO, F_TESTO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		var rb := scatola(false, 10)
		rb.alignment = BoxContainer.ALIGNMENT_CENTER
		rb.add_child(bottone("AL VOTO" if m.lupus() else "FINE GIORNO", 22, func(): main.comando_tavolo("voto"), true, 220, Color(0.62, 0.16, 0.12)))
		rb.add_child(bottone("+1 MINUTO", 22, func(): main.comando_tavolo("piu"), true, 170, Color(0.16, 0.2, 0.32)))
		rb.add_child(bottone("RIPRENDI" if main.pausa else "PAUSA", 22, func(): main.comando_tavolo("pausa"), true, 170, Color(0.16, 0.2, 0.32)))
		c.add_child(rb)
	elif f in ["voto", "ballottaggio", "rivela"]:
		c.add_child(testo("Mancano %d risposte" % m.domande.size(), 30, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
	elif f == "fine":
		var rb := scatola(false, 12)
		rb.alignment = BoxContainer.ALIGNMENT_CENTER
		rb.add_child(bottone("NUOVA PARTITA", 26, main.nuova_partita, true, 300, Color(0.15, 0.5, 0.25)))
		c.add_child(rb)
	p.add_child(c)
	p.custom_minimum_size = Vector2(w, 0)
	metti(p, Vector2(centro.x - w * 0.5, centro.y - 150), Vector2(w, 0))
	p.resized.connect(func(): p.position.y = centro.y - p.size.y * 0.5)

func _colonna_classico(m: Classico, x: float, y: float, w: float, h: float) -> void:
	var S: Dictionary = m.S
	var col := scatola(true, 12)
	var fine: bool = S["fase"] == "fine"
	if not fine:
		var pc := pannello()
		var cc := scatola(true, 8)
		cc.add_child(testo("Ruoli in gioco", 28, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
		var gr := GridContainer.new()
		var visti := []
		for r in S["mazzo"]:
			if not r in visti:
				visti.append(r)
		gr.columns = 6
		gr.add_theme_constant_override("h_separation", 5)
		gr.add_theme_constant_override("v_separation", 5)
		var cw := (w - 40 - 5 * (gr.columns - 1)) / gr.columns
		for r in visti:
			var v := scatola(true, 0)
			v.add_child(carta(m.arte(r), cw))
			var k: int = S["mazzo"].count(r)
			if k > 1:
				v.add_child(testo("x%d" % k, 15, BIANCO, F_TITOLO, cw, HORIZONTAL_ALIGNMENT_CENTER))
			gr.add_child(v)
		cc.add_child(gr)
		pc.add_child(cc)
		col.add_child(pc)
	var pd := pannello()
	var cd := scatola(true, 4)
	var righe: Array = S["storia"] if fine else S["log"]
	cd.add_child(testo("Cosa è successo davvero" if fine else "Diario", 28, GIALLO, F_TITOLO, w - 40, HORIZONTAL_ALIGNMENT_CENTER))
	for t in righe.slice(-(16 if fine else 9)):
		cd.add_child(testo(str(t), 18 if fine else 20, BIANCO, F_TESTO, w - 40))
	pd.add_child(cd)
	pd.clip_contents = true
	col.add_child(pd)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)
	var rb := scatola(false, 10)
	rb.add_child(bottone("AIUTO", 22, func(): main.apri_aiuto("ruoli", 0), true, (w - 10) * 0.5, Color(0.16, 0.2, 0.32)))
	rb.add_child(bottone("VOCE: " + ("SÌ" if main.opz["voce"] else "NO"), 22, func():
		main.opz["voce"] = not main.opz["voce"]
		if not main.opz["voce"]:
			main.rete.parla("", false)
		ridisegna(), true, (w - 10) * 0.5, Color(0.16, 0.2, 0.32)))
	col.add_child(rb)
	var rp := scatola(false, 10)
	rp.add_child(bottone("PIAZZA ANIMATA", 22, func(): main.attiva_3d(true), true, (w - 10) * 0.62, Color(0.42, 0.2, 0.5)))
	rp.add_child(_bottone_menu(22, (w - 10) * 0.38))
	col.add_child(rp)
	metti(col, Vector2(x, y), Vector2(w, h))

# ------------------------------------------------------------------ aiuto sulla TV
func aiuto_dati() -> Dictionary:
	if _aiuto_dati.is_empty():
		var f := FileAccess.open("res://data/aiuto.json", FileAccess.READ)
		_aiuto_dati = JSON.parse_string(f.get_as_text())
	return _aiuto_dati

func _aiuto() -> void:
	var A: Dictionary = main.aiuto
	var D := aiuto_dati()
	var W := size.x
	var H := size.y
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.03, 0.07, 0.8)
	metti(fondo, Vector2.ZERO, Vector2(W, H))
	var cl: bool = main.classico()
	var regole: String = main.opz["regole"]
	var r := scatola(false, 10)
	for s in SEZIONI_AIUTO:
		var sez: String = s[0]
		if cl and sez == "artefatti":
			continue
		var b := bottone(s[1], 22, func(): main.apri_aiuto(sez, 0), true, 0, Color(0.75, 0.5, 0.08) if A["sez"] == sez else Color(0.16, 0.2, 0.32))
		b.custom_minimum_size = Vector2(0, 54)
		r.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(sp)
	r.add_child(bottone("CHIUDI", 22, func(): main.chiudi_aiuto(), true, 170))
	metti(r, Vector2(30, 20), Vector2(W - 60, 56))
	var area := Rect2(30, 100, W - 60, H - 200)
	var pagine := 1
	match str(A["sez"]):
		"tutorial":
			var l: Array = D["tutorial_classico"] if cl else D["tutorial"]
			pagine = l.size()
			var p: Dictionary = l[clampi(int(A["pag"]), 0, pagine - 1)]
			_pagina(area, str(p["carta"]), str(p["titolo"]), str(p["testo"]), "Passo %d di %d" % [int(A["pag"]) + 1, pagine])
		"regole":
			var l: Array = D["regole_classico"][regole] if cl else D["regole"]
			var per := 3
			pagine = int(ceil(l.size() / float(per)))
			var k := clampi(int(A["pag"]), 0, pagine - 1)
			var col := scatola(false, 20)
			for j in per:
				if k * per + j >= l.size():
					break
				var sez: Dictionary = l[k * per + j]
				var p := pannello()
				var v := scatola(true, 10)
				var w := (area.size.x - 40) / per - 40
				v.add_child(testo(str(sez["titolo"]), 40, GIALLO, F_TITOLO, w, HORIZONTAL_ALIGNMENT_CENTER))
				for punto in sez["punti"]:
					v.add_child(testo("- " + str(punto), 27, BIANCO, F_TESTO, w))
				p.add_child(v)
				p.custom_minimum_size = Vector2(w + 40, area.size.y - 20)
				col.add_child(p)
			metti(col, area.position)
		"ruoli":
			_aiuto_ruoli(area, A)
		"notte":
			_aiuto_notte(area)
		"artefatti":
			var g := GridContainer.new()
			g.columns = 3
			g.add_theme_constant_override("h_separation", 20)
			g.add_theme_constant_override("v_separation", 16)
			var cella := (area.size.x - 40) / 3.0
			for a in Dati.artefatti():
				var rr := scatola(false, 14)
				rr.add_child(figura(artefatto_img(a["id"]), 120, 120))
				var v := scatola(true, 4)
				var w := cella - 120 - 14 - 44
				v.add_child(testo(a["nome"], 26, GIALLO, F_TITOLO, w))
				v.add_child(testo(a["effetto"], 21, BIANCO, F_TESTO, w))
				rr.add_child(v)
				var pp := pannello()
				pp.add_child(rr)
				pp.custom_minimum_size = Vector2(cella, 0)
				g.add_child(pp)
			var vv := scatola(true, 14)
			vv.add_child(testo("Il Curatore mette di notte un artefatto coperto sulla carta di un giocatore. All'alba solo lui lo guarda (sul telefono) e deve rispettarlo. Sulla TV si vede solo il forziere; a fine partita l'artefatto si scopre.", 23, BIANCO, F_TESTO, area.size.x))
			vv.add_child(g)
			metti(vv, area.position, Vector2(area.size.x, 0))
	main.aiuto["pagine"] = pagine
	if pagine > 1:
		var nav := scatola(false, 20)
		nav.alignment = BoxContainer.ALIGNMENT_CENTER
		nav.add_child(bottone("INDIETRO", 24, func(): main.apri_aiuto(str(A["sez"]), int(A["pag"]) - 1), int(A["pag"]) > 0, 220))
		nav.add_child(testo("%d / %d" % [int(A["pag"]) + 1, pagine], 28, BIANCO, F_TITOLO, 120, HORIZONTAL_ALIGNMENT_CENTER))
		nav.add_child(bottone("AVANTI", 24, func(): main.apri_aiuto(str(A["sez"]), int(A["pag"]) + 1), int(A["pag"]) < pagine - 1, 220))
		metti(nav, Vector2(0, H - 86), Vector2(W, 64))

func _pagina(area: Rect2, img: String, titolo: String, corpo: String, nota: String) -> void:
	var r := scatola(false, 40)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	var ch := minf(area.size.y, 620.0)
	var cw := ch / RAPPORTO
	r.add_child(carta(img, cw, GIALLO, 4))
	var p := pannello()
	var v := scatola(true, 14)
	var tw := minf(area.size.x - cw - 120, 1000.0)
	if nota != "":
		v.add_child(testo(nota, 22, TENUE, F_TITOLO, tw))
	v.add_child(testo(titolo, 44, GIALLO, F_TITOLO, tw))
	v.add_child(testo(corpo, 27 if corpo.length() < 560 else 24, BIANCO, F_TESTO, tw))
	p.add_child(v)
	p.custom_minimum_size = Vector2(tw + 40, ch)
	r.add_child(p)
	metti(r, area.position, Vector2(area.size.x, ch))

func _aiuto_ruoli(area: Rect2, A: Dictionary) -> void:
	var cl: bool = main.classico()
	var ruoli: Array = Classico.dati()[main.opz["regole"]]["ruoli"] if cl else Dati.ruoli()
	var sel := str(A.get("sel", ""))
	if sel == "":
		sel = ruoli[0]["id"]
	var gw := area.size.x * 0.56
	var per := 9
	var cw := minf(gw / per - 8, (area.size.y - 20) / 3.0 / RAPPORTO - 8)
	var g := GridContainer.new()
	g.columns = per
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for x in ruoli:
		var id: String = x["id"]
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size = Vector2(cw, cw * RAPPORTO)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var c := carta(id, cw, GIALLO if id == sel else Color(0, 0, 0, 0), 4 if id == sel else 0)
		c.size = Vector2(cw, cw * RAPPORTO)
		b.add_child(c)
		b.pressed.connect(func(): main.aiuto_imposta(id))
		g.add_child(b)
	metti(g, area.position)
	var r: Dictionary = Classico.ruolo(main.opz["regole"], sel) if cl else Dati.r(sel)
	if r.is_empty():
		sel = ruoli[0]["id"]
		r = ruoli[0]
	var p := pannello()
	var v := scatola(true, 12)
	var w := area.size.x - gw - 70
	var rr := scatola(false, 18)
	rr.add_child(carta(sel, 220, GIALLO, 3))
	var tt := scatola(true, 6)
	tt.add_child(testo(str(r["nome"]), 42, GIALLO, F_TITOLO, w - 270))
	var sq := {"villaggio": "Squadra del Villaggio", "lupi": "Squadra dei Lupi Mannari", "conciatore": "Squadra a sé: il Conciatore", "criceto": "Gioca da solo"}
	tt.add_child(testo(sq[r["squadra"]], 24, TEAL if r["squadra"] == "villaggio" else ROSSO.lightened(0.2), F_TITOLO, w - 270))
	var ordine: Array = Classico.dati()[main.opz["regole"]]["notte"] if cl else Dati.notte()
	var k := ordine.find(sel)
	tt.add_child(testo(("Si sveglia di notte (%d° nell'ordine)" % (k + 1)) if k >= 0 else "Non si sveglia di notte", 21, TENUE, F_TESTO, w - 270))
	if cl:
		tt.add_child(testo(("Nel mazzo consigliato da %d giocatori" % int(r["min"])) if int(r["min"]) > 0 else "Sempre in gioco", 21, TENUE, F_TESTO, w - 270))
	else:
		tt.add_child(testo({"base": "Gioco base", "daybreak": "Daybreak", "bonus": "Ruolo bonus"}[r["set"]], 21, TENUE, F_TESTO, w - 270))
	rr.add_child(tt)
	v.add_child(rr)
	v.add_child(testo(str(r["abilita"]), 27, BIANCO, F_TESTO, w))
	v.add_child(testo("Consiglio: " + str(r["consiglio"]), 23, Color("cfd8e8"), F_TESTO, w))
	var dd: String = "" if cl else str(aiuto_dati()["dettagli"].get(sel, ""))
	if dd != "":
		v.add_child(testo(dd, 21, TENUE, F_TESTO, w))
	p.add_child(v)
	metti(p, area.position + Vector2(gw + 30, 0), Vector2(w + 40, 0))

func _aiuto_notte(area: Rect2) -> void:
	var p := pannello()
	var v := scatola(true, 10)
	v.add_child(testo("L'ordine della notte", 38, GIALLO, F_TITOLO, area.size.x - 40, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(testo("Il Narratore chiama i ruoli in quest'ordine. Nella versione classica i ruoli si chiamano anche se sono morti, così nessuno capisce chi è ancora in gioco." if main.classico() else "Il Narratore chiama i ruoli in quest'ordine. Si sveglia chi ha ricevuto quella carta all'inizio, anche se nel frattempo gliel'hanno scambiata. I ruoli al centro vengono chiamati lo stesso, così nessuno capisce chi c'è davvero.", 22, BIANCO, F_TESTO, area.size.x - 40))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 6)
	var k := 0
	var cl: bool = main.classico()
	var regole: String = main.opz["regole"]
	for id in (Classico.dati()[regole]["notte"] if cl else Dati.notte()):
		k += 1
		var riga := scatola(false, 10)
		riga.add_child(carta(id, 40))
		var rc: Dictionary = Classico.ruolo(regole, id) if cl else {}
		riga.add_child(testo("%d. %s" % [k, rc["nome"] if cl else Dati.nome(id)], 22, GIALLO, F_TITOLO, 300))
		riga.add_child(testo(str(rc["abilita"]) if cl else Dati.abilita(id), 16, BIANCO, F_TESTO, (area.size.x - 80) * 0.5 - 380))
		g.add_child(riga)
	v.add_child(g)
	p.add_child(v)
	metti(p, area.position, Vector2(area.size.x, 0))

# ------------------------------------------------------------------ lo sfondo: il villaggio disegnato
class Sfondo:
	extends Control
	const TAVOLOZZE := {
		"sala": [Color("16233f"), Color("3b2850"), Color("f6d36b"), Color("0b1020"), 1.0],
		"notte": [Color("070d22"), Color("1a1c40"), Color("eef0ff"), Color("05070f"), 1.0],
		"alba": [Color("2b3d6b"), Color("e08a5a"), Color("ffd28a"), Color("1c1a2a"), 0.3],
		"giorno": [Color("4bb3d0"), Color("f2d391"), Color("fff2b0"), Color("2a3b40"), 0.0],
		"voto": [Color("3a0c1c"), Color("a33a2a"), Color("ff7a5a"), Color("150509"), 0.6],
		"fine": [Color("2a4a6b"), Color("f0b75e"), Color("ffe6a0"), Color("1b2433"), 0.2],
		"lupi": [Color("1d0610"), Color("6b1020"), Color("ff5a4a"), Color("0a0206"), 1.0],
	}
	var da: Array = TAVOLOZZE["sala"]
	var a: Array = TAVOLOZZE["sala"]
	var t := 1.0
	var ora := "sala"
	var _stelle := []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for k in 140:
			_stelle.append(Vector3(r.randf(), r.randf() * 0.6, r.randf_range(0.8, 2.4)))
		resized.connect(queue_redraw)

	func vai(f: String) -> void:
		if f == ora or not TAVOLOZZE.has(f):
			return
		da = _attuale()
		a = TAVOLOZZE[f]
		ora = f
		t = 0.0

	func _attuale() -> Array:
		var o := []
		for k in 4:
			o.append((da[k] as Color).lerp(a[k], t))
		o.append(lerpf(da[4], a[4], t))
		return o

	func _process(dt: float) -> void:
		if t < 1.0:
			t = minf(1.0, t + dt / 1.6)
			queue_redraw()

	func _draw() -> void:
		var W := size.x
		var H := size.y
		var c := _attuale()
		var alto: Color = c[0]
		var basso: Color = c[1]
		var astro: Color = c[2]
		var terra: Color = c[3]
		var notte: float = c[4]
		var bande := 48
		for k in bande:
			draw_rect(Rect2(0, H * k / bande, W, H / bande + 1), alto.lerp(basso, float(k) / bande))
		for s in _stelle:
			draw_circle(Vector2(s.x * W, s.y * H), s.z, Color(1, 1, 1, 0.75 * notte))
		# luna (o sole)
		var lc := Vector2(W * 0.72, H * 0.2)
		draw_circle(lc, H * 0.13, Color(astro.r, astro.g, astro.b, 0.18))
		draw_circle(lc, H * 0.09, astro)
		draw_circle(lc + Vector2(H * 0.03, -H * 0.012), H * 0.016, astro.darkened(0.12))
		draw_circle(lc + Vector2(-H * 0.028, H * 0.025), H * 0.011, astro.darkened(0.1))
		# colline e villaggio
		var colle := PackedVector2Array()
		for k in 41:
			var x := W * k / 40.0
			colle.append(Vector2(x, H * 0.72 + sin(k * 0.55) * H * 0.03 + sin(k * 0.17) * H * 0.04))
		colle.append(Vector2(W, H))
		colle.append(Vector2(0, H))
		draw_colored_polygon(colle, terra.lerp(basso, 0.25))
		var r := RandomNumberGenerator.new()
		r.seed = 11
		var x := 0.0
		while x < W:
			var w := r.randf_range(50, 110)
			var h := r.randf_range(60, 150)
			var y := H * 0.8 + r.randf_range(-20, 30)
			if r.randf() < 0.3:
				# albero
				draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.5, y - h * 1.3), Vector2(x + w * 0.95, y), Vector2(x + w * 0.05, y)]), terra)
			else:
				draw_rect(Rect2(x, y - h, w, h + H), terra)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 8, y - h), Vector2(x + w * 0.5, y - h - w * 0.55), Vector2(x + w + 8, y - h)]), terra)
				if notte > 0.4 and r.randf() < 0.55:
					draw_rect(Rect2(x + w * 0.35, y - h * 0.6, w * 0.22, h * 0.22), Color(1.0, 0.8, 0.35, 0.8 * notte))
			x += w + r.randf_range(4, 40)
		draw_rect(Rect2(0, H * 0.9, W, H * 0.1), terra)
