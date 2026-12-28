extends Einsatz
## Verladen mit dem Holzbagger: Turm drehen, Ausleger aus/ein, Greifer heben/senken.

const PIVOT := Vector3(0, 0, 0)
var turm_w := 1.9          # Drehwinkel, 0 = nach -Z
var weite := 5.0
var greif_h := 3.5
var turm_v := 0.0
var offen := true
var last := -1
var griff := 0.0           # Abstand vom Schwerpunkt in m
var pendel := 0.0
var pendel_v := 0.0
var staemme: Array = []    # {ort, dreh, fm, netz, geladen}
var geladen := 0
var fehlgriffe := 0
var truck_: Dictionary
var turm: Node3D
var ausleger: MeshInstance3D
var stiel: MeshInstance3D
var greifer: Node3D
var zangen: Array = []
var seil_netz: MeshInstance3D
var marke: MeshInstance3D
const LADE := Vector3(8.0, 0, -0.5)   # Mitte der Ladefläche

func baue() -> void:
	rest = 150.0
	licht()
	var hoehe := func(x: float, z: float) -> float:
		return maxf(0.0, Vector2(x, z).length() - 22.0) * 0.25 - 0.02
	gelaende(hoehe, -80, 80, -80, 60, 3.0)
	fernberge(Vector3.ZERO)
	var orte := []
	for i in 600:
		var x := zufall.randf_range(-70, 70)
		var z := zufall.randf_range(-75, 50)
		if Vector2(x, z).length() > 25.0 and not (z > 0 and absf(x) < 20.0):
			orte.append(Vector3(x, float(hoehe.call(x, z)) - 0.2, z))
	Bau.wald(self, orte, 9, 1.0, 1.7, func(o: Vector3): return Vector2(o.x, o.z).length() < 46.0)
	bewuchs(hoehe, Rect2(-34, -34, 68, 56), func(x: float, z: float): return Vector2(x, z).length() > 17.0, 700, 250, 80)
	# Platz aus Schotter
	Bau.teil(self, Bau.zylinder(15.0, 0.04, 40), Bau.muster(Color(0.75, 0.7, 0.62), "schotter", 4.0, 0.95), Vector3(2, -0.015, -1))
	truck_ = Bau.truck(self, Color(0.1, 0.25, 0.65))
	truck_.knoten.position = LADE + Vector3(0, 0, -4.8)
	Bau.arbeiter(self, Vector3(11.5, 0, -6.5), Color(0.95, 0.42, 0.05))
	for i in 6:
		var w := 1.55 + (i % 3) * 0.42 + (0.2 if i >= 3 else 0.0)
		var r := 5.0 + (i / 3) * 2.6
		var ort := _punkt(w + PI * 0.0, r, 0.36)
		var netz := Bau.stamm(self, 5.6, 0.33)
		var dreh := zufall.randf_range(-0.12, 0.12)
		netz.position = ort
		netz.rotation.y = PI / 2 + dreh
		staemme.append({"ort": ort, "dreh": dreh, "fm": 3.6, "netz": netz, "geladen": false})
	# Raupenbagger
	var gelb := Bau.lack(Color(0.93, 0.6, 0.03))
	for s in [-1.0, 1.0]:
		Bau.kiste(self, Vector3(0.7, 0.8, 4.4), Bau.dunkel(), Vector3(s * 1.35, 0.45, 0), Vector3.ZERO, 0.3)
		for z in [-1.6, -0.55, 0.55, 1.6]:
			Bau.teil(self, Bau.zylinder(0.3, 0.74, 12), Bau.stahl(), Vector3(s * 1.35, 0.4, z), Vector3(0, 0, PI / 2))
		# Kettenglieder rundum
		for i in 17:
			var z := -2.08 + i * 0.26
			for y in [0.04, 0.87]:
				Bau.kiste(self, Vector3(0.78, 0.07, 0.2), Bau.stahl(), Vector3(s * 1.35, y, z), Vector3.ZERO, 0.015)
		for i in 3:
			for z in [-2.22, 2.22]:
				Bau.kiste(self, Vector3(0.78, 0.2, 0.07), Bau.stahl(), Vector3(s * 1.35, 0.22 + i * 0.25, z), Vector3.ZERO, 0.015)
	Bau.kiste(self, Vector3(2.0, 0.4, 2.4), Bau.dunkel(), Vector3(0, 0.75, 0))
	turm = Bau.knoten(self, Vector3(0, 1.0, 0))
	Bau.kiste(turm, Vector3(2.7, 0.9, 3.4), gelb, Vector3(0, 0.5, 0.5), Vector3.ZERO, 0.25)
	Bau.kiste(turm, Vector3(1.0, 0.45, 1.3), gelb, Vector3(-0.8, 1.15, -0.3), Vector3.ZERO, 0.1)
	Bau.kiste(turm, Vector3(1.1, 0.14, 1.4), gelb, Vector3(-0.8, 2.36, -0.3), Vector3.ZERO, 0.05)
	for x in [-1.27, -0.33]:
		Bau.kiste(turm, Vector3(0.07, 1.0, 0.07), Bau.dunkel(), Vector3(x, 1.85, 0.32), Vector3.ZERO, 0.02)
	Bau.kiste(turm, Vector3(2.7, 0.8, 0.8), Bau.dunkel(), Vector3(0, 0.6, 2.4), Vector3.ZERO, 0.3)
	Bau.rohr(turm, Vector3(0.9, 0.9, 1.2), Vector3(0.9, 2.1, 1.2), 0.11, Bau.dunkel())
	for i in 6:
		Bau.kiste(turm, Vector3(0.02, 0.06, 1.0), Bau.dunkel(), Vector3(1.36, 0.3 + i * 0.11, 1.2), Vector3.ZERO, 0.006)
	for x in [-1.28, -0.32]:
		Bau.rohr(turm, Vector3(x, 0.95, -0.95), Vector3(x, 2.4, -0.95), 0.035, Bau.dunkel(), 6)
	Bau.ball(turm, 0.1, Bau.stoff(Color(1.0, 0.55, 0.05), 0.2, 0.3), Vector3(-0.8, 2.45, -0.3))
	Bau.arbeiter(turm, Vector3(-0.8, 0.75, -0.25), Color(0.9, 0.5, 0.05), Color.WHITE).scale = Vector3.ONE * 0.62
	Bau.verschmelze(turm)
	ausleger = Bau.kiste(self, Vector3(0.42, 1.0, 0.5), gelb, Vector3.ZERO)
	stiel = Bau.kiste(self, Vector3(0.32, 1.0, 0.38), gelb, Vector3.ZERO)
	greifer = Bau.knoten(self)
	Bau.teil(greifer, Bau.zylinder(0.28, 0.4, 12), Bau.stahl(), Vector3(0, 0.55, 0))
	Bau.kiste(greifer, Vector3(1.3, 0.22, 0.4), Bau.dunkel(), Vector3(0, 0.3, 0))
	for s in [-1.0, 1.0]:
		var z := Bau.knoten(greifer, Vector3(s * 0.55, 0.25, 0))
		Bau.kiste(z, Vector3(0.14, 0.75, 0.55), Bau.stahl(), Vector3(s * 0.1, -0.32, 0), Vector3(0, 0, s * 0.3), 0.04)
		Bau.kiste(z, Vector3(0.45, 0.13, 0.55), Bau.stahl(), Vector3(-s * 0.02, -0.7, 0), Vector3(0, 0, -s * 0.2), 0.04)
		zangen.append(z)
	marke = Bau.teil(self, Bau.zylinder(0.5, 0.04, 24), Bau.stoff(Color(1.0, 0.85, 0.1), 0.6), Vector3.ZERO)

func _punkt(w: float, r: float, y: float) -> Vector3:
	return Vector3(sin(w) * r, y, -cos(w) * r)

func greif_ort() -> Vector3:
	return _punkt(turm_w, weite, greif_h)

## Höhe, auf der der Greifer aufsetzt
func _auflage(p: Vector3) -> float:
	if absf(p.x - LADE.x) < 1.5 and absf(p.z - LADE.z) < 4.0:
		return 1.53 + Bau.ladeplatz(geladen).y
	return 0.36

func schritt(dt: float, e: Eingabe) -> void:
	var tempo := (1.0 + stufe * 0.15) * (1.0 - schaden * 0.4)
	turm_v = move_toward(turm_v, e.stick.x * 0.85 * tempo, 2.2 * dt)
	turm_w += turm_v * dt
	weite = clampf(weite + e.stick.y * 3.2 * tempo * dt, 3.0, 11.0)
	var senk := (1.0 if e.b else 0.0) - (1.0 if e.c else 0.0)
	var vorher := greif_h
	greif_h = clampf(greif_h + senk * 2.4 * tempo * dt, 0.36, 7.0)
	var p := greif_ort()
	# nicht durch den Laster hindurch
	if last >= 0:
		var boden_ := _auflage(p)
		if greif_h < boden_:
			greif_h = boden_ if senk <= 0.0 else maxf(vorher, boden_)
	# Pendeln: ruckartiges Drehen schaukelt die Last auf
	var ruck := (e.stick.x * 0.85 * tempo - turm_v) * weite * 0.12
	pendel_v += (-9.81 / 1.2 * pendel - 1.6 * pendel_v - ruck - griff * 1.5 * (1.0 if last >= 0 else 0.0)) * dt
	pendel += pendel_v * dt
	if e.a_neu:
		if last < 0:
			_greifen()
		else:
			_loslassen()

func _greifen() -> void:
	var p := greif_ort()
	offen = false
	ton("klack")
	for i in staemme.size():
		var s: Dictionary = staemme[i]
		if s.geladen:
			continue
		var achse: Vector3 = s.netz.basis.x.normalized()
		var rel: Vector3 = p - s.ort
		var entlang := rel.dot(achse)
		var quer := Vector2(rel.x - achse.x * entlang, rel.z - achse.z * entlang).length()
		if quer < 0.65 and absf(entlang) < 2.8 and absf(rel.y) < 0.6:
			last = i
			griff = entlang
			if absf(griff) > 0.8:
				melde("Schief gegriffen – der Stamm kippt!", 1.5)
			return
	offen = true
	melde("Daneben gegriffen", 0.8)

func _loslassen() -> void:
	var p := greif_ort()
	var s: Dictionary = staemme[last]
	var mitte: Vector3 = s.netz.position
	offen = true
	var achse: Vector3 = s.netz.basis.x.normalized()
	var gerade := absf(achse.z) > 0.9
	if absf(p.x - LADE.x) < 1.5 and absf(mitte.z - LADE.z) < 1.3 and greif_h - _auflage(p) < 0.6 and gerade and absf(griff) < 0.9:
		s.geladen = true
		var platz := Bau.ladeplatz(geladen)
		s.netz.reparent(truck_.ladung)
		s.netz.position = platz
		s.netz.rotation = Vector3(0, PI / 2, 0)
		geladen += 1
		holz += s.fm
		ton("krach", -12.0)
		melde("Sitzt! %d/6" % geladen)
		if geladen >= 6:
			ende("Laster voll beladen!")
	else:
		var tief := greif_h - _auflage(p)
		if tief > 1.2 or absf(griff) >= 0.9:
			fehlgriffe += 1
			schaden_nehmen(0.08)
			melde("Stamm abgeworfen!", 1.5)
			ton("krach", -6.0)
		elif absf(p.x - LADE.x) < 2.5 and not gerade:
			melde("Stamm liegt quer – längs zum Laster drehen", 2.0)
		var neu := Vector3(mitte.x, 0.36, mitte.z)
		if absf(neu.x - LADE.x) < 1.8 and absf(neu.z - LADE.z) < 4.5:
			neu.x = LADE.x - 2.4
		s.ort = neu
		s.netz.position = neu
		s.netz.rotation.z = 0.0
	last = -1

func sterne() -> int:
	return clampi((1 if geladen >= 3 else 0) + (1 if geladen >= 6 else 0) + (1 if geladen >= 6 and fehlgriffe == 0 and rest > 45.0 else 0), 0, 3)

func aktualisiere(dt: float) -> void:
	turm.rotation.y = -turm_w
	var p := greif_ort()
	var fuss := _punkt(turm_w, 0.9, 2.1)
	var spitze := p + Vector3(0, 1.7, 0)
	var knie := (fuss + spitze) * 0.5 + Vector3(0, 2.6 + (11.0 - weite) * 0.25, 0)
	for q in [[ausleger, fuss, knie], [stiel, knie, spitze]]:
		var d: Vector3 = q[2] - q[1]
		var basis_ := Bau.richtung(d)
		basis_.y *= d.length()
		q[0].transform = Transform3D(basis_, (q[1] + q[2]) * 0.5)
	greifer.position = p + Vector3(0, 0.25, 0)
	greifer.rotation = Vector3(0, -turm_w, pendel * 0.3)
	for i in 2:
		zangen[i].rotation.z = (-1.0 if i == 0 else 1.0) * (0.45 if offen else -0.05)
	if last >= 0:
		var n: Node3D = staemme[last].netz
		# der Greifer dreht den Stamm mit dem Turm mit
		n.rotation = Vector3(0, PI / 2 - turm_w + PI / 2 + staemme[last].dreh if false else _stamm_dreh(), clampf(griff * 0.22, -0.6, 0.6) + pendel * 0.2)
		var achse := n.basis.x.normalized()
		n.position = p - achse * griff
	marke.position = Vector3(p.x, _auflage(p) - 0.3, p.z)
	var blick := Vector3(4.0, 1.2, -2.0)
	folge(Vector3(1.0, 13.0, 13.5), blick, dt)
	hinweis = "Greifer mittig über den Stamm, SENKEN, ZANGE" if last < 0 else "Über den Laster (längs), absenken und ZANGE öffnen"

## Ein Rotator hält den Stamm quer zum Arm; nahe am Laster richtet er ihn längs aus
func _stamm_dreh() -> float:
	var p := greif_ort()
	var frei := -turm_w
	var nah := clampf(1.0 - (Vector2(p.x - LADE.x, p.z - LADE.z).length() - 1.0) / 3.0, 0.0, 1.0)
	var laengs := PI / 2 if absf(wrapf(PI / 2 - frei, -PI, PI)) < PI / 2 else -PI / 2
	return lerp_angle(frei, laengs, nah)

func anzeige() -> Dictionary:
	return {"tasten": ["ZANGE", "HEBEN", "SENKEN"], "balken": [["Greiferhöhe", greif_h / 7.0, Color(0.5, 0.8, 1.0)]], "ziel": "Geladen %d/6" % geladen}

func auto() -> Eingabe:
	var e := Eingabe.new()
	var ziel: Vector3
	var unten := 0.36
	if last < 0:
		for s in staemme:
			if not s.geladen:
				ziel = s.ort
				break
	else:
		ziel = Vector3(LADE.x, 0, LADE.z)
		unten = 1.53 + Bau.ladeplatz(geladen).y
	var w := atan2(ziel.x, -ziel.z)
	var r := Vector2(ziel.x, ziel.z).length()
	var dw := wrapf(w - turm_w, -PI, PI)
	e.stick.x = clampf(dw * 3.0, -1, 1)
	e.stick.y = clampf((r - weite) * 2.0, -1, 1)
	var da := absf(dw) * r < 0.3 and absf(r - weite) < 0.3 and absf(turm_v) < 0.15
	var soll := unten if da else 4.6
	e.b = greif_h < soll - 0.05
	e.c = greif_h > soll + 0.05
	e.a_neu = da and absf(greif_h - unten) < 0.1
	return e
