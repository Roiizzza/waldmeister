extends SceneTree
## Bildschirmfotos (Autopilot fährt):
## xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 -s res://test/foto.gd -- /tmp/pr

var ziel := "/tmp/pr"
var spiel
var i := 0
var t := 0
# [Name, Zustand, Piste, Strecke]
var plan := [["titel", "titel", 0, 0.0], ["wahl", "wahl", 0, 0.0], ["park_start", "fahrt", 0, 96.0], ["park_luft", "fahrt", 0, 214.0],
	["park_pipe", "fahrt", 0, 590.0], ["wald", "fahrt", 1, 300.0], ["eis", "fahrt", 2, 300.0], ["lawine", "fahrt", 3, 560.0], ["rail", "rail", 0, 268.0], ["ergebnis", "ergebnis", 0, 0.0], ["pause", "pause", 0, 0.0], ["spalte", "fahrt", 2, 134.0], ["trick", "trick", 0, 205.0], ["start", "start", 0, 0.0], ["carve", "carve", 1, 140.0]]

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
		match p[1]:
			"fahrt", "rail", "trick", "carve":
				if spiel.nr != p[2] or spiel.f.s > p[3] or spiel.zustand != "fahrt":
					spiel.starte(p[2])
				var f: Fahrer = spiel.f
				# Autopilot bis kurz vor die Stelle vorrechnen
				while f.s < p[3] - 6.0 and not f.fertig:
					f.schritt(1.0 / 60.0, f.auto())
				f.ereignisse.clear()
				spiel.hud.meldungen.clear()
				if p[1] == "rail":
					var r: Dictionary = spiel.piste.rails[3]
					f.rail = r
					f.luft = false
					f.sturz = 0.0
					f.s = r.s + 3.0
					f.x = r.x
					f.vs = 14.0
					f.kurs = 0.0
				for r in spiel.rivalen:
					var rf: Fahrer = r.f
					while rf.s < f.s + 4.0 + spiel.rivalen.find(r) * 3.0 and not rf.fertig:
						rf.schritt(1.0 / 60.0, rf.auto())
				if p[1] == "carve":
					f.neigung = 0.95
					f.kante = 0.9
					f.vs = 20.0
					f.kurs = 0.35
					f.vx = 7.0
				if p[1] == "trick":
					f.luft = true
					f.luftzeit = 0.5
					f.s = 222.0
					f.x = 0.0
					f.y = spiel.piste.grund(f.s) + 4.0
					f.vy = 2.0
					f.vs = 18.0
					f.dreh = 1.9
					f.grab = true
					f.grab_zeit = 0.5
					spiel.grab_anteil = 1.0
					spiel.zustand = "pause"
					spiel._bild_update(10.0)
					spiel.zustand = "fahrt"
					spiel.set_process(false)
				spiel._bild_update(10.0)
			"start":
				spiel.testlauf = false
				spiel.starte(0)
				spiel.countdown = 2.6
				spiel.set_process(true)
			_:
				spiel.zustand = p[1]
	t += 1
	var dauer := 14 if p[1] in ["fahrt", "rail"] else 6
	if p[0] == "park_luft":
		dauer = 22
	if t == dauer - 3:
		RenderingServer.render_loop_enabled = true
	if t >= dauer:
		root.get_texture().get_image().save_png("%s/%s.png" % [ziel, p[0]])
		RenderingServer.render_loop_enabled = false
		t = 0
		i += 1
		return i >= plan.size()
	return false
