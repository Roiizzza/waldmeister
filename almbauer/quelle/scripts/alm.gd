class_name Alm
extends RefCounted
## Die ganze Simulation: Zeit, Wetter, Wiesen, Herde, Käse, Seilbahn, Handel, Aufträge.

const TAG := 70.0                 # Sekunden pro Tag
const TAGE_JE_ZEIT := 4           # Tage pro Jahreszeit
const ZEITEN := ["Frühling", "Sommer", "Herbst", "Winter"]
const WETTER := {"sonne": "Sonnig", "wolken": "Bewölkt", "regen": "Regen", "gewitter": "Gewitter", "nebel": "Nebel", "schnee": "Schneefall"}
const ZELLE := 4.0
const NAMEN := ["Resi", "Vroni", "Zenzi", "Liesl", "Burgi", "Gretl", "Fanni", "Mitzi", "Traudl", "Kathi", "Rosl", "Hanni", "Loni", "Annerl", "Sefa", "Stasi"]

## Ausrüstung beim Händler: id, Name, Preis, Text, Voraussetzung
const WAREN := [
	["kuh", "Neue Kuh", 130, "Mehr Milch. Braucht Platz im Stall.", ""],
	["kraxe", "Kraxe", 80, "Du trägst 12 statt 6 Heuballen.", ""],
	["sense", "Gute Sense", 110, "Mähen geht doppelt so schnell.", ""],
	["hund", "Hütehund", 220, "Holt Kühe zu dir und vertreibt den Wolf.", ""],
	["heinzen", "Heinzen", 150, "Heu auf Gestellen: Regen macht nichts mehr nass.", ""],
	["kessel", "Kupferkessel", 260, "Käse wird doppelt so schnell fertig.", ""],
	["huette", "Almhütte", 260, "Unterstand: die Kühe oben sind vor Gewitter sicher.", ""],
	["stall1", "Stall ausbauen", 450, "Platz für 10 Kühe.", ""],
	["keller", "Käsekeller", 420, "Lagernder Käse reift und wird mehr wert.", ""],
	["bahn", "Große Seilbahn", 520, "Trägt 16 Laibe und fährt schneller.", ""],
	["melk", "Melkstand", 480, "Kühe im Stall melken sich fast von selbst.", ""],
	["wagen", "Heuwagen", 380, "Du fährst 24 Ballen auf einmal.", "kraxe"],
	["maeher", "Motormäher", 560, "Mäht breit und blitzschnell.", "sense"],
	["stand", "Marktstand", 650, "Käse im Tal wird von selbst verkauft.", ""],
	["stall2", "Großstall", 1000, "Platz für 14 Kühe.", "stall1"],
]

## Aufträge: Titel, Art, Zielwert, Belohnung, Hinweis
const AUFTRAEGE := [
	["Mähe 6 Stück Wiese", "gemaeht", 6, 30, "Geh in die Wiese und halte MÄHEN."],
	["Bring 6 Ballen in den Stadel", "eingefahren", 6, 40, "Warte, bis das Heu gelb ist, lauf darüber, dann zum Stadel. WENDEN trocknet schneller."],
	["Melke 6 Liter Milch", "gemolken", 6, 40, "Geh zu einer Kuh mit Milchtropfen und halte MELKEN. Dann zur Sennerei."],
	["Mach 2 Laibe Käse", "kaese", 2, 50, "Bring Milch zur Sennerei. 3 Liter ergeben 1 Laib."],
	["Schick 2 Laibe ins Tal", "verschickt", 2, 40, "An der Seilbahn beim Hof VERLADEN, dann LOSSCHICKEN."],
	["Verkauf Käse im Tal", "verkauft", 1, 50, "Am Markt unten VERKAUFEN. Mit der Seilbahn kannst du mitfahren."],
	["Kauf etwas beim Händler", "gekauft", 1, 40, "Der Händler steht im Tal neben dem Markt."],
	["Treib 3 Kühe auf die Alm", "oben", 3, 80, "RUF die Kühe und geh den Weg hinauf bis zur Alm."],
	["Lager 20 Ballen im Stadel", "heu", 20, 80, "Für den Winter brauchst du Vorrat."],
	["Hol dir eine 4. Kuh", "kuehe", 4, 60, "Kühe gibt es beim Händler."],
	["Alle Kühe zugleich in den Stall", "alle_stall", 1, 100, "RUF sie und führ sie zum Stalltor."],
	["Mach 12 Laibe Käse", "kaese", 12, 100, "Volle Kühe auf guter Weide geben viel Milch."],
	["Nimm 600 Gulden ein", "einnahmen", 600, 120, "Verkauf deinen Käse."],
	["Kauf einen Hütehund", "hat_hund", 1, 80, "Mit der Taste HUND treibt er die Kühe."],
	["6 Kühe im Stall und auf der Weide", "kuehe", 6, 150, "Die Herde wächst."],
	["Bau den Stall aus", "hat_stall1", 1, 150, "Beim Händler."],
	["Mach 40 Laibe Käse", "kaese", 40, 200, "Kupferkessel und Melkstand helfen."],
	["Überstehe den ersten Winter", "jahr", 2, 250, "Sorg für genug Heu."],
	["Nimm 3000 Gulden ein", "einnahmen", 3000, 300, "Gereifter Käse bringt mehr."],
	["10 Kühe", "kuehe", 10, 300, "Eine stattliche Herde."],
	["Bau Käsekeller und Melkstand", "profi", 2, 300, "Beim Händler."],
	["Meisteralm: 12 Kühe", "kuehe", 12, 300, "Fast geschafft."],
	["Meisteralm: 6500 Gulden eingenommen", "einnahmen", 6500, 1000, "Dann kommt die Prämierung."],
]

var zeit := 0.0                  # gesamte Spielzeit in Sekunden
var tagzeit := 0.12              # 0 Morgen .. 1 Ende der Nacht
var tag := 0                     # fortlaufend
var wetter := "sonne"
var naechstes := "sonne"
var wetter_rest := 45.0
var wind := 0.3
var blitz_in := 4.0

var ort := Vector2(-2, 2)
var blick := 0.0                 # Richtung (Winkel, 0 = bergauf)
var tempo := 0.0
var geld := 60
var heu := 4                     # Ballen im Stadel
var trage_heu := 0
var trage_milch := 0
var lager_milch := 0             # in der Sennerei
var keller: Array = []           # Laibe: Reifealter in Sekunden
var kaese_t := 0.0
var bahn := {"seite": 0, "t": 0.0, "faehrt": false, "ladung": [], "mit": false}  # seite 0 Hof, 1 Tal
var depot: Array = []            # Laibe im Tal
var habe := {}
var felder: Array = []           # Zellen: {x,z,gras,gemaeht,trocken}
var weide: Array = []            # Zellen: {x,z,gras,alm}
var kuehe: Array = []
var hund := {"ort": Vector2(0, 2), "ziel": -1, "t": 0.0}
var wolf := {"da": false, "ort": Vector2.ZERO, "flieht": 0.0}
var auftrag := 0
var fertig := false              # Finale erreicht
var st := {"gemaeht": 0, "eingefahren": 0, "gemolken": 0, "kaese": 0, "verschickt": 0, "verkauft": 0, "gekauft": 0,
	"einnahmen": 0, "alle_stall": 0, "abtriebe": 0}
var ereignisse: Array = []       # nicht gespeichert
var arbeit := 0.0                # Fortschritt der laufenden Tätigkeit 0..1
var arbeit_art := ""
var _tun_war := false
var _ruf_war := false
var _hund_war := false
var rufe := 0.0                  # Ruf-Animation
var _abtrieb_jahr := -1
var _z := RandomNumberGenerator.new()

func _init(saat := 7) -> void:
	_z.seed = saat
	for i in Land.FELDER.size():
		var f: Rect2 = Land.FELDER[i]
		for ix in int(f.size.x / ZELLE):
			for iz in int(f.size.y / ZELLE):
				felder.append({"x": f.position.x + (ix + 0.5) * ZELLE, "z": f.position.y + (iz + 0.5) * ZELLE,
					"gras": _z.randf_range(0.85, 1.0), "gemaeht": false, "trocken": 0.0})
	for r in [Land.HEIMWEIDE, Land.ALM]:
		var g := 7.0
		for ix in int(r.size.x / g):
			for iz in int(r.size.y / g):
				weide.append({"x": r.position.x + (ix + 0.5) * g, "z": r.position.y + (iz + 0.5) * g, "gras": 1.0, "alm": r == Land.ALM})
	for i in 3:
		_neue_kuh(Vector2(18.0 + i * 5.0, 12.0 + (i % 2) * 6.0))

func _neue_kuh(p: Vector2) -> void:
	kuehe.append({"ort": p, "ziel": p, "name": NAMEN[kuehe.size() % NAMEN.size()], "satt": 0.8, "milch": 2.0 if kuehe.size() < 3 else 0.0,
		"folgt": 0.0, "stall": false, "blick": _z.randf() * TAU, "tempo": 0.0, "angst": 0.0, "frisst": false, "pause": 0.0})

# ---------- Abfragen ----------

func jahreszeit() -> int:
	return (tag / TAGE_JE_ZEIT) % 4

func jahr() -> int:
	return tag / (TAGE_JE_ZEIT * 4) + 1

func nacht() -> bool:
	return tagzeit > 0.78

func winter() -> bool:
	return jahreszeit() == 3

func stall_platz() -> int:
	return 14 if habe.has("stall2") else (10 if habe.has("stall1") else 6)

func heu_platz() -> int:
	return 24 if habe.has("wagen") else (12 if habe.has("kraxe") else 6)

func milch_platz() -> int:
	return 30 if habe.has("melk") else 15

func bahn_platz() -> int:
	return 16 if habe.has("bahn") else 6

func preis(alter: float) -> int:
	var p := 34.0
	if habe.has("keller"):
		p *= 1.0 + 0.6 * clampf(alter / (TAG * 4.0), 0.0, 1.0)
	if winter():
		p *= 1.2
	return int(roundf(p))

func im_stall() -> int:
	return kuehe.filter(func(k): return k.stall).size()

func auf_alm() -> int:
	return kuehe.filter(func(k): return not k.stall and Land.ALM.grow(6).has_point(k.ort)).size()

func kann_kaufen(w: Array) -> String:
	var id: String = w[0]
	if id == "kuh":
		if kuehe.size() >= stall_platz():
			return "Stall voll"
	elif habe.has(id):
		return "Gekauft"
	if w[4] != "" and not habe.has(w[4]):
		for o in WAREN:
			if o[0] == w[4]:
				return "Erst: " + o[1]
	if geld < kosten(w):
		return "Zu teuer"
	return ""

func kosten(w: Array) -> int:
	if w[0] == "kuh":
		return int(w[2]) + maxi(0, kuehe.size() - 3) * 25
	return int(w[2])

func kaufe(id: String) -> bool:
	for w in WAREN:
		if w[0] == id and kann_kaufen(w) == "":
			geld -= kosten(w)
			if id == "kuh":
				_neue_kuh(Vector2(Land.HAENDLER.x + _z.randf_range(-3, 3), Land.HAENDLER.y - 6.0))
				kuehe[-1].folgt = 30.0
				melde("text", "%s gehört jetzt zur Herde. Führ sie hinauf!" % kuehe[-1].name)
			else:
				habe[id] = true
				melde("text", "Gekauft: %s" % w[1])
				if id == "hund":
					hund.ort = ort
			st.gekauft += 1
			melde("muenze")
			return true
	return false

func stand_wert(art: String) -> int:
	match art:
		"oben": return auf_alm()
		"heu": return heu
		"kuehe": return kuehe.size()
		"jahr": return jahr()
		"hat_hund": return 1 if habe.has("hund") else 0
		"hat_stall1": return 1 if habe.has("stall1") else 0
		"profi": return int(habe.has("keller")) + int(habe.has("melk"))
	return st[art]

## wohin der aktuelle Auftrag zeigt (für den Pfeil)
func auftrag_ziel() -> Vector2:
	if auftrag >= AUFTRAEGE.size():
		return Vector2.INF
	match AUFTRAEGE[auftrag][1]:
		"gemaeht":
			return _naechste_zelle(func(c): return not c.gemaeht and c.gras > 0.6)
		"eingefahren", "heu":
			if trage_heu > 0:
				return Land.STADEL
			var p := _naechste_zelle(func(c): return c.gemaeht and c.trocken >= 1.0)
			return p if p != Vector2.INF else _naechste_zelle(func(c): return c.gemaeht or c.gras > 0.6)
		"gemolken":
			var k := _naechste_kuh(func(c): return c.milch >= 1.0)
			return kuehe[k].ort if k >= 0 else Vector2.INF
		"kaese":
			if trage_milch > 0:
				return Land.SENNEREI
			var k := _naechste_kuh(func(c): return c.milch >= 1.0)
			return kuehe[k].ort if k >= 0 else Land.SENNEREI
		"verschickt":
			return Land.BAHN_HOF
		"verkauft", "einnahmen":
			if not depot.is_empty():
				return Land.MARKT
			return Land.BAHN_HOF
		"gekauft", "kuehe", "hat_hund", "hat_stall1", "profi":
			return Land.HAENDLER
		"oben":
			return Vector2(0, -74)
		"alle_stall":
			return Land.STALL_TOR
	return Vector2.INF

func _naechste_zelle(filter: Callable) -> Vector2:
	var best := Vector2.INF
	var d := 1e9
	for c in felder:
		if filter.call(c):
			var p := Vector2(c.x, c.z)
			var a := ort.distance_to(p)
			if a < d:
				d = a
				best = p
	return best

func _naechste_kuh(filter: Callable) -> int:
	var best := -1
	var d := 1e9
	for i in kuehe.size():
		if filter.call(kuehe[i]):
			var a := ort.distance_to(kuehe[i].ort)
			if a < d:
				d = a
				best = i
	return best

## Was die große Taste gerade tun würde: [Art, Beschriftung]
func angebot() -> Array:
	if bahn.mit:
		return ["", ""]
	var hier := 1 if ort.distance_to(Land.BAHN_TAL) < 5.0 else (0 if ort.distance_to(Land.BAHN_HOF) < 4.5 else -1)
	if ort.distance_to(Land.HAENDLER) < 4.5:
		return ["laden", "HÄNDLER"]
	if ort.distance_to(Land.MARKT) < 4.5 and not depot.is_empty():
		return ["verkaufen", "VERKAUFEN"]
	if hier >= 0:
		if bahn.faehrt:
			return ["", ""]
		if bahn.seite != hier:
			return ["holen", "GONDEL HOLEN"]
		if hier == 0 and not keller.is_empty() and bahn.ladung.size() < bahn_platz():
			return ["verladen", "VERLADEN"]
		if hier == 0 and not bahn.ladung.is_empty():
			return ["schicken", "LOSSCHICKEN"]
		return ["mitfahren", "MITFAHREN"]
	if ort.distance_to(Land.HAUS) < 5.5 and nacht():
		return ["schlafen", "SCHLAFEN"]
	if ort.distance_to(Land.STALL_TOR) < 3.0 and im_stall() > 0 and not winter():
		return ["auslassen", "STALL AUF"]
	var k := _naechste_kuh(func(c): return c.milch >= 1.0)
	if k >= 0 and ort.distance_to(kuehe[k].ort) < (5.0 if kuehe[k].stall else 2.8):
		return ["melken", "MELKEN"]
	if Land.in_feld(ort):
		var m := _zellen_um(ort, 4.2 if habe.has("maeher") else 2.8)
		for c in m:
			if not c.gemaeht and c.gras > 0.6:
				return ["maehen", "MÄHEN"]
		for c in m:
			if c.gemaeht and c.trocken < 1.0:
				return ["wenden", "WENDEN"]
	return ["", ""]

func _zellen_um(p: Vector2, r: float) -> Array:
	return felder.filter(func(c): return p.distance_to(Vector2(c.x, c.z)) < r)

func melde(art: String, t := "") -> void:
	ereignisse.append([art, t])

# ---------- Ablauf ----------

func schritt(dt: float, e: Eingabe) -> void:
	zeit += dt
	_uhr(dt)
	_wetter(dt)
	_spieler(dt, e)
	_taetigkeit(dt, e)
	_abgeben()
	_wiesen(dt)
	_herde(dt)
	_hund(dt, e)
	_wolf(dt)
	_sennerei(dt)
	_seilbahn(dt)
	_auftraege()

func _uhr(dt: float) -> void:
	tagzeit += dt / TAG
	if tagzeit >= 1.0:
		tagzeit -= 1.0
		_neuer_tag()

func _neuer_tag() -> void:
	var vorher := jahreszeit()
	tag += 1
	var j := jahreszeit()
	if j != vorher:
		melde("zeit", ZEITEN[j] + (" im Jahr %d" % jahr() if j == 0 else ""))
		if j == 2:
			melde("text", "Herbst: Bring die Kühe von der Alm in den Stall – Almabtrieb!")
		if j == 3:
			melde("text", "Winter: Die Kühe fressen Heu im Stall.")
			# wer noch draußen ist, wird heimgeholt (ohne Festschmuck)
			for k in kuehe:
				if not k.stall:
					_in_stall(k)
			for c in felder:
				c.gemaeht = false
				c.gras = 0.1
		if j == 0:
			for c in felder:
				c.gras = 0.45
			for c in weide:
				c.gras = 0.9
			for k in kuehe:
				k.stall = false
				k.ort = Vector2(_z.randf_range(18, 38), _z.randf_range(8, 24))
				k.ziel = k.ort

func _wetter(dt: float) -> void:
	wetter_rest -= dt
	if wetter_rest <= 0.0:
		wetter = naechstes
		wetter_rest = _z.randf_range(28.0, 55.0) * (0.6 if wetter == "gewitter" else 1.0)
		naechstes = _wuerfle_wetter()
		if wetter == "gewitter":
			melde("text", "Gewitter! Kühe in den Stall oder unter die Almhütte.")
			melde("donner")
	var ziel: float = {"sonne": 0.25, "wolken": 0.45, "regen": 0.6, "gewitter": 1.0, "nebel": 0.1, "schnee": 0.5}[wetter]
	wind = move_toward(wind, ziel, dt * 0.15)
	if wetter == "gewitter":
		blitz_in -= dt
		if blitz_in <= 0.0:
			blitz_in = _z.randf_range(3.0, 8.0)
			melde("blitz")

func _wuerfle_wetter() -> String:
	var w := _z.randf()
	if winter():
		return "schnee" if w < 0.45 else ("sonne" if w < 0.75 else "wolken")
	if w < 0.45:
		return "sonne"
	if w < 0.65:
		return "wolken"
	if w < 0.8:
		return "regen"
	if w < 0.9:
		return "nebel"
	return "gewitter" if tag > 2 else "wolken"

func _spieler(dt: float, e: Eingabe) -> void:
	rufe = maxf(0.0, rufe - dt)
	if e.ruf and not _ruf_war and not bahn.mit:
		rufe = 0.8
		melde("ruf")
		var n := 0
		for k in kuehe:
			if not k.stall and ort.distance_to(k.ort) < 24.0:
				k.folgt = 25.0
				k.angst = 0.0
				n += 1
		if n == 0:
			melde("text", "Keine Kuh in Hörweite.")
	_ruf_war = e.ruf
	if bahn.mit:
		tempo = 0.0
		return
	var l := e.lauf.limit_length(1.0)
	var wunsch := Vector2(l.x, -l.y)
	var v := 8.2
	if habe.has("wagen") and trage_heu > 0:
		v = 7.4
	elif trage_heu > 6:
		v = 7.0
	# bergauf wird man langsamer
	var steig := Land.hoehe(ort.x + wunsch.x, ort.y + wunsch.y) - Land.hoehe(ort.x, ort.y)
	v *= clampf(1.0 - steig * 0.55, 0.55, 1.15)
	if arbeit_art != "":
		v *= 0.45
	tempo = move_toward(tempo, v * wunsch.length(), dt * 40.0)
	if wunsch.length() > 0.05:
		blick = atan2(wunsch.x, -wunsch.y)
		ort += wunsch.normalized() * tempo * dt
	for h in Land.HINDERNISSE:
		var m := Vector2(h.x, h.y)
		var d := ort.distance_to(m)
		if d < h.z and d > 0.01:
			ort = m + (ort - m) / d * h.z
	ort.x = clampf(ort.x, Land.MIN_X, Land.MAX_X)
	ort.y = clampf(ort.y, Land.MIN_Z, Land.MAX_Z)

func _taetigkeit(dt: float, e: Eingabe) -> void:
	var a := angebot()
	var art: String = a[0]
	var neu := e.tun and not _tun_war
	_tun_war = e.tun
	if neu:
		match art:
			"laden":
				melde("laden")
			"verkaufen":
				_verkaufe()
			"holen":
				_fahre(false)
			"verladen":
				keller.sort()
				var n := 0
				while not keller.is_empty() and bahn.ladung.size() < bahn_platz():
					bahn.ladung.append(keller.pop_back())
					n += 1
				melde("text", "%d Laibe verladen" % n)
				melde("plopp")
			"schicken":
				st.verschickt += bahn.ladung.size()
				_fahre(false)
			"mitfahren":
				st.verschickt += bahn.ladung.size() if bahn.seite == 0 else 0
				_fahre(true)
			"schlafen":
				_schlafe()
			"auslassen":
				for k in kuehe:
					if k.stall:
						k.stall = false
						k.ort = Land.STALL_TOR + Vector2(_z.randf_range(-1.5, 1.5), _z.randf_range(0.5, 2.5))
						k.ziel = k.ort
						k.folgt = 20.0
				melde("muh")
	# Tätigkeiten, für die man die Taste hält
	if e.tun and art in ["maehen", "wenden", "melken"]:
		var dauer := 0.9
		if art == "maehen":
			dauer = 0.25 if habe.has("maeher") else (0.45 if habe.has("sense") else 0.9)
		elif art == "melken":
			dauer = 1.3
		if arbeit_art != art:
			arbeit_art = art
			arbeit = 0.0
		arbeit += dt / dauer
		if arbeit >= 1.0:
			arbeit = 0.0
			_fertig_mit(art)
	else:
		arbeit_art = ""
		arbeit = 0.0

func _fertig_mit(art: String) -> void:
	var r := 4.2 if habe.has("maeher") else 2.8
	match art:
		"maehen":
			var zellen := _zellen_um(ort, r).filter(func(c): return not c.gemaeht and c.gras > 0.6)
			zellen.sort_custom(func(a, b): return ort.distance_squared_to(Vector2(a.x, a.z)) < ort.distance_squared_to(Vector2(b.x, b.z)))
			for c in zellen.slice(0, 4 if habe.has("maeher") else 2):
				c.gemaeht = true
				c.trocken = 0.0
				st.gemaeht += 1
			melde("sense")
		"wenden":
			for c in _zellen_um(ort, 4.5):
				if c.gemaeht and c.trocken < 1.0 and wetter not in ["regen", "gewitter", "schnee"]:
					c.trocken = minf(1.0, c.trocken + 0.22)
			melde("sense")
		"melken":
			var k := _naechste_kuh(func(c): return c.milch >= 1.0)
			if k >= 0:
				var n := mini(int(kuehe[k].milch), milch_platz() - trage_milch)
				if n <= 0:
					melde("text", "Kannen voll – ab zur Sennerei!")
					return
				kuehe[k].milch -= n
				trage_milch += n
				st.gemolken += n
				melde("milch", "+%d l von %s" % [n, kuehe[k].name])

## Alles, was von selbst passiert, wenn man an der richtigen Stelle steht
func _abgeben() -> void:
	if bahn.mit:
		return
	# trockenes Heu aufsammeln
	if trage_heu < heu_platz():
		for c in felder:
			if c.gemaeht and c.trocken >= 1.0 and ort.distance_to(Vector2(c.x, c.z)) < 3.0:
				c.gemaeht = false
				c.gras = 0.0
				trage_heu += 1
				melde("plopp")
				if trage_heu >= heu_platz():
					melde("text", "Voll beladen – ab zum Stadel!")
					break
	if trage_heu > 0 and ort.distance_to(Land.STADEL) < 5.0:
		heu += trage_heu
		st.eingefahren += trage_heu
		melde("text", "%d Ballen eingelagert" % trage_heu)
		melde("plopp")
		trage_heu = 0
	if trage_milch > 0 and ort.distance_to(Land.SENNEREI) < 4.8:
		lager_milch += trage_milch
		melde("text", "%d l in die Sennerei" % trage_milch)
		melde("plopp")
		trage_milch = 0

func _verkaufe() -> void:
	if depot.is_empty():
		return
	var summe := 0
	for alter in depot:
		summe += preis(alter)
	var n := depot.size()
	depot.clear()
	geld += summe
	st.einnahmen += summe
	st.verkauft += n
	melde("muenze")
	melde("text", "%d Laibe verkauft: +%d Gulden" % [n, summe])

func _schlafe() -> void:
	# bis zum Morgen vorspulen, die Welt läuft weiter
	var rest := (1.02 - tagzeit) * TAG
	var schritte := int(rest / 0.5) + 1
	for i in schritte:
		zeit += 0.5
		_uhr(0.5)
		_wetter(0.5)
		_wiesen(0.5)
		_herde(0.5)
		_sennerei(0.5)
		_seilbahn(0.5)
	wolf.da = false
	melde("morgen", "Guten Morgen!")

func _wiesen(dt: float) -> void:
	var j := jahreszeit()
	var wuchs: float = [1.3, 1.0, 0.65, 0.0][j]
	var nass := wetter in ["regen", "gewitter"]
	for c in felder:
		if c.gemaeht:
			if nass:
				if not habe.has("heinzen"):
					c.trocken = maxf(0.0, c.trocken - dt / 60.0)
			elif j != 3 and not nacht():
				var sonne: float = {"sonne": 1.0, "wolken": 0.65, "nebel": 0.25, "schnee": 0.0}.get(wetter, 0.5)
				c.trocken = minf(1.0, c.trocken + dt / 34.0 * sonne)
		else:
			c.gras = minf(1.0, c.gras + dt / (TAG * 1.7) * wuchs * (1.3 if nass else 1.0))
	for c in weide:
		c.gras = minf(1.0, c.gras + dt / (TAG * 3.0) * wuchs)

func _zelle_weide(p: Vector2) -> Variant:
	for c in weide:
		if absf(p.x - c.x) <= 3.5 and absf(p.y - c.z) <= 3.5:
			return c
	return null

func _in_stall(k: Dictionary) -> void:
	k.stall = true
	k.folgt = 0.0
	k.angst = 0.0
	var i := kuehe.find(k)
	k.ort = Vector2(Land.STALL.x - 4.0 + (i % 7) * 1.35, Land.STALL.y + 4.4 + (i / 7) * 1.7)
	k.ziel = k.ort
	k.blick = 0.0

func _herde(dt: float) -> void:
	var gewitter := wetter == "gewitter"
	var vorne := ort
	var folgend := 0
	for k in kuehe:
		k.frisst = false
		if k.stall:
			k.tempo = 0.0
			if heu > 0 and k.satt < 0.6:
				heu -= 1
				k.satt = minf(1.0, k.satt + 0.5)
			elif heu <= 0 and k.satt < 0.15 and geld >= 8:
				geld -= 8
				k.satt = minf(1.0, k.satt + 0.5)
				melde("text", "Kein Heu! Vom Nachbarn gekauft (8 Gulden)")
			if habe.has("melk") and k.milch >= 1.0 and lager_milch < 200:
				lager_milch += int(k.milch)
				st.gemolken += int(k.milch)
				k.milch -= int(k.milch)
		else:
			k.angst = maxf(0.0, k.angst - dt)
			if k.folgt > 0.0:
				k.folgt -= dt
				folgend += 1
				var abstand := 2.2 + folgend * 0.5
				var d: float = k.ort.distance_to(vorne)
				if d > abstand:
					var v := clampf((d - abstand) * 2.0, 0.0, 6.6)
					var r: Vector2 = (vorne - k.ort).normalized()
					k.ort += r * v * dt
					k.blick = atan2(r.x, -r.y)
					k.tempo = v
				else:
					k.tempo = 0.0
				if d > 40.0:
					k.folgt = 0.0
				# beim Stalltor geht es hinein
				if k.ort.distance_to(Land.STALL_TOR) < 4.0 and ort.distance_to(Land.STALL_TOR) < 6.0 and ort.y < Land.STALL_TOR.y + 4.0:
					_in_stall(k)
					melde("muh")
					continue
			else:
				_weiden(k, dt, gewitter)
			for h in Land.HINDERNISSE:
				var m := Vector2(h.x, h.y)
				var d: float = k.ort.distance_to(m)
				if d < h.z + 0.6 and d > 0.01:
					k.ort = m + (k.ort - m) / d * (h.z + 0.6)
			# Gewitter ohne Unterstand: die Milch bleibt weg
			if gewitter and not (habe.has("huette") and k.ort.distance_to(Land.ALMHUETTE) < 16.0):
				k.milch = maxf(0.0, k.milch - dt / 25.0)
		# fressen macht satt, satte Kühe geben Milch
		k.satt = maxf(0.0, k.satt - dt / (TAG * 1.5))
		if k.satt > 0.25 and not winter():
			var auf_alm_: bool = not k.stall and Land.ALM.grow(6).has_point(k.ort)
			k.milch = minf(4.0, k.milch + dt / TAG * 2.2 * (1.45 if auf_alm_ else 1.0))
		elif k.satt > 0.25:
			k.milch = minf(4.0, k.milch + dt / TAG * 1.3)
	if not kuehe.is_empty() and im_stall() == kuehe.size() and not winter():
		if st.alle_stall == 0:
			st.alle_stall = 1
		if jahreszeit() == 2 and _abtrieb_jahr != jahr():
			_abtrieb_jahr = jahr()
			st.abtriebe += 1
			var lohn := kuehe.size() * 30
			geld += lohn
			st.einnahmen += lohn
			melde("fanfare")
			melde("text", "ALMABTRIEB! Die Herde ist geschmückt daheim: +%d Gulden" % lohn)

func _weiden(k: Dictionary, dt: float, gewitter: bool) -> void:
	var c: Variant = _zelle_weide(k.ort)
	if c != null and c.gras > 0.08 and not winter():
		if k.satt < 0.98 and not nacht():
			k.frisst = true
			k.satt = minf(1.0, k.satt + dt / 14.0)
			c.gras = maxf(0.0, c.gras - dt / 55.0)
	k.pause -= dt
	if k.pause <= 0.0:
		k.pause = _z.randf_range(3.0, 8.0)
		var weit := 5.0
		if wetter == "nebel":
			weit = 9.0
		if gewitter:
			weit = 11.0
		var neu: Vector2 = k.ort + Vector2(_z.randf_range(-weit, weit), _z.randf_range(-weit, weit))
		# hungrige Kühe suchen die fetteste Stelle ihrer Weide
		var r: Variant = null
		for feld in [Land.HEIMWEIDE, Land.ALM]:
			if feld.grow(6).has_point(k.ort):
				r = feld
		if r != null:
			if k.satt < 0.5:
				var best := 0.15
				for z in weide:
					var p := Vector2(z.x, z.z)
					if r.has_point(p) and p.distance_to(k.ort) < 22.0 and z.gras > best:
						best = z.gras
						neu = p
			neu = neu.clamp(r.position + Vector2.ONE, r.end - Vector2.ONE)
		k.ziel = neu
	var d: float = k.ort.distance_to(k.ziel)
	if d > 0.6 and not (nacht() and not gewitter):
		var v := 2.4 if gewitter else 1.1
		var r2: Vector2 = (k.ziel - k.ort) / d
		k.ort += r2 * v * dt
		k.blick = atan2(r2.x, -r2.y)
		k.tempo = v
		k.frisst = false
	else:
		k.tempo = 0.0

func _hund(dt: float, e: Eingabe) -> void:
	var neu := e.hund and not _hund_war
	_hund_war = e.hund
	if not habe.has("hund"):
		return
	if neu:
		melde("wau")
		hund.ziel = -2
		hund.t = 12.0
	hund.t = maxf(0.0, hund.t - dt)
	var ziel: Vector2 = ort + Vector2(1.5, 1.0)
	if wolf.da and ort.distance_to(wolf.ort) < 45.0:
		ziel = wolf.ort
	elif hund.t > 0.0:
		# der Hund holt die Kühe, die noch nicht folgen
		var k := _naechste_kuh(func(c): return not c.stall and c.folgt <= 2.0 and c.ort.distance_to(ort) < 70.0)
		if k >= 0:
			ziel = kuehe[k].ort
			if hund.ort.distance_to(ziel) < 3.0:
				kuehe[k].folgt = 30.0
				melde("wau")
	var d: float = hund.ort.distance_to(ziel)
	if d > 0.5:
		hund.ort += (ziel - hund.ort) / d * minf(d, 13.0 * dt)

func _wolf(dt: float) -> void:
	if wolf.flieht > 0.0:
		wolf.flieht -= dt
		wolf.ort += Vector2(0, -14.0 * dt)
		if wolf.flieht <= 0.0:
			wolf.da = false
		return
	var draussen := kuehe.filter(func(k): return not k.stall and k.ort.y < -50.0)
	if not wolf.da:
		if nacht() and jahr() >= 1 and tag >= 6 and not draussen.is_empty() and _z.randf() < dt / 25.0:
			wolf.da = true
			wolf.ort = Vector2(_z.randf_range(-30, 30), -100)
			melde("wolf", "Ein Wolf schleicht auf die Alm! Lauf hin und vertreib ihn.")
		return
	if draussen.is_empty() or not nacht():
		wolf.flieht = 2.0
		return
	var k: Dictionary = draussen[0]
	for c in draussen:
		if wolf.ort.distance_to(c.ort) < wolf.ort.distance_to(k.ort):
			k = c
	var d: float = wolf.ort.distance_to(k.ort)
	if d > 1.0:
		wolf.ort += (k.ort - wolf.ort) / d * 2.6 * dt
	else:
		k.milch = 0.0
		k.satt = maxf(0.0, k.satt - 0.4)
		k.ort += Vector2(_z.randf_range(-8, 8), _z.randf_range(3, 9))
		k.ziel = k.ort
		wolf.flieht = 2.0
		melde("text", "Der Wolf hat %s erschreckt. Heute keine Milch." % k.name)
		melde("muh")
	if ort.distance_to(wolf.ort) < 6.0 or (habe.has("hund") and hund.ort.distance_to(wolf.ort) < 2.0):
		wolf.flieht = 2.5
		geld += 15
		melde("text", "Wolf vertrieben! +15 Gulden")

func _sennerei(dt: float) -> void:
	for i in keller.size():
		keller[i] += dt
	if lager_milch >= 3:
		kaese_t += dt / (8.0 if habe.has("kessel") else 16.0)
		if kaese_t >= 1.0:
			kaese_t = 0.0
			lager_milch -= 3
			keller.append(0.0)
			st.kaese += 1
			melde("kaese", "Ein Laib Käse ist fertig")
	else:
		kaese_t = 0.0

func _fahre(mit: bool) -> void:
	bahn.faehrt = true
	bahn.t = 0.0
	bahn.mit = mit
	melde("bahn")

func _seilbahn(dt: float) -> void:
	if not bahn.faehrt:
		return
	if wetter == "gewitter" and not bahn.mit:
		return   # bei Gewitter steht die Bahn
	var dauer := 7.0 if habe.has("bahn") else 11.0
	bahn.t += dt / dauer * (1.0 - 0.3 * wind)
	if bahn.mit:
		ort = Land.BAHN_HOF.lerp(Land.BAHN_TAL, bahn.t if bahn.seite == 0 else 1.0 - bahn.t)
	if bahn.t >= 1.0:
		bahn.faehrt = false
		bahn.seite = 1 - bahn.seite
		bahn.t = 0.0
		if bahn.mit:
			bahn.mit = false
			ort = (Land.BAHN_TAL if bahn.seite == 1 else Land.BAHN_HOF) + Vector2(-3.0, 1.0)
		if bahn.seite == 1 and not bahn.ladung.is_empty():
			depot.append_array(bahn.ladung)
			bahn.ladung = []
			melde("text", "Käse ist im Tal angekommen")
			melde("plopp")
	if habe.has("stand") and not depot.is_empty():
		_verkaufe()

func _auftraege() -> void:
	if auftrag >= AUFTRAEGE.size():
		return
	var a: Array = AUFTRAEGE[auftrag]
	if stand_wert(a[1]) >= int(a[2]):
		geld += int(a[3])
		auftrag += 1
		melde("auftrag", "Geschafft: %s  +%d" % [a[0], a[3]])
		if auftrag >= AUFTRAEGE.size():
			fertig = true
			melde("finale")

# ---------- Speichern ----------

const FELD_NAMEN := ["zeit", "tagzeit", "tag", "wetter", "naechstes", "wetter_rest", "wind", "ort", "blick", "geld", "heu", "trage_heu",
	"trage_milch", "lager_milch", "keller", "kaese_t", "bahn", "depot", "habe", "felder", "weide", "kuehe", "hund", "auftrag", "fertig", "st", "_abtrieb_jahr"]

func stand() -> Dictionary:
	var d := {}
	for n in FELD_NAMEN:
		var w: Variant = get(n)
		d[n] = w.duplicate(true) if w is Array or w is Dictionary else w
	return d

func lade(d: Dictionary) -> void:
	for n in FELD_NAMEN:
		if d.has(n):
			var w: Variant = d[n]
			set(n, w.duplicate(true) if w is Array or w is Dictionary else w)
	bahn.mit = false
	if bahn.faehrt and bahn.seite == 0:
		ort = Land.BAHN_HOF + Vector2(-3, 1)
