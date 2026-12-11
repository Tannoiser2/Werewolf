extends Node
## pose ravvicinate: chi indica, chi alza la mano, chi cammina mesto. Salva /tmp/dp/posa_*.jpg
var pz: Piazza3D
func _ready() -> void:
	pz = Piazza3D.new()
	add_child(pz)
	await pz.prepara(["villager_fornaia", "villager_anziano", "robber", "werewolf", "villager_contadina", "villager_ragazzo"])
	pz._dentro()
	pz.n_gioc = 6
	pz._geometria(6)
	var nomi := ["villager_fornaia", "villager_anziano", "robber", "werewolf", "villager_contadina", "villager_ragazzo"]
	for k in 6:
		pz.aggiungi(str(k), nomi[k], Vector3(-2.5 + k * 1.0, 0, 0.6), Vector3(-2.5 + k * 1.0, 0, 5))
		var sk: Skeleton3D = pz.attori[str(k)]["nodo"].find_children("*", "Skeleton3D", true, false)[0]
		pz.attori[str(k)]["sk"] = sk
		pz.attori[str(k)]["testa"] = -1
		pz.fai(str(k), "fermo", 0.0)
	pz.zoom = 1.15
	pz._aggiorna_camera()
	await get_tree().create_timer(1.0).timeout
	_foto("0_fermi")
	# 1, 2 indicano 3 (frontale)
	for k in ["0", "1", "2"]:
		pz.guarda(k, pz.pos("5"))
	await get_tree().create_timer(0.8).timeout
	for k in ["0", "1", "2"]:
		pz.indica(k, "5")
	await get_tree().create_timer(1.2).timeout
	_foto("1_indicano")
	for k in ["0", "1", "2"]:
		pz.indica(k, "")
	await get_tree().create_timer(0.8).timeout
	for k in ["0", "1", "2"]:
		pz.guarda(k, pz.pos("3") + Vector3(0, 0, 3))
	await get_tree().create_timer(0.8).timeout
	for k in ["0", "1", "2"]:
		pz.mano(k, "3")
	await get_tree().create_timer(1.2).timeout
	_foto("2_mano")
	pz.china("3", 1.0, 1.0)
	pz.china("4", 1.0, 0.0)
	pz.fai("3", "cammina", 0.2, 0.6)
	await get_tree().create_timer(1.0).timeout
	_foto("3_china")
	await get_tree().create_timer(0.3).timeout
	_foto("4_china")
	get_tree().quit()
func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/dp/posa_%s.jpg" % n, 0.85)
