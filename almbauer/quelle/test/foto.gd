extends SceneTree
## Bildschirmfotos: xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 -s res://test/foto.gd -- /tmp/alm

var ziel := "/tmp/alm"
var spiel
var i := 0
var t := 0
# [Name, Zustand, Ort, Jahreszeit, Wetter, Tagzeit]
var plan := [["titel", "titel", Vector2(-2, 2), 0, "sonne", 0.2], ["hof", "spiel", Vector2(-2, 4), 0, "sonne", 0.25], ["wiese", "spiel", Vector2(-28, -6), 1, "sonne", 0.35],
	["alm", "spiel", Vector2(0, -70), 1, "wolken", 0.3], ["herbst", "spiel", Vector2(20, 14), 2, "sonne", 0.68], ["winter", "spiel", Vector2(0, 2), 3, "schnee", 0.3],
	["gewitter", "spiel", Vector2(-4, -2), 1, "gewitter", 0.4], ["nacht", "spiel", Vector2(-16, 20), 0, "sonne", 0.86], ["tal", "spiel", Vector2(4, 48), 0, "sonne", 0.3],
	["laden", "laden", Vector2(9, 45), 0, "sonne", 0.3], ["buch", "buch", Vector2(0, 0), 0, "sonne", 0.3], ["hilfe", "hilfe", Vector2(0, 0), 0, "sonne", 0.3]]

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		ziel = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ziel)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false

func _process(_d: float) -> bool:
	if spiel == null:
		spiel = load("res://haupt.tscn").instantiate()
		spiel.testlauf = true
		root.add_child(spiel)
		return false
	var p: Array = plan[i]
	if t == 0:
		var a: Alm = Alm.new(3)
		a.tag = p[3] * 4
		a.wetter = p[4]
		a.tagzeit = p[5]
		a.ort = p[2]
		a.habe = {"hund": true, "huette": true, "heinzen": true}
		a.auftrag = 6
		a.heu = 26
		a.trage_heu = 5
		a.lager_milch = 9
		for k in 7:
			a.keller.append(0.0)
		for k in a.felder.size():
			var c: Dictionary = a.felder[k]
			if k % 5 < 2:
				c.gemaeht = true
				c.trocken = (k % 3) / 2.0
		if p[0] in ["alm", "gewitter"]:
			for k in 3:
				a.kuehe[k].ort = a.ort + Vector2(-5 + k * 5, -4 - k)
				a.kuehe[k].ziel = a.kuehe[k].ort
		if p[0] == "winter":
			for k in 3:
				a._in_stall(a.kuehe[k])
		a.hund.ort = a.ort + Vector2(2, 1)
		spiel.a = a
		spiel.hat_stand = true
		spiel.zurueck_zu = "titel"
		spiel.zustand = p[1]
		spiel.baue_welt()
		spiel.welt._schnee = 1.0 if p[3] == 3 else 0.0
		spiel.welt.aktualisiere(2.0)
		spiel._kamera(100.0)
	t += 1
	if t == 4:
		RenderingServer.render_loop_enabled = true
	if t >= 24:
		root.get_texture().get_image().save_png("%s/%s.png" % [ziel, p[0]])
		RenderingServer.render_loop_enabled = false
		t = 0
		i += 1
		return i >= plan.size()
	return false
