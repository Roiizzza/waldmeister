extends Einsatz
## Fällen: Richtung wählen, Fallkerb, Fällschnitt, notfalls Keil, dann in die Rückweiche.

const ANZAHL := 5
var phase := "zielen"       # zielen, kerb, schnitt, fallen, liegt
var nummer := 0
var richtung_w := 0.0       # Fallrichtung des Kerbs, 0 = -Z
var ziel_w := 0.0           # Fallgasse
var haengen := Vector2.ZERO # Vorhang + Wind: seitliche Abweichung in rad
var kerb := 0.0             # Anteil des Durchmessers
var schnitt := 0.0
var keile := 0
var winkel := 0.0
var winkel_v := 0.0
var fall_w := 0.0
var warte := 0.0
var mann_w := PI            # Standort des Fällers um den Baum
var mann_r := 1.5
var punkte: Array[float] = []
var baum: Node3D
var kipp: Node3D
var mann: Node3D
var pfeil: Node3D
var gasse: Node3D
var saege: Node3D
var kerb_netz: MeshInstance3D
var schnitt_netz: MeshInstance3D

func hoehe(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	return sin(x * 0.09) * cos(z * 0.11) * 2.2 * smoothstep(8.0, 30.0, d)

func baue() -> void:
	rest = 170.0
	licht()
	gelaende(hoehe, -90, 90, -90, 60, 3.0)
	fernberge(Vector3.ZERO)
	var orte := []
	for i in 520:
		var x := zufall.randf_range(-70, 70)
		var z := zufall.randf_range(-75, 40)
		if Vector2(x, z).length() < 21.0 or (z > 0 and absf(x) < 14.0):
			continue
		orte.append(Vector3(x, hoehe(x, z) - 0.2, z))
	Bau.wald(self, orte, 3, 1.0, 1.9, func(o: Vector3): return Vector2(o.x, o.z).length() < 44.0)
	bewuchs(hoehe, Rect2(-40, -40, 80, 70), func(x: float, z: float): return Vector2(x, z).length() > 6.0 and not (z < 0.0 and Vector2(x, z).length() < 18.0 and absf(x) < -z * 1.2 + 3.0), 700, 260, 60)
	for p in [[-9.0, 6.0, 0.4], [11.0, 3.0, 1.9], [-13.0, -9.0, 2.6]]:
		var t := Bau.stamm(self, 5.0, 0.34, Vector3(p[0], hoehe(p[0], p[1]) + 0.3, p[1]))
		t.rotation.y = p[2]
	for i in 14:
		var w := zufall.randf() * TAU
		Bau.stumpf(self, Vector3(cos(w), 0, sin(w)) * zufall.randf_range(5, 18), zufall.randf_range(0.25, 0.5))
	mann = Bau.arbeiter(self, Vector3(0, 0, 1.5))
	saege = Bau.knoten(self)
	Bau.kiste(saege, Vector3(0.26, 0.26, 0.45), Bau.lack(Color(0.95, 0.35, 0.02)), Vector3.ZERO)
	Bau.kiste(saege, Vector3(0.04, 0.16, 0.85), Bau.stahl(), Vector3(0, -0.03, -0.62), Vector3.ZERO, 0.015)
	Bau.rohr(saege, Vector3(-0.17, 0.1, -0.1), Vector3(0.17, 0.1, -0.1), 0.025, Bau.dunkel())
	Bau.rohr(saege, Vector3(-0.15, -0.02, 0.18), Vector3(-0.15, 0.12, 0.3), 0.022, Bau.dunkel())
	Bau.rohr(saege, Vector3(-0.15, 0.12, 0.3), Vector3(0.05, 0.12, 0.3), 0.022, Bau.dunkel())
	for i in 9:
		for s in [-1.0, 1.0]:
			Bau.kiste(saege, Vector3(0.03, 0.035, 0.035), Bau.dunkel(), Vector3(0, -0.03 + s * 0.09, -0.27 - i * 0.085), Vector3(0.5, 0, 0), 0.004)
	Bau.teil(saege, Bau.zylinder(0.09, 0.04, 12), Bau.lack(Color(0.12, 0.12, 0.13)), Vector3(0.15, 0, 0.08), Vector3(0, 0, PI / 2))
	Bau.verschmelze(saege)
	gasse = Bau.knoten(self)
	var gruen := Bau.stoff(Color(0.25, 0.95, 0.35), 0.5)
	for i in range(3, 16, 2):
		for s in [-1.0, 1.0]:
			Bau.rohr(gasse, Vector3(s * (0.4 + i * 0.09), 0, -i), Vector3(s * (0.4 + i * 0.09), 0.8, -i), 0.05, gruen)
	pfeil = Bau.knoten(self)
	var gelb := Bau.stoff(Color(1.0, 0.75, 0.05), 0.5)
	Bau.kiste(pfeil, Vector3(0.18, 0.06, 4.0), gelb, Vector3(0, 0.12, -3.0))
	for s in [-1.0, 1.0]:
		Bau.kiste(pfeil, Vector3(0.18, 0.06, 1.1), gelb, Vector3(s * 0.32, 0.12, -4.7), Vector3(0, s * 0.65, 0))
	_neuer_baum()

func _neuer_baum() -> void:
	if baum:
		# liegender Baum bleibt als Stamm im Schlag
		var l := Bau.stamm(self, 11.0, 0.42, Vector3(-sin(fall_w) * 7.0, 0.4, -cos(fall_w) * 7.0))
		l.rotation.y = fall_w + PI / 2
		Bau.stumpf(self, Vector3.ZERO, 0.5)
		baum.queue_free()
		l.scale = Vector3.ONE * 0.999
		l.set_meta("alt", true)
		for c in get_children():
			if c.get_meta("alt", false) and c != l:
				c.queue_free()
	nummer += 1
	phase = "zielen"
	kerb = 0.0
	schnitt = 0.0
	keile = 0
	winkel = 0.0
	winkel_v = 0.0
	ziel_w = zufall.randf_range(-1.1, 1.1)
	richtung_w = ziel_w + zufall.randf_range(0.5, 1.0) * (-1.0 if zufall.randf() < 0.5 else 1.0)
	haengen = Vector2(zufall.randf_range(-0.14, 0.14), 0)
	haengen.y = zufall.randf_range(-0.12, 0.12) * (2.0 if wetter == "wind" else 0.7)
	mann_r = 1.5
	baum = Bau.knoten(self)
	kipp = Bau.knoten(baum, Vector3(0, 0.75, 0))
	Bau.teil(baum, Bau.zylinder(0.58, 0.75, 18, 0.52), Bau.rinde(0.55, 0.75), Vector3(0, 0.37, 0))
	Bau.teil(kipp, Bau.zylinder(0.52, 14.0, 18, 0.16), Bau.rinde(0.4, 14.0), Vector3(0, 7.0, 0))
	var krone := MeshInstance3D.new()
	krone.mesh = Bau.tanne_netz()
	krone.scale = Vector3(1.25, 1.35, 1.25)
	krone.position = Vector3(0, 4.5, 0)
	kipp.add_child(krone)
	kerb_netz = Bau.kiste(baum, Vector3(0.9, 0.2, 0.35), Bau.stoff(Color(0.8, 0.6, 0.35), 0.8), Vector3(0, 0.75, 0))
	schnitt_netz = Bau.kiste(baum, Vector3(1.0, 0.05, 0.6), Bau.stoff(Color(0.85, 0.66, 0.4), 0.8), Vector3(0, 0.82, 0))

## Richtung, in die der Baum wirklich geht
func _wirklich() -> float:
	return richtung_w + haengen.x + haengen.y

func schritt(dt: float, e: Eingabe) -> void:
	match phase:
		"zielen":
			richtung_w = wrapf(richtung_w - e.stick.x * 0.9 * dt, -PI, PI)
			mann_w = lerp_angle(mann_w, richtung_w, 1.0 - exp(-4.0 * dt))
			mann_r = 1.5
			if e.a_neu:
				phase = "kerb"
				ton("klack")
		"kerb":
			mann_w = lerp_angle(mann_w, richtung_w, 1.0 - exp(-4.0 * dt))
			if e.a:
				kerb += 0.14 * dt
			elif kerb > 0.04:
				if kerb < 0.19:
					pass  # zu flach: weitersägen ist erlaubt
				else:
					phase = "schnitt"
					ton("klack")
			if kerb > 0.42:
				phase = "schnitt"
		"schnitt":
			mann_w = lerp_angle(mann_w, richtung_w + PI, 1.0 - exp(-4.0 * dt))
			if e.a:
				schnitt += 0.17 * dt
			var steg := 1.0 - kerb - schnitt
			if steg <= 0.02:
				# Bruchleiste durchtrennt: der Baum geht, wohin er will
				_fallen(richtung_w + signf(haengen.x + 0.001) * zufall.randf_range(0.9, 2.0))
				melde("Bruchleiste durch! Unkontrolliert!", 2.5)
				schaden_nehmen(0.15)
			elif e.b_neu and schnitt > 0.3:
				keile += 1
				ton("klack")
				if _faellt():
					_fallen(_wirklich())
				else:
					melde("Noch mehr Keil …", 1.0)
			elif not e.a and schnitt > 0.3 and steg <= 0.14:
				_fallen(_wirklich())
		"fallen", "liegt":
			if e.stick.length() > 0.3 and phase == "fallen":
				# zurücktreten
				var p := Vector2(sin(mann_w), cos(mann_w)) * mann_r
				var kv := kamera.global_transform.basis
				var lauf_ := Vector2(kv.x.x, kv.x.z) * e.stick.x + Vector2(-kv.z.x, -kv.z.z).normalized() * e.stick.y
				p += lauf_ * 3.6 * dt
				mann_r = clampf(p.length(), 1.2, 14.0)
				mann_w = atan2(p.x, p.y)
				Bau.laufe(mann, zeit * 10.0, 1.0)
			if phase == "fallen":
				# umgekehrtes Pendel: je schräger, desto schneller
				winkel_v += (1.1 * sin(winkel) + 0.08) * dt
				winkel += winkel_v * dt
				if winkel >= PI / 2 - 0.04:
					_aufschlag()
			else:
				warte -= dt
				if warte <= 0.0:
					if nummer >= ANZAHL:
						ende("Alle Bäume liegen.")
					else:
						_neuer_baum()

func _faellt() -> bool:
	return 1.0 - kerb - schnitt <= 0.14 + keile * 0.09

func _fallen(w: float) -> void:
	fall_w = w
	phase = "fallen"
	winkel = 0.03
	winkel_v = 0.05
	melde("BAUM FÄLLT!  Zurück!", 2.0)
	ton("pfiff")

func _aufschlag() -> void:
	phase = "liegt"
	warte = 2.2
	winkel = PI / 2 - 0.04
	ton("krach")
	var fehl := absf(wrapf(fall_w - ziel_w, -PI, PI))
	var guete := clampf(1.0 - (fehl - 0.08) / 0.6, 0.0, 1.0)
	if kerb < 0.19 or kerb > 0.36:
		guete *= 0.8
	# Rückweiche: nicht in der Fallrichtung und nicht am Stock stehen
	var seit := absf(wrapf(mann_w - (fall_w + PI), -PI, PI))
	var gefahr := mann_r < 3.0 or (seit > 2.6 and mann_r < 15.0)
	var fm := 2.0 + 3.0 * guete
	if gefahr:
		fm *= 0.6
		schaden_nehmen(0.2)
		melde("Zu nah am Baum! Unfall beinahe.", 2.0)
	else:
		melde("Sauber gefällt!" if guete > 0.85 else ("Geht so." if guete > 0.35 else "Daneben – Holz gesplittert."), 2.0)
	punkte.append(guete)
	holz += fm

func sterne() -> int:
	var s := 0.0
	for p in punkte:
		s += p
	return clampi(int(s / ANZAHL * 3.0 + 0.4), 0, 3)

func aktualisiere(dt: float) -> void:
	gasse.rotation.y = ziel_w
	pfeil.rotation.y = richtung_w
	pfeil.visible = phase in ["zielen", "kerb", "schnitt"]
	# von der Markierung aus: der Kerb zeigt nach -Z bei 0
	var a := richtung_w
	kerb_netz.visible = kerb > 0.01
	var vorn := Vector3(-sin(a), 0, -cos(a))
	kerb_netz.position = Vector3(0, 0.75, 0) + vorn * (0.62 - kerb * 0.8)
	kerb_netz.rotation.y = a
	schnitt_netz.visible = schnitt > 0.01
	schnitt_netz.position = Vector3(0, 0.86, 0) - vorn * (0.72 - schnitt * 0.8)
	schnitt_netz.rotation.y = a
	var achse := Vector3(-cos(fall_w), 0, sin(fall_w))
	kipp.basis = Basis(achse, winkel) if phase in ["fallen", "liegt"] else Basis.IDENTITY
	# Fäller steht bei mann_w (0 = Seite, zu der der Baum fallen würde)
	var p := Vector3(sin(mann_w), 0, cos(mann_w)) * mann_r
	mann.position = p
	mann.rotation.y = atan2(p.x, p.z)
	saege.visible = phase in ["kerb", "schnitt"]
	saege.position = p * 0.62 + Vector3(0, 0.95, 0)
	saege.rotation.y = mann.rotation.y
	if saege.visible:
		Bau.halte(mann)
	elif phase != "fallen":
		Bau.laufe(mann, 0.0, 0.0)
	if phase == "fallen" or phase == "liegt":
		var mitte := Vector3(-sin(fall_w), 0, -cos(fall_w)) * 5.0
		var quer := Vector3(cos(fall_w), 0, -sin(fall_w))
		folge(mitte + quer * 17.0 + Vector3(0, 9, 4), mitte + Vector3(0, 3, 0), dt, 2.5)
	else:
		var hinten := Vector3(sin(ziel_w), 0, cos(ziel_w))
		var quer := Vector3(cos(ziel_w), 0, -sin(ziel_w))
		folge(hinten * 7.2 + quer * 2.8 + Vector3(0, 4.2, 0), Vector3(0, 1.6, 0) - hinten * 3.0, dt)
	hinweis = {"zielen": "Stick links/rechts: gelben Pfeil in die grüne Gasse drehen (Hang und Wind mitrechnen)",
		"kerb": "SÄGEN halten: Fallkerb, loslassen im grünen Bereich",
		"schnitt": "SÄGEN halten bis zur Bruchleiste (grün). Hängt er noch: KEIL",
		"fallen": "Mit dem Stick schräg nach hinten weg!", "liegt": ""}[phase]

func anzeige() -> Dictionary:
	var balken := []
	if phase == "kerb":
		balken.append(["Fallkerb", kerb / 0.45, Color(0.95, 0.65, 0.2), Vector2(0.21, 0.33) / 0.45])
	if phase == "schnitt":
		balken.append(["Fällschnitt", schnitt / (1.0 - kerb), Color(0.95, 0.65, 0.2), Vector2((1.0 - kerb - 0.14) / (1.0 - kerb), (1.0 - kerb - 0.05) / (1.0 - kerb))])
	var drift := haengen.x + haengen.y
	var wind_t := "Zug nach %s %d°" % ["links" if drift > 0.0 else "rechts", roundi(absf(rad_to_deg(drift)))]
	return {"tasten": ["SÄGEN" if phase != "zielen" else "ANSETZEN", "KEIL" if phase == "schnitt" else "", ""], "balken": balken,
		"ziel": "Baum %d/%d  ·  %s" % [nummer, ANZAHL, wind_t]}

func auto() -> Eingabe:
	var e := Eingabe.new()
	match phase:
		"zielen":
			var d := wrapf(ziel_w - haengen.x - haengen.y - richtung_w, -PI, PI)
			e.stick.x = clampf(-d * 8.0, -1, 1)
			e.a_neu = absf(d) < 0.01
		"kerb":
			e.a = kerb < 0.26
		"schnitt":
			e.a = 1.0 - kerb - schnitt > 0.1
		"fallen":
			# quer zur Fallrichtung wegtreten
			var soll := Vector3(cos(fall_w), 0, -sin(fall_w))
			if Vector3(sin(mann_w), 0, cos(mann_w)).dot(soll) < 0:
				soll = -soll
			var kv := kamera.global_transform.basis
			var vor := Vector3(-kv.z.x, 0, -kv.z.z).normalized()
			e.stick = Vector2(soll.dot(kv.x), soll.dot(vor))
	return e
