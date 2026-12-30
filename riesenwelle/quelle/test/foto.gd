extends SceneTree
## Bildschirmfotos: xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 -s res://test/foto.gd -- /tmp/rw

var ziel := "/tmp/rw"
var spiel
var i := 0
var t := 0
# [Name, Zustand, Welle, Art]
var plan := [["titel", "titel", 0, ""], ["wahl", "wahl", 0, ""], ["azur", "fahrt", 0, "fahrt"], ["tube", "fahrt", 0, "tube"],
	["sturm", "fahrt", 1, "fahrt"], ["monster", "fahrt", 2, "fahrt"], ["monster_tube", "fahrt", 2, "tube"], ["air", "fahrt", 0, "air"], ["sturz", "fahrt", 0, "sturz"],
	["lagune", "fahrt", 3, "fahrt"], ["mond", "fahrt", 4, "fahrt"], ["kite_wahl", "kite_wahl", 0, "kite"], ["kite", "kite", 0, "kite"], ["kite_air", "kite", 0, "kite_air"], ["kite_sturm", "kite", 1, "kite"], ["kite_abend", "kite", 2, "kite_air"], ["levels", "level_wahl", 0, ""], ["level_fahrt", "kite", 0, "level"], ["level_ende", "level_ende", 0, "level"]]

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		ziel = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ziel)
	root.size = Vector2i(1280, 720)
	# nur die gespeicherten Bilder zeichnen (braucht --fixed-fps)
	RenderingServer.render_loop_enabled = false

func _process(_d: float) -> bool:
	if spiel == null:
		spiel = load("res://haupt.tscn").instantiate()
		spiel.testlauf = true
		root.add_child(spiel)
		return false
	var p: Array = plan[i]
	if t == 0:
		spiel.set_process(true)
		if p[3] == "level":
			spiel.starte_level(14)
			var k: Kite = spiel.kw.k
			while k.zeit < 9.0:
				k.schritt(1.0 / 60.0, k.auto())
			k.ereignisse.clear()
			spiel.zustand = p[1]
			spiel.level_ok = true
			spiel.level_sterne = 2
			spiel.hud.meldungen.clear()
			spiel.kw.update(10.0, false)
			spiel.set_process(false)
		elif p[3].begins_with("kite"):
			spiel.starte_kite(p[2])
			spiel.zustand = p[1]
			var k: Kite = spiel.kw.k
			while k.zeit < 4.0:
				k.schritt(1.0 / 60.0, k.auto())
			if p[3] == "kite_air":
				var n := 0
				while not (k.luft and k.luft_zeit > 0.9) and n < 3000:
					k.schritt(1.0 / 60.0, k.auto())
					n += 1
			k.ereignisse.clear()
			spiel.hud.meldungen.clear()
			spiel.kw.update(10.0, false)
			spiel.set_process(false)
		elif p[1] == "fahrt":
			spiel.starte(p[2])
			var f: Surfer = spiel.f
			var dauer := 14.0 if p[3] == "tube" else 6.0
			while f.zeit < dauer:
				f.schritt(1.0 / 60.0, f.auto(0.0 if p[3] == "tube" else 8.0))
				f.leben = 3
			if p[3] == "tube":
				var n := 0
				while not f.tube and n < 2000:
					f.schritt(1.0 / 60.0, f.auto(0.0))
					f.leben = 3
					n += 1
				print("Tube erreicht: ", f.tube, " rx=", f.x - f.w.xp)
			if p[3] == "air":
				f.ab = f.w.breite(f.x) * 0.2
				f._start_luft(9.0)
				f.y += 2.5
				f.phi = -0.9
				f.phi_start = f.phi
				f.grab = true
			if p[3] == "sturz":
				f.unverwundbar = 0.0
				f._crash("Von der Welle verschluckt!")
				f.sturz = 1.4
				spiel.unter = 1.0
			f.ereignisse.clear()
			spiel.hud.meldungen.clear()
			spiel._bild_update(10.0)
			if p[3] in ["air", "sturz", "tube"]:
				spiel.set_process(false)
				for k in 20:
					spiel._bild_update(1.0 / 30.0)
		else:
			spiel.zustand = p[1]
	t += 1
	var dauer_b := 30 if p[1] in ["fahrt", "kite"] else 20
	if t == maxi(1, dauer_b - 20):
		# Gischt braucht ein paar gezeichnete Bilder
		RenderingServer.render_loop_enabled = true
	if t >= dauer_b:
		root.get_texture().get_image().save_png("%s/%s.png" % [ziel, p[0]])
		RenderingServer.render_loop_enabled = false
		t = 0
		i += 1
		return i >= plan.size()
	return false
