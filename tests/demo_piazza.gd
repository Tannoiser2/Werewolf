extends Node
var t := 0.0
var k := 0
var fine := 100.0
var passo := 1.0
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var pz := Piazza3D.new()
	pz.piatto = "2d" in args
	Piazza3D._piatto_globale = pz.piatto
	pz.quanti_prova = 6
	for a in args:
		if a.begins_with("n="): pz.quanti_prova = int(a.substr(2))
		if a.begins_with("fine="): fine = float(a.substr(5))
		if a.begins_with("passo="): passo = float(a.substr(6))
	add_child(pz)
	pz.prova()
func _process(d: float) -> void:
	t += d
	if t >= k * passo:
		var im := get_viewport().get_texture().get_image()
		pass
		im.save_jpg("/tmp/dp/%03d.jpg" % k, 0.8)
		k += 1
	if t > fine:
		get_tree().quit()
