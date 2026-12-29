extends SceneTree
## Jede Strecke muss zu schaffen sein:  godot --headless -s res://test/fahrt_test.gd

func _process(_d: float) -> bool:
	var fehler := 0
	for i in Piste.DATEN.size():
		var f := Fahrer.new(Piste.new(i))
		var stuerze := []
		while not f.fertig and f.zeit < 300.0:
			f.schritt(1.0 / 60.0, f.auto())
			for ev in f.ereignisse:
				if ev[0] == "sturz":
					stuerze.append("%d:%s" % [int(f.s), ev[1]])
			f.ereignisse.clear()
		fehler += 0 if f.erfolg else 1
		print("%s %-18s %s  s=%d/%d  %.0fs  Punkte %d  Medaille %d  %s" % ["OK  " if f.erfolg else "FEHL", f.p.d.name, f.grund_, int(f.s), int(f.p.laenge), f.zeit, f.punkte, f.medaille(), stuerze])
	print("Fehler: %d" % fehler)
	quit(1 if fehler else 0)
	return true
