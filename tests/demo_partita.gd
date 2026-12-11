extends Node
## Una partita di soli giocatori finti con la piazza accesa, fotografata ogni tanto in /tmp/dg.
## xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 10 tests/demo_partita.tscn -- lupus 2d
var main
var t := 0.0
var k := 0
var passo := 3.0
var fine := 600.0
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var modo := "lupus" if "lupus" in args else ("ultimate" if "ultimate" in args else "notte")
	main.opz["voce"] = false
	main.cambia_modo(modo)
	main.opz["finti"] = 9
	main.opz["durata"] = 0.4
	main.opz["piatto"] = "2d" in args
	for a in args:
		if a.begins_with("fine="): fine = float(a.substr(5))
		if a.begins_with("tavolo"): pass
	if not "tavolo" in args:
		await main.attiva_3d(true)
		while not main.piazza.pronta:
			await get_tree().create_timer(0.5).timeout
	main.inizia()
func _process(d: float) -> void:
	t += d
	if t >= k * passo:
		get_viewport().get_texture().get_image().save_jpg("/tmp/dg/%03d.jpg" % k, 0.8)
		k += 1
	if t > fine:
		get_tree().quit()
