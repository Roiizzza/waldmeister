extends SceneTree
## Tricks müssen möglich sein, Nichtstun darf nicht zum Ziel führen.

func _process(_d: float) -> bool:
	var fehler := 0
	for i in Piste.DATEN.size():
		for modus in ["nichtstun", "tricks"]:
			var f := Fahrer.new(Piste.new(i))
			var stuerze := {}
			var tricks := 0
			var rails := 0
			var hoechste := 0.0
			while not f.fertig and f.zeit < 300.0:
				var e := Eingabe.new()
				if modus == "tricks":
					e = f.auto()
					for k in f.p.kicker:
						var bis: float = k.s + k.l - f.s
						if not f.luft and f.p.spalten.is_empty() and bis > 0.0 and bis < 7.0 and absf(f.x - k.x) < k.w / 2.0:
							e.a = bis > 1.2
					if f.luft:
						# ein 360er mit kurzem Grab, wenn genug Luft unter dem Brett ist
						var h: float = f.y - f.p.grund(f.s)
						hoechste = maxf(hoechste, h)
						if h > 0.9 and f.vy > 1.0 and absf(f.dreh) < 0.1:
							_drehen = true
						if _drehen:
							e.stick.x = 1.0 if f.dreh < TAU - 1.1 else 0.0
							e.b = f.luftzeit > 0.15 and f.luftzeit < 0.55
					else:
						_drehen = false
				f.schritt(1.0 / 60.0, e)
				for ev in f.ereignisse:
					if ev[0] == "sturz":
						stuerze[ev[1]] = stuerze.get(ev[1], 0) + 1
					elif ev[0] == "trick":
						tricks += 1
						if "Grind" in ev[1] or "Slide" in ev[1]:
							rails += 1
				f.ereignisse.clear()
			if modus == "nichtstun" and f.erfolg and i > 0:
				fehler += 1
			print("%-18s %-9s %s  s=%d  Punkte %d  Medaille %d  Tricks %d (Rail %d)  hoch %.1f  %s" % [f.p.d.name, modus, f.grund_, int(f.s), f.punkte, f.medaille(), tricks, rails, hoechste, stuerze])
	print("Fehler: %d" % fehler)
	quit(1 if fehler else 0)
	return true

var _drehen := false
