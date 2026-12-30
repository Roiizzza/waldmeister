extends SceneTree
## Ein Test-Fahrer spielt alle 20 Level: jedes muss schaffbar sein.

var seite := 1.0

func fahrer(k: Kite, ziele: Array) -> Eingabe:
	var e := Eingabe.new()
	var offen := []
	for z in ziele:
		if Level.wert(k, z[0]) < float(z[1]):
			offen.append(z[0])
	# Ziel zum Ansteuern: nächster Ring oder nächste Muschel
	var p := Vector2(k.x, k.z)
	var ziel = null
	var liste: Array = k.ringe if "ringe" in offen else (k.perlen if "perlen" in offen else [])
	var best := 1e9
	for o in liste:
		var d := p.distance_to(Vector2(o.x, o.z))
		if o.weg <= 0.0 and d < best:
			best = d
			ziel = o
	var nach := Vector2(-seite, 0)
	if ziel:
		var dv := Vector2(ziel.x, ziel.z) - p
		if absf(dv.x) > 12.0:
			seite = -signf(dv.x)
		elif absf(dv.y) > 25.0 and absf(dv.x) < 3.0:
			seite = -seite
		nach = dv
	else:
		if absf(k.x) > 200.0:
			seite = signf(k.x)
		nach = Vector2(-seite * 100.0, -k.z)
	var winkel := clampf(atan2(nach.y, absf(nach.x)), -0.9, 0.9)
	e.stick.x = clampf((-winkel if seite > 0.0 else winkel) / 0.95, -1.0, 1.0)
	e.kite = seite * 0.6
	var nur_fahren: bool = offen.all(func(a): return a == "perlen")
	if not k.luft:
		var takt := fmod(k.zeit, 3.2)
		var springen := not nur_fahren
		if ziel and "ringe" in offen:
			springen = best < 16.0 and best > 7.0 and ziel.h > 3.8
			takt = 0.3 if springen and k.laden < 0.7 else 1.0
		if springen:
			e.a = takt < 0.65
			if takt > 0.3 and takt < 1.2 and not ("ringe" in offen and ziel.h < 6.5):
				e.kite = 0.0
	else:
		e.stick.x = 0.0
		e.kite = 0.05 if k.vy > -2.0 else seite * 0.45
		e.b = "grabs" in offen and k.luft_zeit > 0.3 and k.flugzeit() > 0.5
		if "drehungen" in offen and absf(k.drehung) < 5.7 and k.flugzeit() + k.luft_zeit > 2.0:
			e.stick.x = 1.0
		e.c = "loops" in offen and k.luft_zeit > 0.6 and k.flugzeit() > 1.6
		if "ringe" in offen and ziel:
			e.kite = seite * 0.3
	return e

func _process(_d: float) -> bool:
	var fehler := 0
	for i in Level.LISTE.size():
		var l: Dictionary = Level.LISTE[i]
		var k := Kite.new(FreiMeer.new(l.revier))
		seite = 1.0
		while k.zeit < l.zeit and not Level.geschafft(k, i):
			k.schritt(1.0 / 60.0, fahrer(k, l.ziele))
			k.ereignisse.clear()
		var ok := Level.geschafft(k, i)
		var stand: Array = l.ziele.map(func(z): return Level.zeile(k, z))
		print("%2d %-17s %s nach %3.0f/%d s  %s" % [i + 1, l.name, "OK  " if ok else "NEIN", k.zeit, l.zeit, " | ".join(stand)])
		if not ok:
			fehler += 1
	print("Fehler: %d" % fehler)
	quit()
	return true
