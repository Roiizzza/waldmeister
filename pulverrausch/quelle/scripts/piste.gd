class_name Piste
extends RefCounted
## Eine Strecke: Höhenfunktion und alles, was darauf steht.
## X = quer, S = Strecke bergab (Welt-Z = -S). Alles wird aus denselben Daten
## gerechnet und gezeichnet, damit Physik und Bild übereinstimmen.

const DATEN := [
	{"id": "park", "name": "Funpark Sonnenhang", "text": "Kicker, Rails, Boxen und eine Halfpipe.", "schwer": 2,
		"laenge": 1100.0, "breite": 17.0, "neigung": 0.27, "zeit": 34.0, "punkte": [11000, 15000, 20000]},
	{"id": "wald", "name": "Wolfsforst", "text": "Enge Schneise durch Bäume, Felsen und Stämme.", "schwer": 3,
		"laenge": 1300.0, "breite": 11.0, "neigung": 0.31, "zeit": 32.0, "punkte": [3000, 7000, 14000]},
	{"id": "eis", "name": "Gletscherbruch", "text": "Spalten überspringen, Blankeis, keine Fehler.", "schwer": 4,
		"laenge": 1400.0, "breite": 14.0, "neigung": 0.30, "zeit": 33.0, "punkte": [3000, 8000, 16000]},
	{"id": "lawine", "name": "Schwarze Wand", "text": "Extrem steil – und hinter dir kommt die Lawine.", "schwer": 5,
		"laenge": 1500.0, "breite": 13.0, "neigung": 0.40, "zeit": 30.0, "punkte": [4000, 9000, 18000]},
]

var nr := 0
var d: Dictionary
var laenge := 1000.0
var breite := 15.0
var kicker: Array = []   # {s, x, w, l, h}
var rails: Array = []    # {s, x, l, h, art}  art: "rail" | "box"
var spalten: Array = []  # {s, l}
var eis: Array = []      # {s, x, l, w}
var hinder: Array = []   # {s, x, r, h, art}  art: "baum" | "fels" | "stamm" | "mast"
var pipe := Vector2(-1, -1)   # Anfang/Ende der Halfpipe
var tore: Array = []     # Zeit-Tore (S)
var muenzen: Array = []  # {s, x, y, weg}
var zufall := RandomNumberGenerator.new()

func _init(nummer: int) -> void:
	nr = nummer
	d = DATEN[nummer]
	laenge = d.laenge
	breite = d.breite
	zufall.seed = 4711 + nummer * 101
	var s := 220.0
	while s < laenge - 60.0:
		tore.append(s)
		s += 220.0
	match d.id:
		"park":
			_park()
		"wald":
			_wald()
		"eis":
			_eis()
		"lawine":
			_lawine()

func _kicker(s: float, x: float, w: float, l: float, h: float) -> void:
	# Tisch hinter der Kante, danach ein Landehang: wer zu kurz springt, landet hart
	kicker.append({"s": s, "x": x, "w": w, "l": l, "h": h, "tisch": h * 1.6, "land": h * 5.0})
	# Münzen entlang der Flugbahn
	for i in 4:
		muenzen.append({"s": s + 4.0 + i * 4.5, "x": x, "y": h + 1.4 + sin(PI * (i + 0.5) / 4.0) * 1.6, "weg": false})

func _rail(s: float, x: float, l: float, art := "rail") -> void:
	rails.append({"s": s, "x": x, "l": l, "h": 0.75 if art == "rail" else 0.55, "art": art})

func _spur(von: float, bis: float, x: float) -> void:
	var s := von
	while s < bis:
		muenzen.append({"s": s, "x": x + sin(s * 0.09) * 2.0, "y": 0.9, "weg": false})
		s += 5.0

func _park() -> void:
	_spur(40, 80, 0.0)
	_kicker(100, -7, 6, 8, 1.6)
	_kicker(100, 6, 7, 9, 2.0)
	_rail(150, -3, 18)
	_rail(150, 8, 12, "box")
	_kicker(205, 0, 9, 11, 2.6)
	_rail(260, -9, 14, "box")
	_rail(268, 2, 26)
	_kicker(330, -6, 7, 10, 2.4)
	_kicker(335, 7, 7, 10, 2.4)
	_rail(375, 0, 20, "box")
	_kicker(430, 0, 12, 14, 3.4)
	pipe = Vector2(500, 700)
	for i in 8:
		muenzen.append({"s": 520.0 + i * 22.0, "x": 9.5 * (1.0 if i % 2 == 0 else -1.0), "y": 2.0, "weg": false})
	_rail(745, -5, 24)
	_rail(752, 6, 24)
	_kicker(815, 0, 10, 12, 3.0)
	_kicker(880, -8, 6, 9, 2.2)
	_rail(885, 5, 30)
	_kicker(960, 0, 14, 16, 4.0)
	for s in [120.0, 300.0, 470.0, 730.0, 930.0]:
		for x in [-breite + 1.0, breite - 1.0]:
			hinder.append({"s": s, "x": x, "r": 0.35, "h": 5.0, "art": "mast"})

func _wald() -> void:
	var s := 60.0
	var mitte := 0.0
	while s < laenge - 70.0:
		mitte = sin(s * 0.031) * 5.5 + sin(s * 0.011) * 3.0
		var art := zufall.randi_range(0, 7)
		if art <= 3:
			var x := mitte + zufall.randf_range(2.6, 7.0) * (1.0 if art % 2 == 0 else -1.0)
			hinder.append({"s": s, "x": clampf(x, -breite + 1, breite - 1), "r": 0.55, "h": 9.0, "art": "baum"})
		elif art == 4:
			hinder.append({"s": s, "x": zufall.randf_range(-7, 7), "r": 1.1, "h": 1.1, "art": "fels"})
		elif art == 5:
			hinder.append({"s": s, "x": mitte + zufall.randf_range(-2, 2), "r": 2.4, "h": 0.7, "art": "stamm"})
		if art >= 6 or zufall.randf() < 0.3:
			hinder.append({"s": s + 6.0, "x": clampf(mitte + zufall.randf_range(-9, 9), -breite + 1, breite - 1), "r": 0.55, "h": 9.0, "art": "baum"})
		s += zufall.randf_range(9.0, 14.0)
	for k in [170.0, 390.0, 610.0, 850.0, 1080.0]:
		_kicker(k, sin(k * 0.031) * 4.0, 6, 9, 2.2)
	_rail(280, 2, 20, "box")
	_rail(720, -3, 22)
	_rail(960, 1, 18)
	_spur(500, 560, -2.0)
	_spur(1150, 1220, 2.0)
	_frei(kicker)
	_frei(rails)

## Keine Hindernisse in Anfahrten, Flugbahnen und auf Rails
func _frei(liste: Array) -> void:
	for k in liste:
		hinder = hinder.filter(func(h): return not (h.s > k.s - 12.0 and h.s < k.s + k.l + 30.0 and absf(h.x - k.x) < 5.0))

func _eis() -> void:
	var s := 150.0
	var i := 0
	while s < laenge - 130.0:
		var weit := 8.0 + minf(6.0, i * 0.9)
		# Absprungschanze direkt vor der Spalte, volle Breite
		kicker.append({"s": s - 9.0, "x": 0.0, "w": breite * 2.4, "l": 9.0, "h": 0.12})
		spalten.append({"s": s, "l": weit})
		for k in 3:
			muenzen.append({"s": s + weit * k / 2.0, "x": 0.0, "y": 3.0, "weg": false})
		eis.append({"s": s + 45.0, "x": zufall.randf_range(-6, 6), "l": 40.0, "w": 9.0})
		for k in 3:
			hinder.append({"s": s + 50.0 + k * 22.0, "x": zufall.randf_range(-11, 11), "r": 1.0, "h": 1.6, "art": "fels"})
		s += 150.0
		i += 1
	_rail(100, 0, 22)
	_rail(520, -6, 26)
	_rail(820, 5, 26)
	_kicker(1330, 0, 10, 12, 3.2)

func _lawine() -> void:
	var s := 70.0
	while s < laenge - 80.0:
		for k in zufall.randi_range(1, 2):
			var art := "fels" if zufall.randf() < 0.65 else "baum"
			hinder.append({"s": s + zufall.randf_range(-4, 4), "x": zufall.randf_range(-breite + 1, breite - 1), "r": 1.1 if art == "fels" else 0.55, "h": 1.5 if art == "fels" else 8.0, "art": art})
		s += zufall.randf_range(16.0, 24.0)
	for k in [160.0, 420.0, 700.0, 980.0, 1260.0]:
		_kicker(k, zufall.randf_range(-5, 5), 7, 10, 2.8)
	spalten.append({"s": 569.0, "l": 9.0})
	kicker.append({"s": 560.0, "x": 0.0, "w": breite * 2.4, "l": 9.0, "h": 0.12})
	spalten.append({"s": 1129.0, "l": 11.0})
	kicker.append({"s": 1120.0, "x": 0.0, "w": breite * 2.4, "l": 9.0, "h": 0.12})
	_rail(300, 0, 24)
	_rail(860, -4, 30)
	_spur(1350, 1440, 0.0)
	_frei(kicker)
	_frei(rails)

## Grundhang ohne Einbauten
func grund(s: float) -> float:
	var n: float = d.neigung
	# Startplattform flach, Ziel läuft aus
	var a := minf(s, 20.0) * n * 0.55 + maxf(0.0, minf(s, laenge) - 20.0) * n
	a += maxf(0.0, s - laenge) * 0.02
	# Wellen weich ein- und ausblenden – sonst entstehen Stufen, die einen hochschleudern
	var huelle := smoothstep(30.0, 70.0, s) * (1.0 - smoothstep(laenge - 60.0, laenge - 20.0, s))
	if pipe.x >= 0.0:
		huelle *= 1.0 - smoothstep(pipe.x - 50.0, pipe.x - 16.0, s) * (1.0 - smoothstep(pipe.y + 16.0, pipe.y + 50.0, s))
	var wellen := (sin(s * 0.075 + nr) * (0.9 if d.id != "park" else 0.45) + sin(s * 0.023) * 1.4) * huelle
	return -a + wellen

## Höhe der Schneeoberfläche
func boden(x: float, s: float) -> float:
	var y := grund(s)
	for k in kicker:
		var rel: float = s - k.s
		if rel <= 0.0 or rel > k.l + k.get("tisch", 0.0) + k.get("land", 0.0):
			continue
		var seit: float = absf(x - k.x) - k.w / 2.0
		if seit >= 1.5:
			continue
		var hoehe := 0.0
		if rel <= k.l:
			hoehe = k.h * pow(rel / k.l, 1.7)
		elif k.has("tisch"):
			var d: float = rel - k.l
			if d <= k.tisch:
				hoehe = k.h * 0.45
			else:
				hoehe = k.h * 0.45 * (1.0 - smoothstep(0.0, 1.0, (d - k.tisch) / k.land))
		y += hoehe * (1.0 - smoothstep(0.0, 1.5, seit))
	for c in spalten:
		if s > c.s and s < c.s + c.l:
			return grund(s) - 16.0
	if pipe.x >= 0.0 and s > pipe.x - 14.0 and s < pipe.y + 14.0:
		var an := smoothstep(pipe.x - 14.0, pipe.x, s) * (1.0 - smoothstep(pipe.y, pipe.y + 14.0, s))
		var u := clampf((absf(x) - 4.0) / 7.0, 0.0, 1.0)
		y += an * 4.6 * pow(u, 2.2)
	# Außerhalb der Piste steigt der Tiefschnee leicht an
	y += maxf(0.0, absf(x) - breite - 1.0) * 0.35
	return y

func in_pipe(s: float) -> bool:
	return pipe.x >= 0.0 and s > pipe.x - 4.0 and s < pipe.y + 4.0

## Haben wir gerade eine Spalte hinter uns gelassen?
func spalte_hinter(s: float) -> bool:
	for c in spalten:
		if s >= c.s + c.l and s < c.s + c.l + 30.0:
			return true
	return false

func in_spalte(s: float) -> bool:
	for c in spalten:
		if s > c.s and s < c.s + c.l:
			return true
	return false

func auf_eis(x: float, s: float) -> bool:
	for e in eis:
		if s > e.s and s < e.s + e.l and absf(x - e.x) < e.w / 2.0:
			return true
	return false

func rail_hoehe(r: Dictionary, s: float) -> float:
	# gerade Stange vom Anfangs- zum Endpunkt
	var t := clampf((s - r.s) / r.l, 0.0, 1.0)
	return lerpf(grund(r.s), grund(r.s + r.l), t) + r.h
