extends SceneTree
## Drehen, loslassen: mit genug Flugzeit muss die Landung sauber sein, ohne genug Zeit nicht.

func _versuch(hoehe: float, steig: float, winkel: float, salto: bool) -> String:
	var f := Fahrer.new(Piste.new(0))
	f.p.hinder.clear()
	f.p.rails.clear()
	f.s = 130.0
	f.vs = 14.0
	f.y = f.p.boden(0.0, f.s) + 0.05
	f._abheben(true)
	f.y += hoehe
	f.vy = steig
	var los := false
	var bilder := 0
	while f.luft and bilder < 600:
		var e := Eingabe.new()
		var stand: float = absf(f.salto if salto else f.dreh)
		if stand >= winkel:
			los = true
		if not los:
			if salto:
				e.stick.y = -1.0
			else:
				e.stick.x = 1.0
		f.schritt(1.0 / 90.0, e)
		bilder += 1
	for ev in f.ereignisse:
		if ev[0] == "sturz":
			return "Sturz"
	return "steht"

func _process(_d: float) -> bool:
	var fehler := 0
	for salto in [false, true]:
		for grad in [30, 60, 100, 150, 200, 250, 300, 340]:
			var r := _versuch(3.0, 8.0, deg_to_rad(grad), salto)
			print("%s %3d° losgelassen, viel Luft: %s" % ["Salto " if salto else "Drehung", grad, r])
			if r != "steht":
				fehler += 1
	# halb im Salto, 0,05 s vor dem Boden: das darf nicht mehr gerettet werden
	var f := Fahrer.new(Piste.new(0))
	f.s = 130.0
	f.vs = 14.0
	f._abheben(true)
	f.y = f.p.boden(0.0, f.s) + 0.25
	f.vy = -9.0
	f.salto = deg_to_rad(150)
	for i in 30:
		f.schritt(1.0 / 90.0, Eingabe.new())
	var knapp: bool = f.ereignisse.any(func(ev): return ev[0] == "sturz")
	print("Salto 150° knapp über dem Boden: %s" % ("Sturz (richtig)" if knapp else "gerettet (falsch)"))
	if not knapp:
		fehler += 1
	print("Fehler: %d" % fehler)
	quit(1 if fehler else 0)
	return true
