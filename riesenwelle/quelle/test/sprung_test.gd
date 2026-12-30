extends SceneTree
## Ohne Sprungtaste darf nie abgehoben werden. godot --headless -s res://test/sprung_test.gd

func _process(_d: float) -> bool:
	var fehler := 0
	for i in Welle.DATEN.size():
		var f := Surfer.new(Welle.new(i))
		var abgehoben := 0
		# voll die Welle hochfahren und pumpen, aber nie springen
		for n in 3600:
			var e := Eingabe.new()
			e.stick.x = clampf(wrapf((-1.2 if fmod(n / 60.0, 3.0) < 1.5 else 1.0) - f.phi, -PI, PI) * 2.5, -1.0, 1.0)
			e.c = n % 40 < 4
			f.unverwundbar = 9.0
			f.leben = 3
			f.schritt(1.0 / 60.0, e)
			for ev in f.ereignisse:
				if ev[0] == "sprung":
					abgehoben += 1
			f.ereignisse.clear()
		print("Surfen %-13s Absprünge ohne Taste: %d" % [f.w.d.name, abgehoben])
		fehler += abgehoben
	for i in 3:
		var k := Kite.new(FreiMeer.new(i))
		var abgehoben := 0
		for n in 7200:
			var e := Eingabe.new()
			e.stick.x = clampf(angle_difference(k.psi, 0.0 if (n / 1200) % 2 == 0 else PI), -1.0, 1.0)
			e.stick.y = 1.0
			k.schritt(1.0 / 60.0, e)
			if k.luft:
				abgehoben += 1
		print("Kite %-13s Frames in der Luft ohne Taste: %d" % [k.m.d.name, abgehoben])
		fehler += abgehoben
	print("Fehler: %d" % fehler)
	quit()
	return true
