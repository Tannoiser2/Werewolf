class_name Dati
extends RefCounted
## Dati dei ruoli (data/ruoli.json), mazzi consigliati e piccole utilità condivise da motore, TV e IA.

static var _d := {}
static var _per_id := {}

static func carica() -> void:
	if not _d.is_empty():
		return
	var f := FileAccess.open("res://data/ruoli.json", FileAccess.READ)
	_d = JSON.parse_string(f.get_as_text())
	for r in _d["ruoli"]:
		_per_id[r["id"]] = r

static func ruoli() -> Array:
	carica()
	return _d["ruoli"]

static func r(id: String) -> Dictionary:
	carica()
	return _per_id.get(id, {})

static func nome(id: String) -> String:
	return str(r(id).get("nome", id))

static func abilita(id: String) -> String:
	return str(r(id).get("abilita", ""))

static func squadra(id: String) -> String:
	return str(r(id).get("squadra", "villaggio"))

static func lupo(id: String) -> bool:
	return id in ["werewolf", "alpha_wolf", "mystic_wolf", "dream_wolf"]

static func notte() -> Array:
	carica()
	return _d["notte"]

static func artefatti() -> Array:
	carica()
	return _d["artefatti"]

static func artefatto(id: String) -> Dictionary:
	for a in artefatti():
		if a["id"] == id:
			return a
	return {}

static func copie(id: String) -> int:
	return int(r(id).get("copie", 1))

## mazzi consigliati: le prime n+3 carte della lista (il Lupo Alfa aggiunge da solo la carta Lupo in più al centro)
const MAZZI := {
	"classico": ["werewolf", "werewolf", "seer", "robber", "troublemaker", "villager", "insomniac", "minion", "drunk",
		"tanner", "hunter", "mason", "mason", "villager", "doppelganger", "villager"],
	"daybreak": ["werewolf", "mystic_wolf", "apprentice_seer", "witch", "troublemaker", "sentinel", "paranormal_investigator",
		"village_idiot", "revealer", "bodyguard", "dream_wolf", "curator", "robber", "insomniac", "tanner", "seer"],
}
const NOMI_MAZZI := {"classico": "Classico", "daybreak": "Daybreak", "misto": "Misto a sorpresa", "scelto": "Scelto da voi"}

static func mazzo(tipo: String, n: int, scelti: Array = []) -> Array:
	var serve := n + 3
	if tipo == "scelto" and scelti.size() >= serve:
		return scelti.slice(0, serve)
	if MAZZI.has(tipo):
		return MAZZI[tipo].slice(0, serve)
	# misto: due ruoli da lupo (almeno un Lupo Mannaro), poi ruoli a caso, al massimo un Conciatore o un Servitore
	var m := ["werewolf"]
	var lupi := ["werewolf", "alpha_wolf", "mystic_wolf", "dream_wolf"]
	lupi.shuffle()
	m.append(lupi[0])
	var altri := []
	for x in ruoli():
		if Dati.lupo(x["id"]) or x["id"] in ["mason"]:
			continue
		altri.append(x["id"])
	altri.shuffle()
	for x in altri:
		if m.size() >= serve:
			break
		if x == "villager" and m.count("villager") >= 2:
			continue
		m.append(x)
	if serve - m.size() >= 2:
		m.append("mason")
		m.append("mason")
	while m.size() < serve:
		m.append("villager")
	return m.slice(0, serve)

## piccola cifratura per i segreti sul database comune (non è sicurezza vera: evita solo di leggerli per caso)
static func vela(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer()
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return Marshalls.raw_to_base64(b)

static func svela(velato: String, chiave: String) -> String:
	var b := Marshalls.base64_to_raw(velato)
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return b.get_string_from_utf8()
