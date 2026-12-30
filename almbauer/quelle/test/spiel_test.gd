extends SceneTree
## Ein Test-Bauer spielt vom ersten Schnitt bis zur Meisteralm. godot --headless -s res://test/spiel_test.gd

var a: Alm
var taste := false
var letzte_art := ""
var fehler := 0

func geh(ziel: Vector2, e: Eingabe) -> void:
	var d := ziel - a.ort
	# um Gebäude herum
	for h in Land.HINDERNISSE:
		var m := Vector2(h.x, h.y)
		var zu := m - a.ort
		if zu.length() < h.z + 1.2 and zu.normalized().dot(d.normalized()) > 0.5 and ziel.distance_to(m) > h.z + 1.0:
			var quer := Vector2(-zu.y, zu.x).normalized()
			if quer.dot(d) < 0.0:
				quer = -quer
			d = quer
	var r := d.normalized()
	e.lauf = Vector2(r.x, -r.y)

func druecke(e: Eingabe) -> void:
	taste = not taste
	e.tun = taste

func bauer() -> Eingabe:
	var e := Eingabe.new()
	var ang: String = a.angebot()[0]
	if a.bahn.mit:
		return e
	var art: String = a.AUFTRAEGE[a.auftrag][1] if a.auftrag < a.AUFTRAEGE.size() else ""
	# Händler: was wollen wir als Nächstes?
	var wunsch := ""
	var liste := ["kraxe", "sense", "kessel", "hund", "heinzen", "stall1", "kuh", "melk", "keller", "bahn", "stand", "maeher", "wagen", "huette", "stall2", "kuh"]
	if art == "kuehe" or a.kuehe.size() < 4 and a.auftrag > 6:
		liste = ["kuh", "stall1", "stall2"]
	elif art == "hat_hund":
		liste = ["hund"]
	elif art == "hat_stall1":
		liste = ["stall1"]
	elif art == "profi":
		liste = ["keller", "melk"]
	for id in liste:
		if a.habe.has(id) or (id == "kuh" and (a.kuehe.size() >= mini(12, a.stall_platz()))):
			continue
		for w in a.WAREN:
			if w[0] == id and a.kann_kaufen(w) == "":
				wunsch = id
		break
	if a.auftrag < 5:
		wunsch = ""
	# im Winter alle Kühe im Stall; sonst draußen
	var draussen := a.kuehe.filter(func(k): return not k.stall)
	var voll: int = a._naechste_kuh(func(k): return k.milch >= 2.0)
	var trocken := a._naechste_zelle(func(c): return c.gemaeht and c.trocken >= 1.0)
	var reif := a._naechste_zelle(func(c): return not c.gemaeht and c.gras > 0.6)
	var nass := a._naechste_zelle(func(c): return c.gemaeht and c.trocken < 1.0)

	if art == "oben":
		# rufen und hinaufführen
		var fern := draussen.filter(func(k): return k.folgt <= 1.0)
		if a.im_stall() > 0 and not a.winter():
			geh(Land.STALL_TOR + Vector2(0, 1.5), e)
			if ang == "auslassen":
				druecke(e)
		elif not fern.is_empty() and a.auf_alm() < 3:
			geh(fern[0].ort, e)
			e.ruf = a.ort.distance_to(fern[0].ort) < 8.0 and fmod(a.zeit, 1.0) < 0.5
		else:
			geh(Vector2(Land.weg_x(a.ort.y - 8.0), maxf(-76.0, a.ort.y - 8.0)), e)
		return e
	if art == "alle_stall" or (a.jahreszeit() == 2 and not draussen.is_empty()):
		var fern := draussen.filter(func(k): return k.folgt <= 1.0)
		if not fern.is_empty():
			geh(fern[0].ort, e)
			e.ruf = a.ort.distance_to(fern[0].ort) < 10.0 and fmod(a.zeit, 1.0) < 0.5
		else:
			var zurueck := draussen.filter(func(k): return k.ort.distance_to(a.ort) > 14.0)
			if zurueck.is_empty():
				geh(Land.STALL_TOR + Vector2(0, 1.0), e)
		return e
	if not a.depot.is_empty():
		geh(Land.MARKT, e)
		if ang == "verkaufen":
			druecke(e)
		return e
	if wunsch != "":
		geh(Land.HAENDLER, e)
		if ang == "laden":
			a.kaufe(wunsch)
		return e
	if a.trage_heu >= a.heu_platz() or (a.trage_heu > 0 and trocken == Vector2.INF):
		geh(Land.STADEL, e)
		return e
	if a.trage_milch >= a.milch_platz() - 3 or (a.trage_milch > 0 and voll < 0):
		geh(Land.SENNEREI, e)
		return e
	# Käse ins Tal
	if not a.bahn.faehrt and (a.keller.size() >= mini(a.bahn_platz(), 6) or (art in ["verschickt", "verkauft"] and a.keller.size() >= 2) or a.bahn.ladung.size() > 0):
		if a.bahn.seite == 1:
			geh(Land.BAHN_HOF, e)
			if ang == "holen":
				druecke(e)
		else:
			geh(Land.BAHN_HOF, e)
			if ang in ["verladen", "schicken"]:
				druecke(e)
			elif ang == "mitfahren":
				geh(Land.STADEL, e)
		return e
	if voll >= 0 and (art in ["gemolken", "kaese", "einnahmen", "kuehe", ""] or a.kuehe[voll].milch >= 3.0):
		geh(a.kuehe[voll].ort, e)
		if ang == "melken":
			e.lauf = Vector2.ZERO
			e.tun = true
		return e
	var mag_heu := a.heu < a.kuehe.size() * 6 or art in ["gemaeht", "eingefahren", "heu"]
	if mag_heu and trocken != Vector2.INF:
		geh(trocken, e)
		return e
	if mag_heu and reif != Vector2.INF and a.st.gemaeht - a.st.eingefahren < a.heu_platz() + 6:
		geh(reif, e)
		if ang == "maehen" and a.ort.distance_to(reif) < 2.0:
			e.lauf = Vector2.ZERO
			e.tun = true
		return e
	if mag_heu and nass != Vector2.INF:
		geh(nass, e)
		if ang == "wenden" and a.ort.distance_to(nass) < 2.0:
			e.lauf = Vector2.ZERO
			e.tun = true
		return e
	if voll >= 0:
		geh(a.kuehe[voll].ort, e)
		if ang == "melken":
			e.lauf = Vector2.ZERO
			e.tun = true
		return e
	geh(Land.SENNEREI + Vector2(5, 3), e)
	return e

func pruefe(name_: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FEHL", name_])
	if not ok:
		fehler += 1

func _process(_d: float) -> bool:
	a = Alm.new(7)
	var dt := 1.0 / 30.0
	var stufe := -1
	while a.zeit < 4.0 * 3600.0 and not a.fertig:
		a.schritt(dt, bauer())
		a.ereignisse.clear()
		if a.auftrag != stufe:
			stufe = a.auftrag
			print("%6.1f min  Auftrag %2d  Geld %5d  Kühe %2d  Käse %3d  Heu %3d  J%d %s" % [a.zeit / 60.0, stufe, a.geld, a.kuehe.size(), a.st.kaese, a.heu, a.jahr(), a.ZEITEN[a.jahreszeit()]])
	pruefe("Finale erreicht (Auftrag %d/%d nach %.0f min)" % [a.auftrag, a.AUFTRAEGE.size(), a.zeit / 60.0], a.fertig)
	print("Abtriebe %d, eingenommen %d, Ausrüstung %s" % [a.st.abtriebe, a.st.einnahmen, a.habe.keys()])
	# Speichern und Laden ergibt denselben Stand
	var b := Alm.new(1)
	var c := ConfigFile.new()
	c.set_value("s", "stand", a.stand())
	var c2 := ConfigFile.new()
	c2.parse(c.encode_to_text())
	b.lade(c2.get_value("s", "stand"))
	pruefe("Speichern/Laden", b.geld == a.geld and b.kuehe.size() == a.kuehe.size() and b.auftrag == a.auftrag and b.habe.size() == a.habe.size())
	for i in 300:
		b.schritt(dt, Eingabe.new())
	pruefe("geladener Stand läuft weiter", b.zeit > a.zeit)
	print("Fehler: %d" % fehler)
	quit()
	return true
