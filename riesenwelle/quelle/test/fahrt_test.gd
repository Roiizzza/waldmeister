extends SceneTree
## Autopilot muss überleben, Nichtstun nicht. godot --headless -s res://test/fahrt_test.gd

func _process(_d: float) -> bool:
	var fehler := 0
	for i in Welle.DATEN.size():
		for modus in ["auto", "tube", "tricks", "nichtstun"]:
			var f := Surfer.new(Welle.new(i))
			var stuerze := {}
			var tubes := 0
			var rx_min := 999.0
			var rx_max := -999.0
			while not f.fertig and f.zeit < 200.0:
				var e := Eingabe.new()
				if modus == "auto":
					e = f.auto()
				elif modus == "tube":
					e = f.auto(0.0)
				elif modus == "tricks":
					e = f.auto(8.0, true)
				f.schritt(1.0 / 60.0, e)
				if f.sturz <= 0.0:
					rx_min = minf(rx_min, f.x - f.w.xp)
					rx_max = maxf(rx_max, f.x - f.w.xp)
				for ev in f.ereignisse:
					if ev[0] == "sturz":
						stuerze[ev[1]] = stuerze.get(ev[1], 0) + 1
					if ev[0] == "tube":
						tubes += 1
				f.ereignisse.clear()
			if modus == "auto" and f.leben <= 0:
				fehler += 1
			if modus == "nichtstun" and f.leben > 0:
				fehler += 1
			print("%-13s %-9s %s nach %.0fs  Punkte %d  Medaille %d  Tubes %d (%.1fs)  Snaps %d  Airs %d  rx %d..%d  %s" % [f.w.d.name, modus, f.grund_, f.zeit, f.punkte, f.medaille(), tubes, f.st.tube, f.st.snaps, f.st.airs, rx_min, rx_max, stuerze])
	print("Fehler: %d" % fehler)
	quit()
	return true
