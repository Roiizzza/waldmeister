extends Einsatz
## Seilkran am Steilhang: Laufwagen fahren, Haken senken, Choker setzen, hochziehen.
## Rechnet in der Ebene x (den Hang hinauf) / y (Höhe).

const G := 9.81
const MAST := Vector2(62.0, 45.0)    # Spitze des Kippmasts
const ANKER := Vector2(-58.0, -10.0) # Endstock unten
const PLATZ_X := 50.0                # ab hier Landeplatz

var wagen := -5.0
var wagen_v := 0.0
var seil := 8.0
var haken := Vector2(-5.0, 20.0)
var haken_v := Vector2.ZERO
var last := -1                       # Index des angehängten Stamms
var zug := 0.0                       # Seilzug 0..1
var staemme: Array = []              # {x, masse, fm, weg, netz}
var stubben: Array = []
var geliefert := 0
var risse := 0
var wagen_netz: Node3D
var haken_netz: Node3D
var tragseil_a: MeshInstance3D
var tragseil_b: MeshInstance3D
var hubseil: MeshInstance3D
var zugseil: MeshInstance3D
var choker_mann: Node3D
var trommel: Node3D

static func boden(x: float) -> float:
	if x > PLATZ_X:
		return 26.0
	if x < -44.0:
		return -18.0
	return -18.0 + 44.0 * (x + 44.0) / (PLATZ_X + 44.0) + 1.6 * sin(x * 0.21) * clampf((PLATZ_X - x) / 10.0, 0.0, 1.0)

func seil_y(x: float) -> float:
	var t := clampf((x - ANKER.x) / (MAST.x - ANKER.x), 0.0, 1.0)
	var durchhang := 4.0 + (2.5 if last >= 0 else 0.0)
	return lerpf(ANKER.y, MAST.y, t) - durchhang * 4.0 * t * (1.0 - t)

func _hoehe3(x: float, z: float) -> float:
	var rinne := 0.0 if absf(z) < 7.0 else pow(absf(z) - 7.0, 1.1) * 0.22
	return boden(x) + rinne

func baue() -> void:
	rest = 180.0
	licht(Color(0.66, 0.70, 0.76), 90.0, 520.0)
	gelaende(_hoehe3, -80, 90, -70, 34, 2.0)
	fernberge(Vector3.ZERO, 500.0, 110.0)
	var orte := []
	for i in 900:
		var x := zufall.randf_range(-75, 85)
		var z := zufall.randf_range(-68, -9)
		orte.append(Vector3(x, _hoehe3(x, z) - 0.3, z))
	for i in 40:
		var z := zufall.randf_range(13, 30)
		var x := zufall.randf_range(-75, -20)
		orte.append(Vector3(x, _hoehe3(x, z) - 0.3, z))
	Bau.wald(self, orte, 7, 0.9, 1.6, func(o: Vector3): return absf(o.z) < 30.0)
	bewuchs(_hoehe3, Rect2(-45, -14, 90, 28), func(x: float, z: float): return absf(z) > 2.2, 800, 320, 130)
	for x in [-26.0, -2.0, 24.0]:
		var r := zufall.randf_range(0.7, 1.0)
		var sx: float = x + zufall.randf_range(-3, 3)
		stubben.append(Vector2(sx, boden(sx) + 1.3))
		Bau.stumpf(self, Vector3(sx, boden(sx) - 0.2, 0), r, 1.5)
	for i in 55:
		var x := zufall.randf_range(-40, 44)
		var z := zufall.randf_range(2.5, 9.0) * (-1.0 if zufall.randf() < 0.6 else 1.0)
		Bau.stumpf(self, Vector3(x, _hoehe3(x, z) - 0.2, z), zufall.randf_range(0.2, 0.45))
	for x in [-36.0, -28.0, -17.0, -8.0, 5.0, 13.0, 30.0]:
		var m := zufall.randf_range(1.0, 2.0)
		var netz := Bau.stamm(self, 5.5, 0.3 + m * 0.16)
		staemme.append({"x": x + zufall.randf_range(-1.5, 1.5), "masse": m, "fm": 2.8 * m, "weg": false, "netz": netz})
	_turm()
	# Tragseil und Endstock
	tragseil_a = Bau.seil(self, 0.09)
	tragseil_b = Bau.seil(self, 0.09)
	hubseil = Bau.seil(self, 0.05)
	zugseil = Bau.seil(self, 0.04)
	Bau.stumpf(self, Vector3(ANKER.x, boden(ANKER.x), 0), 1.2, ANKER.y - boden(ANKER.x))
	wagen_netz = Bau.knoten(self)
	Bau.kiste(wagen_netz, Vector3(2.4, 1.0, 0.7), Bau.lack(Color(0.9, 0.35, 0.03)), Vector3(0, -0.7, 0))
	Bau.kiste(wagen_netz, Vector3(2.5, 0.16, 0.76), Bau.dunkel(), Vector3(0, -0.45, 0), Vector3.ZERO, 0.03)
	for x in [-0.75, 0.75]:
		Bau.teil(wagen_netz, Bau.zylinder(0.36, 0.3, 16), Bau.stahl(), Vector3(x, 0.02, 0), Vector3(PI / 2, 0, 0))
		Bau.kiste(wagen_netz, Vector3(0.14, 0.7, 0.45), Bau.dunkel(), Vector3(x, -0.25, 0))
	haken_netz = Bau.knoten(self)
	Bau.teil(haken_netz, Bau.kugel(0.38), Bau.stoff(Color(0.95, 0.75, 0.05), 0.35, 0.4), Vector3.ZERO)
	var bogen := TorusMesh.new()
	bogen.inner_radius = 0.22
	bogen.outer_radius = 0.34
	Bau.teil(haken_netz, bogen, Bau.stahl(), Vector3(0, -0.55, 0), Vector3(PI / 2, 0, 0))
	choker_mann = Bau.arbeiter(self, Vector3(-20, boden(-20), 4))
	_staemme_legen()

func _turm() -> void:
	var fuss := Vector3(MAST.x, 26.0, 0)
	var spitze := Vector3(MAST.x, MAST.y, 0)
	var gelb := Bau.lack(Color(0.92, 0.66, 0.05))
	Bau.rohr(self, fuss + Vector3(0, 2.0, 0), spitze, 0.45, gelb, 12)
	for s in [-1.0, 1.0]:
		for x in [14.0, 22.0]:
			Bau.rohr(self, spitze, Vector3(MAST.x + x, 26.0, s * 14.0), 0.06, Bau.stahl(), 6)
	Bau.kiste(self, Vector3(9, 1.2, 3.6), Bau.dunkel(), fuss + Vector3(2.5, 1.3, 0))
	for x in [-0.8, 2.6, 5.8]:
		for s in [-1.0, 1.0]:
			Bau.rad(self, fuss + Vector3(x, 0.75, s * 1.9), 0.75, 0.6)
	Bau.kiste(self, Vector3(2.4, 2.4, 2.6), gelb, fuss + Vector3(5.2, 3.0, 0), Vector3.ZERO, 0.2)
	Bau.kiste(self, Vector3(2.0, 1.1, 2.65), Bau.glas(), fuss + Vector3(5.2, 3.5, 0))
	trommel = Bau.knoten(self, fuss + Vector3(1.8, 2.8, 0))
	Bau.teil(trommel, Bau.zylinder(0.9, 1.8, 16), Bau.stahl(), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for i in 4:
		Bau.kiste(trommel, Vector3(1.9, 0.14, 1.9), Bau.dunkel(), Vector3.ZERO, Vector3(0, 0, i * PI / 4), 0.03)
	Bau.arbeiter(self, Vector3(PLATZ_X + 2.0, 26.0, 5.0), Color(0.2, 0.7, 0.2), Color.WHITE)
	for i in 8:
		Bau.stamm(self, 6.0, 0.4, Vector3(70.0 + (i % 4) * 0.2, 26.4 + (i / 4) * 0.75, -9.0 + (i % 4) * 0.8))

func _staemme_legen() -> void:
	for i in staemme.size():
		var s: Dictionary = staemme[i]
		if s.weg:
			s.netz.visible = false
		elif i != last:
			var x: float = s.x
			s.netz.position = Vector3(x, boden(x) + 0.5, 0)
			s.netz.rotation = Vector3(0, 1.1 + i * 0.13, atan((boden(x + 1.0) - boden(x - 1.0)) / 2.0) * 0.4)

func _naechster() -> int:
	var beste := -1
	var d := 2.6
	for i in staemme.size():
		var s: Dictionary = staemme[i]
		if s.weg:
			continue
		var abstand := haken.distance_to(Vector2(s.x, boden(s.x) + 0.6))
		if abstand < d:
			d = abstand
			beste = i
	return beste

func schritt(dt: float, e: Eingabe) -> void:
	var masse := 0.25
	if last >= 0:
		masse += staemme[last].masse
	# Winde und Laufwagen: schwere Last macht langsam
	var kraft := (1.0 + stufe * 0.18) * (1.0 - schaden * 0.4)
	var wagen_soll := e.stick.x * 11.0 * kraft / (1.0 + masse * 0.22)
	wagen_v = move_toward(wagen_v, wagen_soll, 9.0 * dt)
	wagen = clampf(wagen + wagen_v * dt, ANKER.x + 8.0, MAST.x - 7.0)
	seil = clampf(seil - e.stick.y * 7.0 * kraft / (1.0 + masse * 0.2) * dt, 3.0, 45.0)

	var aufh := Vector2(wagen, seil_y(wagen) - 1.2)
	haken_v.y -= G * dt
	haken_v *= exp(-(0.45 if last >= 0 else 0.8) * dt)
	haken += haken_v * dt
	var d := haken - aufh
	var spannung := 0.0
	if d.length() > seil:
		var n := d.normalized()
		haken = aufh + n * seil
		var raus := haken_v.dot(n)
		if raus > 0.0:
			haken_v -= n * raus
			haken_v += Vector2(wagen_v, 0) * n.y * n.y * minf(1.0, dt * 3.0)
		spannung = masse * (absf(n.y) + haken_v.length_squared() / maxf(5.0, seil) / G * 0.6)
	# Boden: die Last schleift, Reibung bremst
	var grund := boden(haken.x) + (0.55 if last >= 0 else 0.35)
	if haken.y < grund:
		haken.y = grund
		haken_v.y = maxf(haken_v.y, 0.0)
		if last >= 0:
			var reib := 0.75 if wetter == "regen" else 1.0
			haken_v.x *= exp(-3.0 * reib * dt)
			spannung += masse * 0.45 * reib * minf(1.0, absf(wagen_v) / 3.0 + absf(e.stick.y))
	# Stubben: tief geschleifte Stämme verhaken sich
	var verhakt := false
	if last >= 0:
		for s in stubben:
			if absf(haken.x - s.x) < 1.1 and haken.y < s.y + 0.3:
				verhakt = true
				var seite := signf(haken.x - s.x)
				haken.x = s.x + seite * 1.1
				haken_v.x = 0.0
				if absf(e.stick.x) > 0.2 and signf(e.stick.x) != seite:
					spannung += masse * 2.2
	var grenze := 4.8 + stufe * 0.9
	zug = lerpf(zug, spannung / grenze, 1.0 - exp(-6.0 * dt))
	if verhakt and zug > 0.55:
		hinweis = "Stubben! Stick nach OBEN: Last anheben"
	if zug >= 1.0 and last >= 0:
		_riss()

	if last >= 0:
		staemme[last].x = haken.x
		if e.a_neu:
			if haken.x > PLATZ_X - 2.0 and haken.y < boden(haken.x) + 3.0:
				_abladen()
			else:
				melde("Erst am Landeplatz absetzen!", 1.2)
	elif e.a_neu:
		var i := _naechster()
		if i >= 0:
			last = i
			ton("pfiff")
			melde("Choker sitzt – zieh an!", 1.2)
		else:
			melde("Haken näher an den Stamm", 1.0)
	if last < 0 and haken.x > PLATZ_X:
		pass

func _riss() -> void:
	risse += 1
	schaden_nehmen(0.22)
	staemme[last].x = minf(haken.x, PLATZ_X - 4.0)
	last = -1
	zug = 0.0
	haken_v = Vector2(0, 6)
	ton("krach")
	melde("Seil gerissen!", 2.0)

func _abladen() -> void:
	var s: Dictionary = staemme[last]
	s.weg = true
	holz += s.fm
	geliefert += 1
	last = -1
	ton("klack")
	melde("+%.1f Festmeter" % s.fm)
	if geliefert >= 5:
		ende("Ladung voll – starke Schicht!")

func sterne() -> int:
	return clampi((1 if geliefert >= 2 else 0) + (1 if geliefert >= 4 else 0) + (1 if geliefert >= 5 and risse == 0 else 0), 0, 3)

func aktualisiere(dt: float) -> void:
	var w := Vector3(wagen, seil_y(wagen), 0)
	wagen_netz.position = w
	Bau.spanne(tragseil_a, Vector3(ANKER.x, ANKER.y, 0), w)
	Bau.spanne(tragseil_b, w, Vector3(MAST.x, MAST.y, 0))
	haken_netz.position = Vector3(haken.x, haken.y, 0)
	Bau.spanne(hubseil, w + Vector3(0, -1.2, 0), haken_netz.position)
	Bau.spanne(zugseil, w + Vector3(1.2, -0.6, 0), Vector3(MAST.x, MAST.y - 1.5, 0))
	trommel.rotation.z -= wagen_v * dt
	if last >= 0:
		var n: Node3D = staemme[last].netz
		var haengt := haken.y - boden(haken.x)
		var neigung := lerpf(0.55, 0.12, clampf(haengt / 3.0, 0.0, 1.0))
		n.position = Vector3(haken.x - 1.6 * cos(neigung), maxf(boden(haken.x - 1.6) + 0.45, haken.y - 0.7 - sin(neigung) * 1.2), 0)
		n.rotation = Vector3(0, 0.0, neigung)
	_staemme_legen()
	# Choker-Setzer geht zum Haken und bringt sich bei Last in Sicherheit
	var soll_x := clampf(wagen - 2.0, -40.0, 44.0)
	var soll_z := 8.0 if last >= 0 else 2.6
	var alt := choker_mann.position
	var neu_x := move_toward(alt.x, soll_x, 6.0 * dt)
	var neu_z := move_toward(alt.z, soll_z, 6.0 * dt)
	choker_mann.position = Vector3(neu_x, _hoehe3(neu_x, neu_z), neu_z)
	Bau.laufe(choker_mann, zeit * 9.0, 1.0 if Vector2(neu_x - alt.x, neu_z - alt.z).length() > 0.02 else 0.0)
	var blick := Vector3((wagen * 0.4 + haken.x * 0.6) + 4.0, (w.y + haken.y * 1.6) / 2.6, 0)
	var weit := 30.0 + clampf(w.y - haken.y, 0.0, 30.0) * 0.6
	folge(blick + Vector3(-5, 5, weit), blick, dt, 3.0)
	if zug < 0.55:
		if last >= 0:
			hinweis = "Zum Mast ziehen (Stick rechts), am Landeplatz senken und LÖSEN"
		else:
			hinweis = "Stick links/rechts: Laufwagen · oben/unten: Haken · ANHÄNGEN am Stamm"

func anzeige() -> Dictionary:
	var a := "LÖSEN" if last >= 0 else "ANHÄNGEN"
	var balken := [["Seilzug", clampf(zug, 0.0, 1.0), Color(0.35, 0.85, 0.4) if zug < 0.6 else Color(0.95, 0.3, 0.2)]]
	var extra := ""
	if last >= 0:
		extra = "  ·  Last %.1f t" % (staemme[last].masse * 1.3)
	return {"tasten": [a, "", ""], "balken": balken, "ziel": "Stämme %d/5%s" % [geliefert, extra]}

func auto() -> Eingabe:
	var e := Eingabe.new()
	if last < 0:
		var z := -1
		for i in range(staemme.size() - 1, -1, -1):
			if not staemme[i].weg:
				z = i
				break
		var x: float = staemme[z].x
		var dx: float = x - wagen
		e.stick.x = clampf(dx * 0.25 - wagen_v * 0.1, -1, 1)
		var ziel_y := boden(x) + 0.6
		if absf(haken.x - x) < 2.0:
			e.stick.y = -1.0 if haken.y > ziel_y + 0.4 else 0.0
		else:
			e.stick.y = 1.0 if haken.y < boden(haken.x) + 7.0 else 0.0
		e.a_neu = _naechster() >= 0
	else:
		var hoch_genug := haken.y > boden(haken.x + 2.5) + 3.0
		if haken.x < PLATZ_X + 2.0:
			e.stick.y = 1.0 if not hoch_genug else 0.0
			e.stick.x = 0.6 if haken.y > boden(haken.x) + 2.0 else 0.0
		else:
			e.stick.y = -1.0
		e.a_neu = haken.x > PLATZ_X and haken.y < boden(haken.x) + 3.0
	return e
