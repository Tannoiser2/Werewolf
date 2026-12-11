extends Node
var pz: Piazza3D
func _ready() -> void:
	pz = Piazza3D.new()
	add_child(pz)
	var mod := ["villager", "villager_anziano", "robber", "seer", "villager_contadina", "werewolf"]
	await pz.prepara(mod)
	pz._dentro()
	pz._geometria(6)
	var an := ["attesa", "attesa", "attesa", "attesa", "attesa", "attesa"]
	for k in 6:
		pz.aggiungi(str(k), mod[k], Vector3(-2.5 + k * 1.0, 0, 0.6), Vector3(-2.5 + k * 1.0, 0, 5))
		pz.attori[str(k)]["ap"].play(an[k])
	pz.zoom = 1.15
	pz._aggiorna_camera()
	for t in 4:
		await get_tree().create_timer(1.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("/tmp/dp/idle_%d.jpg" % t, 0.85)
	get_tree().quit()
