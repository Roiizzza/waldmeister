class_name Surfer
extends RefCounted
## Surfphysik: Schwerkraft am Wellenhang, Schub aus der steilen Flanke, Wasserwiderstand.
## Das Wasser zieht nach oben zum Kamm – man muss das Brett arbeiten lassen.

const G := 11.0
const LEBEN := 3
const DAUER := 90.0

var w: Welle
var x := 0.0
var ab := 4.0            # Abstand vor dem Kamm
var phi := 0.0           # Fahrtrichtung: 0 = am Kamm entlang, + = den Hang hinunter
var v := 13.0
var y := 0.0
var kante := 0.0
var luft := false
var vy := 0.0
var vx_luft := 0.0
var phi_start := 0.0
var dreh := 0.0
var dreh_v := 0.0
var ziel := NAN
var grab := false
var grab_zeit := 0.0
var luftzeit := 0.0
var tube := false
var tube_zeit := 0.0
var sturz := 0.0
var leben := LEBEN
var rest := DAUER
var zeit := 0.0
var punkte := 0
var _bruch := 0.0        # angesammelte Fahrpunkte
var kombo := 0
var mult := 1
var mult_t := 0.0
var pump_pause := 0.0
var _c_war := false
var _a_war := false
var unverwundbar := 2.0
var oben_war := false
var unten_war := false
var rueck_war := false
var fertig := false
var grund_ := ""
var dinge: Array = []    # {art, x, ab, weg}
var naechstes := 25.0
var zufall := RandomNumberGenerator.new()
var ereignisse: Array = []
var st := {"tube": 0.0, "snaps": 0, "airs": 0, "muscheln": 0, "max_tube": 0.0}

func _init(welle: Welle) -> void:
	w = welle
	x = w.xp + 9.0
	ab = w.breite(x) * 0.65
	y = w.flaeche(x, ab)
	zufall.seed = 77 + w.nr

func melde(art: String, text := "") -> void:
	ereignisse.append([art, text])

func schritt(dt: float, e: Eingabe) -> void:
	if fertig:
		return
	zeit += dt
	rest -= dt
	mult_t -= dt
	unverwundbar -= dt
	pump_pause -= dt
	if w.schritt(dt):
		melde("sektion", "SCHNELLE SEKTION!")
	if mult_t <= 0.0 and not luft and not tube:
		_kombo_sichern()
	if sturz > 0.0:
		_liegen(dt)
	elif luft:
		_flug(dt, e)
	else:
		_reiten(dt, e)
	_c_war = e.c
	_a_war = e.a
	_dinge(dt)
	if rest <= 0.0 and not luft and sturz <= 0.0:
		_ende("Session geschafft!")

func _reiten(dt: float, e: Eingabe) -> void:
	var grad := w.neigung(x, ab)
	var richt := Vector2(cos(phi), sin(phi))
	var gefaelle := -grad.dot(richt)
	var steil := clampf(absf(grad.y), 0.0, 1.1)
	# lenken: schnell = weitere Bögen
	var rate := 3.3 / (1.0 + v * 0.025)
	phi = wrapf(phi + e.stick.x * rate * dt, -PI, PI)
	kante = move_toward(kante, e.stick.x, dt * 5.0)
	var brems := maxf(0.0, -e.stick.y - 0.2) / 0.8
	var hocke := maxf(0.0, e.stick.y)
	var a: float = G * gefaelle / sqrt(1.0 + gefaelle * gefaelle) + w.d.schub * steil * (1.0 - 0.7 * smoothstep(14.0, 40.0, x - w.xp))
	a -= 0.6 + v * v * (0.024 - hocke * 0.006) + absf(e.stick.x) * v * 0.07 + brems * 11.0
	v = clampf(v + a * dt, 3.0, 30.0)
	# Pumpen: beim Runterfahren drücken gibt richtig Schwung
	if e.c and not _c_war and pump_pause <= 0.0:
		pump_pause = 0.55
		if gefaelle > 0.12:
			v = minf(30.0, v + 4.0)
			melde("pump", "PUMP!")
		else:
			v = minf(30.0, v + 0.8)
			melde("pump", "")
	var aufwind := 3.4 * steil + 0.5
	x += richt.x * v * dt
	ab += (richt.y * v - aufwind) * dt
	ab = minf(ab, w.hoehe * 5.0)
	y = w.flaeche(x, ab)
	var br := w.breite(x)
	var rx := x - w.xp
	# abgesprungen wird nur mit der Taste, nie von selbst
	var springt := _a_war and not e.a
	if springt and ab < br * 0.75 and v > 8.0:
		_abheben(springt)
		return
	if springt:
		# kleiner Ollie
		luft = true
		_start_luft(3.6)
		return
	# oben an der Kante dreht das Brett von selbst zurück in die Welle
	if richt.y < -0.1 and ab < br * (0.04 if e.a else 0.16):
		var zurueck := 0.5 if richt.x >= 0.0 else PI - 0.5
		phi = wrapf(rotate_toward(phi, zurueck, 7.0 * dt), -PI, PI)
	ab = maxf(ab, -w.hoehe * 0.1)
	_manoever(br, richt)
	_tube(dt)
	# Punkte fürs Fahren: je näher an der brechenden Stelle, desto mehr
	var nah := clampf(1.0 - rx / 30.0, 0.0, 1.0)
	_bruch += dt * (20.0 + 90.0 * nah * nah) * clampf(v / 15.0, 0.3, 1.6)
	if _bruch >= 1.0:
		punkte += int(_bruch)
		_bruch -= floorf(_bruch)
	_gefahr(br, rx)

func _gefahr(br: float, rx: float) -> void:
	if unverwundbar > 0.0:
		return
	var h := w.hoehe_bei(x)
	if rx < -13.0 or (rx < -6.0 and ab < w.hoehe * 1.5):
		_crash("Von der Welle verschluckt!")
	elif rx > -6.0 and rx < 1.0 and ab > h * 1.08 and ab < h * 1.5:
		_crash("Die Lippe hat dich erwischt!")

func _manoever(br: float, richt: Vector2) -> void:
	if ab < br * 0.55 and richt.y < -0.4:
		oben_war = true
	if oben_war and richt.y > 0.4:
		oben_war = false
		if ab < br * 0.8 and v > 9.0 and absf(kante) > 0.4:
			st.snaps += 1
			_punkte(220 + int(v * 6.0), "Snap")
			melde("gischt")
	if ab > br * 0.95 and richt.y > 0.3:
		unten_war = true
	if unten_war and richt.y < -0.4:
		unten_war = false
		if v > 9.0:
			_punkte(200, "Bottom Turn")
	if richt.x < -0.45:
		rueck_war = true
	if rueck_war and richt.x > 0.6:
		rueck_war = false
		_punkte(700, "Cutback")
		melde("gischt")

func _tube(dt: float) -> void:
	var drin := w.in_tube(x, ab)
	if drin:
		if not tube:
			melde("tube", "TUBE!")
			tube_zeit = 0.0
		tube_zeit += dt
		st.tube += dt
		st.max_tube = maxf(st.max_tube, tube_zeit)
		kombo += int(dt * 380.0)
		mult_t = 2.5
	elif tube and tube_zeit > 0.5:
		mult = mini(5, mult + 1)
		mult_t = 3.0
		melde("trick", "Tube  %.1f s" % tube_zeit)
	tube = drin

func _punkte(wert: int, name_: String) -> void:
	kombo += wert
	mult = mini(5, mult + 1) if mult_t > 0.0 else 1
	mult_t = 3.2
	melde("trick", "%s  +%d" % [name_, wert])

func _kombo_sichern() -> void:
	if kombo > 0:
		punkte += kombo * mult
		if mult > 1:
			melde("kombo", "Kombo x%d: %d" % [mult, kombo * mult])
		kombo = 0
	mult = 1

func _abheben(gesprungen: bool) -> void:
	var hoch_ := maxf(0.0, -sin(phi))
	luft = true
	_start_luft(3.5 + v * hoch_ * 0.45 + (2.0 if gesprungen else 0.0))
	melde("sprung")

func _start_luft(steig: float) -> void:
	luft = true
	vy = steig
	vx_luft = cos(phi) * v
	phi_start = phi
	dreh = 0.0
	dreh_v = 0.0
	ziel = NAN
	grab = false
	grab_zeit = 0.0
	luftzeit = 0.0
	tube = false
	oben_war = false

## Sekunden bis zum Aufkommen
func flugzeit() -> float:
	var t := 0.0
	var h := y
	var steig := vy
	var a := ab
	while t < 3.5:
		t += 0.04
		steig -= G * 0.04
		h += steig * 0.04
		a += _vab(a) * 0.04
		if steig < 0.0 and h <= w.y(x + vx_luft * t, a):
			break
	return t

func _vab(a: float) -> float:
	return 3.5 if a < w.hoehe * 0.5 else 1.0

func _flug(dt: float, e: Eingabe) -> void:
	luftzeit += dt
	vy -= G * dt
	y += vy * dt
	x += vx_luft * dt
	ab += _vab(ab) * dt
	kante = move_toward(kante, 0.0, dt * 4.0)
	var sx := e.stick.x if absf(e.stick.x) > 0.25 else 0.0
	if sx != 0.0:
		ziel = NAN
		dreh_v = move_toward(dreh_v, sx * 8.0, 28.0 * dt)
		dreh += dreh_v * dt
	else:
		# losgelassen: in eine Fahrtrichtung drehen, in der man landen kann – wenn die Zeit reicht
		if is_nan(ziel):
			ziel = _landedrehung(flugzeit() - 0.08)
		if not is_nan(ziel):
			var t := maxf(flugzeit() - 0.08, dt)
			dreh = move_toward(dreh, ziel, clampf(maxf(absf(ziel - dreh) / t * 1.3, absf(dreh_v)), 4.0, 9.0) * dt)
			dreh_v = 0.0
		else:
			dreh_v = move_toward(dreh_v, 0.0, 26.0 * dt)
			dreh += dreh_v * dt
	phi = wrapf(phi_start + dreh, -PI, PI)
	grab = e.b
	if grab:
		grab_zeit += dt
	if vy < 0.0 and y <= w.flaeche(x, ab):
		_landen()

## Nächste erreichbare Drehung, bei der das Brett den Hang hinunter zeigt
func _landedrehung(t: float) -> float:
	var beste := NAN
	var wert := 1e9
	for richtung in [0.7, PI - 0.7]:
		var grund := wrapf(richtung - phi_start - dreh, -PI, PI)
		for k in [-TAU, 0.0, TAU]:
			var z: float = dreh + grund + float(k)
			var weg := absf(z - dreh)
			if weg > 9.0 * maxf(t, 0.0):
				continue
			# mit dem Schwung weiterdrehen ist angenehmer als umkehren
			var q := weg + (1.6 if absf(dreh_v) > 1.0 and signf(z - dreh) != signf(dreh_v) else 0.0) - (0.4 if richtung < 1.0 else 0.0)
			if q < wert:
				wert = q
				beste = z
	return beste

func _landen() -> void:
	luft = false
	y = w.flaeche(x, ab)
	if ab < -w.hoehe * 0.2:
		ab = 0.5
	if sin(phi) < -0.3:
		_crash("Falsch herum gelandet!")
		return
	if grab and grab_zeit > 0.2 and luftzeit > 0.4:
		_crash("Grab zu spät losgelassen!")
		return
	grab = false
	v = clampf(v * (0.92 if sin(phi) > 0.2 else 0.75), 6.0, 30.0)
	var halbe := int(absf(dreh) / PI + 0.15)
	if luftzeit > 0.55:
		var wert := int(luftzeit * 400.0) + halbe * halbe * 180 + int(grab_zeit * 900.0)
		var name_ := "Air"
		if halbe >= 2:
			name_ = "Air %d°" % (halbe * 180)
		if grab_zeit > 0.2:
			name_ += " Grab"
		st.airs += 1
		_punkte(wert, name_)
	melde("landung")
	_gefahr(w.breite(x), x - w.xp)

func _crash(text: String) -> void:
	if sturz > 0.0 or unverwundbar > 0.0:
		return
	sturz = 2.6
	leben -= 1
	kombo = 0
	mult = 1
	mult_t = 0.0
	tube = false
	luft = false
	grab = false
	melde("sturz", text)

func _liegen(dt: float) -> void:
	sturz -= dt
	x += 4.0 * dt
	ab = move_toward(ab, w.hoehe * 1.2, 4.0 * dt)
	y = w.flaeche(x, ab)
	if sturz <= 0.0:
		if leben <= 0:
			_ende("Alle Leben verbraucht!")
			return
		x = w.xp + 14.0
		ab = w.breite(x) * 0.65
		phi = 0.1
		v = 14.0
		y = w.flaeche(x, ab)
		unverwundbar = 2.0
		oben_war = false
		unten_war = false
		rueck_war = false

## Treibgut, Bojen, Haie und Muscheln kommen der Welle entgegen
func _dinge(dt: float) -> void:
	naechstes -= dt * maxf(6.0, absf(cos(phi)) * v)
	if naechstes <= 0.0:
		naechstes = zufall.randf_range(20.0, 34.0) - w.d.stufe * 3.0
		var sx := x + zufall.randf_range(55.0, 75.0)
		if zufall.randf() < 0.55:
			var art: String = ["boje", "holz", "hai"][zufall.randi() % 3]
			dinge.append({"art": art, "x": sx, "ab": w.hoehe * zufall.randf_range(0.5, 1.9), "weg": false})
		else:
			var a0 := w.hoehe * zufall.randf_range(0.25, 1.2)
			for i in 5:
				dinge.append({"art": "muschel", "x": sx + i * 4.0, "ab": a0 + sin(i * 0.8) * 1.2, "weg": false})
	for o in dinge:
		o.ab -= (0.35 if o.art != "muschel" else 0.0) * dt
		if o.art == "hai":
			o.x -= 2.5 * dt
		if o.weg or sturz > 0.0:
			continue
		var dist := Vector2(o.x - x, o.ab - ab).length()
		if o.art == "muschel":
			if dist < 1.8:
				o.weg = true
				st.muscheln += 1
				punkte += 150
				melde("muschel")
		elif dist < 1.2 and not (luft and y > w.flaeche(o.x, o.ab) + 1.3) and unverwundbar <= 0.0:
			o.weg = true
			_crash({"boje": "In die Boje gekracht!", "holz": "Treibholz!", "hai": "Ein Hai!"}[o.art])
	dinge = dinge.filter(func(o): return o.x > x - 40.0 and o.x > w.xp - 8.0)

func _ende(text: String) -> void:
	_kombo_sichern()
	fertig = true
	grund_ = text
	melde("ende", text)

func medaille() -> int:
	var m := 0
	for z in w.d.punkte:
		if punkte >= z:
			m += 1
	return m

## Autopilot für Tests und Bilder
func auto(nah := 8.0, tricks := false) -> Eingabe:
	var e := Eingabe.new()
	var br := w.breite(x)
	var rx := x - w.xp
	var hoch_ziel := br * 0.62
	# Hindernissen ausweichen
	for o in dinge:
		if o.art != "muschel" and not o.weg and o.x > x and o.x < x + 14.0 and absf(o.ab - hoch_ziel) < 2.5:
			hoch_ziel = br * 0.35 if o.ab > br * 0.5 else br * 1.05
	if nah < 4.0:
		hoch_ziel = w.hoehe_bei(x) * 0.66
	if tricks:
		# oben kurz die Sprungtaste drücken
		e.a = fmod(zeit, 3.0) < 1.3 and ab < br * 0.6
		hoch_ziel = br * (0.2 if fmod(zeit, 3.0) < 1.3 else 1.15)
	var aufwind := 3.4 * clampf(absf(w.neigung(x, ab).y), 0.0, 1.1) + 0.5
	var soll := asin(clampf(aufwind / maxf(v, 4.0), -0.9, 0.9)) + clampf((hoch_ziel - ab) * (0.35 if tricks else 0.14), -1.1 if tricks else -0.6, 1.1 if tricks else 0.6)
	e.stick.x = clampf(wrapf(soll - phi, -PI, PI) * 2.5, -1.0, 1.0)
	if rx > nah + (9.0 if nah >= 4.0 else 1.5):
		e.stick.y = -0.85 if nah < 4.0 else -0.7
	if rx < nah - 1.0 or w.sprint > 0.0:
		e.stick.y = 0.8
		e.c = fmod(zeit, 0.7) < 0.1
	if luft:
		e.stick = Vector2.ZERO
	return e
