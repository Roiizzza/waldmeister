extends SceneTree
## Ganzes Rennen über die echte Spielszene (ohne Bild): godot --headless -s res://test/rennen_test.gd

var spiel
var i := 0
var bilder := 0

func _process(_d: float) -> bool:
	if spiel == null:
		spiel = load("res://haupt.tscn").instantiate()
		spiel.testlauf = true
		root.add_child(spiel)
		spiel.set_process(false)
		return false
	spiel.starte(i)
	bilder = 0
	while spiel.zustand != "ergebnis" and bilder < 9000:
		spiel._process(1.0 / 30.0)
		bilder += 1
	var f: Fahrer = spiel.f
	var andere := []
	for r in spiel.rivalen:
		andere.append("%s s=%d %.0fs" % [r.name, int(r.f.s), r.f.endzeit])
	print("%-18s %s  Platz %d  %.0fs  Punkte %d  | %s" % [f.p.d.name, f.grund_, f.platz, f.zeit, f.punkte, ", ".join(andere)])
	i += 1
	if i >= Piste.DATEN.size():
		quit()
		return true
	return false
