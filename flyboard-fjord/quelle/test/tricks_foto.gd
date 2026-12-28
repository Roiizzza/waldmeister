extends SceneTree
var spiel
var bild := 0
var ordner := "/tmp"

func _initialize() -> void:
	ordner = OS.get_cmdline_user_args()[0]
	spiel = load("res://haupt.tscn").instantiate()
	spiel.test_steuerung = func(): return [Vector2(0, 0.3), 0.55]
	root.add_child(spiel)

func _process(_d: float) -> bool:
	bild += 1
	# nur die Bilder vor einem Foto zeichnen (braucht --fixed-fps)
	var fotos := {5: "hilfe", 250: "vorher", 266: "tauchen", 278: "unten", 296: "raus", 420: "sturz", 430: "pause"}
	RenderingServer.render_loop_enabled = fotos.keys().any(func(n): return n - bild >= 0 and n - bild < 4)
	if bild == 2:
		spiel._knopf("hilfe")
	if bild == 8:
		spiel.modus = "freestyle"
		spiel._knopf("freestyle")
	if bild == 250:
		spiel._knopf("delfin")
	if bild == 405:
		spiel.physik.stuerze()
	if bild == 425:
		spiel._knopf("pause")
	if fotos.has(bild):
		root.get_texture().get_image().save_png("%s/%s.png" % [ordner, fotos[bild]])
		print(fotos[bild], " y=%.1f im_wasser=%s trick=%s punkte=%d" % [spiel.physik.pos.y, spiel.physik.im_wasser, spiel.physik.trick, spiel.punkte])
	return bild >= 430
