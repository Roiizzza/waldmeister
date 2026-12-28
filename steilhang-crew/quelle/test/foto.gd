extends SceneTree
## Bildschirmfotos aller Ansichten (Autopilot spielt):
## xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 -s res://test/foto.gd -- /tmp/fotos

var ziel := "/tmp/fotos"
var spiel
var plan: Array = []
var i := 0
var t := 0

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		ziel = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ziel)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	plan = [["titel", "", 5], ["basis", "", 5], ["job", "faellen", 40], ["job", "faellen2", 110], ["job", "seilkran", 250], ["job", "verladen", 200], ["job", "truck", 300], ["job", "heli", 260], ["job", "sumpf", 30], ["job", "sumpf2", 170], ["pause", "", 5], ["bericht", "", 5], ["hilfe", "", 5], ["saisonende", "", 5]]

func _process(_d: float) -> bool:
	if spiel == null:
		spiel = load("res://haupt.tscn").instantiate()
		root.add_child(spiel)
		spiel.testlauf = true
		spiel.stand.neu()
		return false
	var p: Array = plan[i]
	if t == 0:
		match p[0]:
			"titel", "basis", "bericht", "hilfe", "saisonende":
				if p[0] == "bericht":
					spiel.bericht = {"grund": "Ladung voll – starke Schicht!", "sterne": 3, "holz": 11.9, "lohn": 2059, "kosten": 400, "rivalen": [14.2, 16.0, 9.1]}
				spiel.zustand = p[0]
			"job":
				if not p[1].ends_with("2"):
					spiel.starte(p[1])
			"pause":
				spiel.zustand = "pause"
	t += 1
	if t == p[2] - 2:
		RenderingServer.render_loop_enabled = true
	if t >= p[2]:
		var name_: String = p[1] if p[1] != "" else p[0]
		root.get_texture().get_image().save_png("%s/%s.png" % [ziel, name_])
		RenderingServer.render_loop_enabled = false
		t = 0
		i += 1
		return i >= plan.size()
	return false
