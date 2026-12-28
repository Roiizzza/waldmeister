extends SceneTree
## Autopilot fährt das Rennen und speichert Bilder: godot -s res://test/foto.gd -- <ordner>
var spiel
var bild := 0
var ordner := "/tmp"
const DT := 1.0 / 30.0

func _initialize() -> void:
	ordner = OS.get_cmdline_user_args()[0]
	spiel = load("res://haupt.tscn").instantiate()
	spiel.test_steuerung = autopilot
	root.add_child(spiel)

func autopilot() -> Array:
	var p: Physik = spiel.physik
	var s := -p.pos.z
	var i: int = mini(spiel.naechstes_tor, Strecke.TORE.size() - 1)
	var z := Strecke.tor_ort(i)
	if z.z > p.pos.z - 3.0:
		z = Vector3(Strecke.mitte(s + 30.0), 4.0, -s - 30.0)
	var soll := atan2(-(z.x - p.pos.x), -(z.z - p.pos.z))
	var lenk := clampf(-wrapf(soll - p.gier, -PI, PI) * 2.5, -1.0, 1.0)
	var hoehe := maxf(1.2, z.y - 1.0)
	var schwebe := 1.0 / (Physik.SCHUB_MAX * (1.0 - Physik.DRUCKVERLUST * p.pos.y))
	var gas := clampf(schwebe + (hoehe - p.pos.y) * 0.07 - p.vel.y * 0.06, 0.2, 1.0)
	return [Vector2(lenk, 0.85), gas]

func _process(_d: float) -> bool:
	bild += 1
	var headless := DisplayServer.get_name() == "headless"
	if bild == 40:
		_foto("menue")
		spiel._knopf("rennen")
	# Nur die Bilder vor einem Foto zeichnen (braucht --fixed-fps)
	RenderingServer.render_loop_enabled = [40, 250, 520, 800, 836, 846].any(func(n): return n - bild >= 0 and n - bild < 4)
	if headless:
		if spiel.zustand == "ende" or bild > 30000:
			print("Ergebnis: Platz %d, %.1f s, Tore %d/12, Zustand %s" % [spiel.platz, spiel.uhr, spiel.tor_zahl, spiel.zustand])
			return true
		return false
	for n in [[250, "fahrt1"], [520, "fahrt2"], [800, "fahrt3"]]:
		if bild == n[0]:
			_foto(n[1])
	if bild == 820:
		spiel.physik.starte_trick("delfin")
	if bild == 9999:
		spiel.physik.pos.y = 9.0
		spiel.physik.starte_trick("salto")
	if bild == 836:
		_foto("salto")  # zeigt den Delfinsprung
	if bild == 840:
		spiel.zustand = "ende"
		spiel.sterne = 2
	if bild == 846:
		_foto("ende")
		return true
	return false

func _foto(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [ordner, n])
	print("Foto ", n, " s=", -spiel.physik.pos.z, " y=", spiel.physik.pos.y, " tore=", spiel.tor_zahl, " platz=", spiel.platz)
