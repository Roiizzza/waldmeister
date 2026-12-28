extends Einsatz
## Hubschrauber mit Langleine: Stämme aus dem unzugänglichen Kessel fliegen.

const G := 9.81
const LEINE := 18.0
const PLATZ := Vector3(48, 0, 6)
var pos := Vector3(48, 24, 6)
var vel := Vector3.ZERO
var gier := PI / 2
var haken := Vector3(48, 6, 6)
var haken_alt := Vector3(48, 6, 6)
var last: Array = []        # angehängte Stämme
var sprit := 1.0
var staemme: Array = []     # {ort, masse, netz, weg}
var geliefert := 0
var heli: Node3D
var rotor: Node3D
var heck: Node3D
var leine_netz: MeshInstance3D
var haken_netz: Node3D
var schatten_marke: MeshInstance3D

static func boden(x: float, z: float) -> float:
	var d := Vector2(x - 48.0, z - 6.0).length()
	var h := 2.5 * sin(x * 0.055) * cos(z * 0.07) + smoothstep(5.0, -45.0, x) * 7.0 + maxf(0.0, Vector2(x, z).length() - 85.0) * 0.4
	return lerpf(0.0, h, smoothstep(12.0, 26.0, d))

func max_last() -> float:
	return 2.6 + stufe * 0.5

func baue() -> void:
	rest = 160.0
	licht(Color(0.68, 0.72, 0.80), 100.0, 520.0)
	gelaende(boden, -130, 130, -130, 100, 4.0)
	fernberge(Vector3.ZERO, 520.0, 130.0)
	for p in [[-30, -15, 1.0], [-18, 14, 1.6], [-44, 6, 1.2], [-8, -26, 1.4], [-34, 28, 2.0], [2, 18, 1.0], [-52, -24, 1.8]]:
		var x: float = p[0]
		var z: float = p[1]
		var netz := Bau.stamm(self, 6.0, 0.28 + p[2] * 0.16)
		netz.position = Vector3(x, boden(x, z) + 0.5, z)
		netz.rotation.y = zufall.randf() * PI
		staemme.append({"ort": netz.position, "masse": float(p[2]), "netz": netz, "weg": false})
	var orte := []
	for i in 1200:
		var x := zufall.randf_range(-120, 110)
		var z := zufall.randf_range(-120, 90)
		var frei := Vector2(x - 48, z - 6).length() > 20.0
		for s in staemme:
			if Vector2(x - s.ort.x, z - s.ort.z).length() < 7.0:
				frei = false
		if frei:
			orte.append(Vector3(x, boden(x, z) - 0.3, z))
	Bau.wald(self, orte, 21, 0.7, 1.3, func(o: Vector3): return o.x > -55.0 and o.x < 65.0 and o.z > -40.0 and o.z < 45.0)
	bewuchs(boden, Rect2(-60, -40, 120, 85), func(x: float, z: float): return Vector2(x - 48.0, z - 6.0).length() > 10.0, 800, 350, 150)
	# Landeplatz mit Tankwagen und Mannschaft
	Bau.teil(self, Bau.zylinder(9.0, 0.12, 36), Bau.stoff(Color(0.36, 0.27, 0.17), 0.95), PLATZ + Vector3(0, 0.02, 0))
	for i in 16:
		var w := TAU * i / 16
		Bau.teil(self, Bau.zylinder(0.25, 0.6, 8, 0.05), Bau.stoff(Color(1.0, 0.45, 0.02), 0.6), PLATZ + Vector3(cos(w) * 9.0, 0.3, sin(w) * 9.0))
	var tank := Bau.knoten(self, PLATZ + Vector3(11, 0, -6))
	Bau.kiste(tank, Vector3(2.4, 1.8, 2.0), Bau.lack(Color(0.1, 0.4, 0.2)), Vector3(0, 1.5, -2.4), Vector3.ZERO, 0.25)
	Bau.teil(tank, Bau.zylinder(1.1, 3.4, 18), Bau.stahl(), Vector3(0, 1.7, 0.7), Vector3(PI / 2, 0, 0))
	for z in [-2.6, 0.0, 1.8]:
		for x in [-1.1, 1.1]:
			Bau.rad(tank, Vector3(x, 0.55, z), 0.55, 0.4)
	Bau.arbeiter(self, PLATZ + Vector3(7, 0, 5))
	_heli()
	leine_netz = Bau.seil(self, 0.07)
	haken_netz = Bau.knoten(self)
	Bau.teil(haken_netz, Bau.kugel(0.45), Bau.stoff(Color(0.95, 0.75, 0.05), 0.35, 0.4), Vector3.ZERO)
	for i in 4:
		var w := TAU * i / 4
		Bau.rohr(haken_netz, Vector3.ZERO, Vector3(cos(w) * 0.6, -0.8, sin(w) * 0.6), 0.07, Bau.stahl(), 6)
	schatten_marke = Bau.teil(self, Bau.zylinder(0.9, 0.05, 24), Bau.stoff(Color(1.0, 0.85, 0.1), 0.6), Vector3.ZERO)

func _heli() -> void:
	heli = Bau.knoten(self)
	var rot := Bau.lack(Color(0.85, 0.85, 0.88))
	var streif := Bau.lack(Color(0.8, 0.1, 0.05))
	var rumpf := Bau.teil(heli, Bau.kugel(1.3), rot, Vector3(0, 0, -0.3))
	rumpf.scale = Vector3(0.95, 1.0, 1.7)
	var klar := StandardMaterial3D.new()
	klar.albedo_color = Color(0.35, 0.55, 0.7, 0.35)
	klar.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	klar.roughness = 0.05
	klar.metallic = 0.6
	var scheibe := Bau.teil(heli, Bau.kugel(1.08), klar, Vector3(0, 0.18, -1.55))
	scheibe.scale = Vector3(0.95, 0.85, 1.1)
	Bau.kiste(heli, Vector3(2.5, 0.35, 2.4), streif, Vector3(0, -0.35, 0))
	Bau.rohr(heli, Vector3(0, 0.3, 1.4), Vector3(0, 0.7, 6.0), 0.26, rot)
	Bau.kiste(heli, Vector3(0.12, 1.7, 0.8), streif, Vector3(0, 1.2, 6.1), Vector3(-0.3, 0, 0))
	Bau.kiste(heli, Vector3(2.2, 0.1, 0.55), streif, Vector3(0, 0.62, 5.0))
	Bau.kiste(heli, Vector3(1.1, 0.7, 1.8), rot, Vector3(0, 1.3, 0.3), Vector3.ZERO, 0.3)
	Bau.rohr(heli, Vector3(0, 1.5, 0), Vector3(0, 2.15, 0), 0.14, Bau.stahl())
	for s in [-1.0, 1.0]:
		Bau.rohr(heli, Vector3(s * 1.25, -1.75, -1.8), Vector3(s * 1.25, -1.75, 1.6), 0.1, Bau.dunkel())
		for z in [-1.0, 0.8]:
			Bau.rohr(heli, Vector3(s * 0.7, -0.9, z), Vector3(s * 1.25, -1.75, z), 0.07, Bau.stahl())
	var blau := Bau.lack(Color(0.08, 0.16, 0.35))
	for s in [-1.0, 1.0]:
		Bau.kiste(heli, Vector3(0.05, 0.62, 0.8), Bau.glas(), Vector3(s * 1.2, 0.28, -0.25), Vector3.ZERO, 0.02)
		Bau.kiste(heli, Vector3(0.05, 0.14, 2.3), blau, Vector3(s * 1.23, -0.1, -0.1), Vector3.ZERO, 0.02)
		Bau.kiste(heli, Vector3(0.04, 1.1, 0.04), Bau.dunkel(), Vector3(s * 1.21, 0.1, 0.32), Vector3.ZERO, 0.01)
		Bau.ball(heli, 0.09, Bau.stoff(Color(0.1, 0.9, 0.2) if s > 0 else Color(0.95, 0.1, 0.05), 0.2, 0.3), Vector3(s * 1.1, 0.62, 5.0))
		Bau.rohr(heli, Vector3(s * 0.35, 1.35, 1.1), Vector3(s * 0.42, 1.45, 1.75), 0.16, Bau.dunkel())
	Bau.arbeiter(heli, Vector3(-0.4, -0.95, -0.9), Color(0.2, 0.3, 0.2), Color.WHITE).scale = Vector3.ONE * 0.75
	Bau.verschmelze(heli)
	rotor = Bau.knoten(heli, Vector3(0, 2.18, 0))
	Bau.teil(rotor, Bau.zylinder(0.3, 0.2, 14), Bau.stahl(), Vector3.ZERO)
	for i in 2:
		Bau.kiste(rotor, Vector3(12.5, 0.05, 0.34), Bau.dunkel(), Vector3.ZERO, Vector3(0, i * PI / 2, 0), 0.01)
	heck = Bau.knoten(heli, Vector3(0.25, 0.75, 6.1))
	for i in 2:
		Bau.kiste(heck, Vector3(0.04, 1.8, 0.14), Bau.dunkel(), Vector3.ZERO, Vector3(i * PI / 2, 0, 0), 0.01)

func _masse() -> float:
	var m := 0.0
	for s in last:
		m += s.masse
	return m

func schritt(dt: float, e: Eingabe) -> void:
	var m := _masse()
	var ueber := maxf(0.0, m - max_last())
	var soll := Vector3(e.stick.x, 0, -e.stick.y) * (15.0 - m * 1.6) * (1.0 - schaden * 0.3)
	soll.y = ((1.0 if e.b else 0.0) - (1.0 if e.c else 0.0)) * (6.0 - m)
	if ueber > 0.0:
		soll.y -= ueber * 5.0
		hinweis = "ZU SCHWER! Abwerfen oder nur einen Stamm nehmen"
	if wetter == "wind":
		soll.x += sin(zeit * 0.7) * 2.4 + 1.2
		soll.z += cos(zeit * 0.43) * 1.8
	if sprit <= 0.0:
		soll = Vector3(0, -5, 0)
	var vorher := vel
	vel = vel.lerp(soll, 1.0 - exp(-1.5 * dt))
	pos += vel * dt
	pos.x = clampf(pos.x, -90, 80)
	pos.z = clampf(pos.z, -70, 60)
	pos.y = clampf(pos.y, boden(pos.x, pos.z) + 4.0, 55.0)
	if Vector2(vel.x, vel.z).length() > 1.0:
		gier = lerp_angle(gier, atan2(-vel.x, -vel.z), 1.0 - exp(-1.8 * dt))
	sprit = maxf(0.0, sprit - dt * (0.0048 + m * 0.001) / (1.0 + stufe * 0.15))
	# Leine als Pendel (Verlet): schwingt beim Beschleunigen und Bremsen aus
	var aufh := pos + Vector3(0, -1.0, 0)
	var dmp := 0.55 if last.is_empty() else 0.4
	var v := (haken - haken_alt) * exp(-dmp * dt)
	haken_alt = haken
	haken += v + Vector3(0, -G * dt * dt, 0)
	var d := haken - aufh
	if d.length() > LEINE:
		haken = aufh + d.normalized() * LEINE
	var grund := boden(haken.x, haken.z) + (0.5 if last.is_empty() else 0.6)
	var tempo := (haken - haken_alt).length() / maxf(dt, 0.001)
	if haken.y < grund:
		haken.y = grund
		haken_alt = haken_alt.lerp(haken, minf(1.0, 4.0 * dt))
		haken_alt.y = haken.y
		if not last.is_empty() and tempo > 9.0:
			schaden_nehmen(0.1)
			melde("Last hart aufgeschlagen!", 1.2)
			ton("krach", -6.0)
			haken_alt = haken
	if e.a_neu:
		_haken()
	if sprit <= 0.0 and pos.y <= boden(pos.x, pos.z) + 4.5:
		ende("Kein Sprit mehr!")
	# Auftanken über dem Platz
	if Vector2(pos.x - PLATZ.x, pos.z - PLATZ.z).length() < 9.0 and pos.y < 13.0 and last.is_empty():
		sprit = minf(1.0, sprit + dt * 0.25)

func _naechster() -> Dictionary:
	for s in staemme:
		if not s.weg and not last.has(s) and haken.distance_to(s.ort) < 2.4:
			return s
	return {}

func _haken() -> void:
	var s := _naechster()
	if not s.is_empty() and last.size() < 2:
		last.append(s)
		ton("klack")
		melde("Eingehängt: %.1f t" % (_masse() * 1.3), 1.2)
		return
	if last.is_empty():
		melde("Haken näher an den Stamm", 0.8)
		return
	var am_platz := Vector2(haken.x - PLATZ.x, haken.z - PLATZ.z).length() < 9.0
	var tief := haken.y - boden(haken.x, haken.z) < 3.0
	for t in last:
		if am_platz and tief:
			t.weg = true
			geliefert += 1
			holz += t.masse * 3.4
			t.netz.position = Vector3(PLATZ.x - 4.0 + geliefert * 0.9, 0.5, PLATZ.z - 3.0)
			t.netz.rotation = Vector3(0, PI / 2, 0)
		else:
			t.ort = Vector3(haken.x, boden(haken.x, haken.z) + 0.5, haken.z)
			t.netz.position = t.ort
			t.netz.rotation.z = 0.0
	if am_platz and tief:
		melde("Abgesetzt!")
		ton("krach", -14.0)
	else:
		melde("Zu hoch oder nicht am Platz – abgeworfen", 1.5)
		schaden_nehmen(0.05)
	last.clear()
	if geliefert >= 5:
		ende("Kessel geräumt!")

func sterne() -> int:
	return clampi((1 if geliefert >= 2 else 0) + (1 if geliefert >= 4 else 0) + (1 if geliefert >= 5 and schaden < 0.11 else 0), 0, 3)

func aktualisiere(dt: float) -> void:
	heli.position = pos
	heli.rotation = Vector3.ZERO
	var lokal := Basis(Vector3.UP, gier).inverse() * vel
	heli.basis = Basis(Vector3.UP, gier) * Basis(Vector3.RIGHT, clampf(lokal.z * 0.018, -0.25, 0.25)) * Basis(Vector3.BACK, clampf(-lokal.x * 0.03, -0.25, 0.25))
	rotor.rotation.y += dt * 29.0
	heck.rotation.x += dt * 47.0
	haken_netz.position = haken
	Bau.spanne(leine_netz, pos + Vector3(0, -1.0, 0), haken)
	for i in last.size():
		var n: Node3D = last[i].netz
		n.position = haken + Vector3(0, -0.9 - i * 0.8, 0)
		n.rotation.y = gier + PI / 2
	schatten_marke.position = Vector3(haken.x, boden(haken.x, haken.z) + 0.15, haken.z)
	var blick := Vector3((pos.x + haken.x) / 2.0, (pos.y + haken.y) / 2.0 - 1.0, (pos.z + haken.z) / 2.0)
	folge(blick + Vector3(0, 13, 33), blick, dt, 3.0)
	if _masse() <= max_last():
		if sprit < 0.3 and last.is_empty():
			hinweis = "Sprit knapp: tief über dem Platz schweben zum Tanken"
		else:
			hinweis = "Stick: fliegen · STEIGEN/SINKEN · HAKEN über dem Stamm" if last.is_empty() else "Zum Landeplatz, ruhig absenken, HAKEN löst"

func anzeige() -> Dictionary:
	return {"tasten": ["HAKEN", "STEIGEN", "SINKEN"],
		"balken": [["Sprit", sprit, Color(0.35, 0.8, 0.4) if sprit > 0.3 else Color(0.95, 0.3, 0.2)], ["Last %.1f/%.1f t" % [_masse() * 1.3, max_last() * 1.3], _masse() / max_last(), Color(0.95, 0.7, 0.2)]],
		"ziel": "Stämme %d/5  ·  Höhe %d m" % [geliefert, int(pos.y - boden(pos.x, pos.z))]}

func auto() -> Eingabe:
	var e := Eingabe.new()
	var ziel := PLATZ
	if last.is_empty():
		for s in staemme:
			if not s.weg:
				ziel = s.ort
				break
	var d := Vector2(ziel.x - haken.x, ziel.z - haken.z)
	var d2 := Vector2(ziel.x - pos.x, ziel.z - pos.z)
	var hv := (haken - haken_alt) * 60.0
	var wunsch := d2 * 0.09 + d * 0.02 - Vector2(vel.x, vel.z) * 0.07 + Vector2(hv.x - vel.x, hv.z - vel.z) * 0.05
	wunsch = wunsch.limit_length(1.0)
	e.stick = Vector2(wunsch.x, -wunsch.y)
	var nah := d.length() < (2.0 if last.is_empty() else 6.0) and d2.length() < 6.0
	var soll_y := boden(ziel.x, ziel.z) + (LEINE + 0.6 if nah else LEINE + 13.0)
	e.b = pos.y < soll_y - 0.4
	e.c = pos.y > soll_y + 0.4
	if last.is_empty():
		e.a_neu = not _naechster().is_empty()
	else:
		e.a_neu = Vector2(haken.x - PLATZ.x, haken.z - PLATZ.z).length() < 6.0 and haken.y - boden(haken.x, haken.z) < 2.4
	return e
