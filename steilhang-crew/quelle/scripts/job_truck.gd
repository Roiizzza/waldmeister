extends Einsatz
## Holztransport: mit 30 Tonnen den Bergpass hinunter ins Sägewerk.

const LAENGE := 1100.0
const BREITE := 4.6
var s := 0.0              # gefahrene Strecke
var quer := 1.8           # Abstand von der Straßenmitte
var kurs := 0.0           # Winkel zur Straße
var v := 0.0              # m/s
var lenk := 0.0
var bremse_t := 0.15      # Bremsentemperatur 0..1
var motorbremse := false
var kippt := 0.0          # Wankneigung 0..1
var ladung := 6
var truck_: Dictionary
var verlorene: Array = []

static func kurve(d: float) -> float:
	# Krümmung 1/m: abwechselnde Kehren
	var stellen := [[140.0, 1.0, 60.0], [300.0, -1.0, 45.0], [430.0, -1.0, 80.0], [560.0, 1.0, 34.0], [700.0, -1.0, 55.0], [830.0, 1.0, 40.0], [960.0, -1.0, 70.0]]
	for k in stellen:
		var t: float = absf(d - k[0]) / 45.0
		if t < 1.0:
			return k[1] / k[2] * smoothstep(0.0, 0.4, 1.0 - t)
	return 0.0

static func gefaelle(d: float) -> float:
	return 0.085 + 0.035 * sin(d / 120.0) if d < LAENGE - 90.0 else 0.0

var _bahn := PackedVector3Array()
var _wink := PackedFloat32Array()

func _bahn_bauen() -> void:
	var p := Vector3.ZERO
	var w := 0.0
	var d := 0.0
	while d < LAENGE + 200.0:
		_bahn.append(p)
		_wink.append(w)
		w += kurve(d) * 2.0
		p += Vector3(-sin(w) * 2.0, -gefaelle(d) * 2.0, -cos(w) * 2.0)
		d += 2.0

func ort(d: float, seit: float) -> Vector3:
	var f := clampf(d / 2.0, 0.0, _bahn.size() - 2.0)
	var i := int(f)
	var p := _bahn[i].lerp(_bahn[i + 1], f - i)
	var w := winkel_bei(d)
	return p + Vector3(cos(w), 0, -sin(w)) * seit

func winkel_bei(d: float) -> float:
	var f := clampf(d / 2.0, 0.0, _wink.size() - 2.0)
	var i := int(f)
	return lerp_angle(_wink[i], _wink[i + 1], f - i)

func baue() -> void:
	rest = 140.0
	_bahn_bauen()
	licht(Color(0.66, 0.70, 0.76), 80.0, 380.0)
	_strasse()
	var minx := 0.0
	var maxx := 0.0
	var minz := 0.0
	for p in _bahn:
		minx = minf(minx, p.x)
		maxx = maxf(maxx, p.x)
		minz = minf(minz, p.z)
	fernberge(Vector3((minx + maxx) / 2.0, _bahn[_bahn.size() - 1].y, minz / 2.0), 800.0, 190.0)
	var tal := PlaneMesh.new()
	tal.size = Vector2(2400, 2400)
	Bau.teil(self, tal, Bau.stoff(Color(0.07, 0.12, 0.06), 1.0), Vector3((minx + maxx) / 2.0, _bahn[_bahn.size() - 1].y - 30.0, minz / 2.0))
	var orte := []
	var d := 0.0
	while d < LAENGE + 180.0:
		for i in 7:
			var seite := 1.0 if i < 4 else -1.0
			var ab := zufall.randf_range(9.0, 34.0)
			orte.append(_hang(d + zufall.randf() * 9.0, seite * ab) - Vector3(0, 0.6, 0))
		d += 9.0
	Bau.wald(self, orte, 13, 0.8, 1.5, func(o: Vector3): return fposmod(o.x + o.z, 3.0) < 1.6)
	var buesche := []
	var farne := []
	var brocken := []
	d = 4.0
	while d < LAENGE + 100.0:
		for i in 3:
			var seite := -1.0 if zufall.randf() < 0.5 else 1.0
			var ort_ := _hang(d + zufall.randf() * 4.0, seite * zufall.randf_range(BREITE + 1.0, 11.0))
			(buesche if i < 2 else farne).append(ort_)
		if int(d) % 20 < 4:
			brocken.append(_hang(d, -zufall.randf_range(BREITE + 1.8, 10.0)))
		d += 4.0
	Bau.pflanzen(self, "buschel", buesche, 1.1, 0.8, 3)
	Bau.pflanzen(self, "farn", farne, 1.6, 1.1, 4)
	Bau.felsen(self, brocken, 0.4, 1.5, 6)
	truck_ = Bau.truck(self, Color(0.7, 0.07, 0.05))
	for i in 6:
		Bau.stamm(truck_.ladung, 8.8, 0.38, Bau.ladeplatz(i)).rotation.y = PI / 2
	# Leitpfosten, Kurvenschilder, Sägewerk
	d = 10.0
	while d < LAENGE:
		for seite in [-1.0, 1.0]:
			var p := ort(d, seite * (BREITE + 0.7))
			Bau.rohr(self, p, p + Vector3(0, 0.9, 0), 0.08, Bau.stoff(Color.WHITE, 0.4), 6)
		if absf(kurve(d + 45.0)) > 0.012:
			var aussen := signf(kurve(d + 45.0))
			var q := ort(d, -aussen * (BREITE + 1.8))
			var schild := Bau.knoten(self, q)
			schild.rotation.y = winkel_bei(d)
			Bau.rohr(schild, Vector3.ZERO, Vector3(0, 1.8, 0), 0.07, Bau.stahl(), 6)
			Bau.kiste(schild, Vector3(1.6, 0.9, 0.08), Bau.stoff(Color(0.98, 0.78, 0.05), 0.4), Vector3(0, 2.2, 0))
			for k in [-1.0, 1.0]:
				Bau.kiste(schild, Vector3(0.6, 0.15, 0.04), Bau.dunkel(), Vector3(-aussen * 0.05, 2.2 + k * 0.17, 0.06), Vector3(0, 0, k * aussen * 0.65), 0.02)
		d += 22.0
	var werk := Bau.knoten(self, ort(LAENGE + 30.0, -16.0))
	werk.rotation.y = winkel_bei(LAENGE)
	Bau.kiste(werk, Vector3(10, 6, 24), Bau.lack(Color(0.55, 0.14, 0.08)), Vector3(0, 3, 0))
	Bau.kiste(werk, Vector3(11, 0.5, 25), Bau.stahl(), Vector3(0, 6.2, 0))
	Bau.rohr(werk, Vector3(-3, 6, -6), Vector3(-3, 12, -6), 0.7, Bau.stahl())
	for i in 12:
		Bau.stamm(werk, 7.0, 0.45, Vector3(10.0 + (i % 4) * 0.9, 0.5 + (i / 4) * 0.8, 6))
	for seite in [-1.0, 1.0]:
		var p := ort(LAENGE, seite * (BREITE + 0.5))
		Bau.rohr(self, p, p + Vector3(0, 6.5, 0), 0.2, Bau.stoff(Color.WHITE, 0.4))
	var banner := Bau.knoten(self, ort(LAENGE, 0))
	banner.rotation.y = winkel_bei(LAENGE)
	var l := Label3D.new()
	l.text = "SÄGEWERK"
	l.font_size = 160
	l.pixel_size = 0.01
	l.outline_size = 30
	l.position = Vector3(0, 6.2, 0)
	banner.add_child(l)

## Gelände neben der Straße: bergseits hoch, talseits hinab
func _hang(d: float, seit: float) -> Vector3:
	var p := ort(d, seit)
	var ab := maxf(0.0, absf(seit) - BREITE - 1.5)
	p.y += ab * (0.55 if seit < 0.0 else -0.45) - 0.15
	return p

func _strasse() -> void:
	var reihen := [-60.0, -34.0, -16.0, -8.0, -BREITE - 1.5, -BREITE, 0.0, BREITE, BREITE + 1.5, 8.0, 16.0, 34.0, 60.0]
	var boden := SurfaceTool.new()
	boden.begin(Mesh.PRIMITIVE_TRIANGLES)
	var belag := SurfaceTool.new()
	belag.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int((LAENGE + 180.0) / 4.0)
	for i in n:
		var d := i * 4.0
		for j in reihen.size() - 1:
			var strasse: bool = reihen[j] >= -BREITE and reihen[j + 1] <= BREITE
			var st := belag if strasse else boden
			var q := [_hang(d, reihen[j]), _hang(d, reihen[j + 1]), _hang(d + 4.0, reihen[j]), _hang(d + 4.0, reihen[j + 1])]
			if strasse:
				for k in 4:
					q[k].y += 0.02
			for k in [0, 2, 1, 1, 2, 3]:
				st.set_color(Color(0.95, 0, 0) if not strasse else Color(0.16, 0.13, 0.11).lightened(0.05 * ((i * 7 + j) % 3)))
				st.set_uv(Vector2(q[k].x, q[k].z) * 0.1)
				st.add_vertex(q[k])
	boden.generate_normals()
	boden.generate_tangents()
	belag.generate_normals()
	var a := MeshInstance3D.new()
	a.mesh = boden.commit()
	var gras := Bau.muster(Color(0.6, 0.66, 0.55), "gras", 5.0, 0.95).duplicate()
	gras.cull_mode = BaseMaterial3D.CULL_DISABLED
	a.material_override = gras
	add_child(a)
	var b := MeshInstance3D.new()
	b.mesh = belag.commit()
	var erde := Bau.muster(Color.WHITE, "schotter", 4.5, 0.5 if wetter == "regen" else 0.95).duplicate()
	erde.vertex_color_use_as_albedo = false
	erde.albedo_color = Color(0.55, 0.52, 0.5) if wetter == "regen" else Color(0.9, 0.86, 0.8)
	erde.cull_mode = BaseMaterial3D.CULL_DISABLED
	b.material_override = erde
	add_child(b)

func schritt(dt: float, e: Eingabe) -> void:
	lenk = move_toward(lenk, e.stick.x, 3.0 * dt)
	if e.c_neu:
		motorbremse = not motorbremse
		ton("klack")
	var haftung := 0.72 if wetter == "regen" else 1.0
	var a := gefaelle(s) * 9.81
	if e.a:
		a += 3.0 * maxf(0.0, 1.0 - v / 24.0)
	if motorbremse:
		a -= (0.95 + stufe * 0.08) * minf(1.0, v / 5.0)
	var brems := 0.0
	if e.b:
		# heiße Bremsen lassen nach (Fading)
		brems = 4.6 * (1.0 + stufe * 0.12) * haftung * (1.0 - clampf((bremse_t - 0.6) / 0.4, 0.0, 0.9))
		bremse_t += brems * v * 0.00105 * dt / (1.0 + stufe * 0.25)
	bremse_t = clampf(bremse_t - dt * (0.015 + v * 0.0012), 0.1, 1.0)
	a -= 0.14 + 0.0016 * v * v + brems
	v = maxf(0.0, v + a * dt)
	# Lenken und Kurven: die Straße dreht sich unter dem Zug weg
	var k := kurve(s)
	var grenze := 3.4 * haftung / maxf(1.0, v)     # mehr geht der Reifen nicht
	var dreh := clampf(lenk * 0.055 * v * haftung, -grenze, grenze)
	kurs += (-dreh - k * v) * dt
	kurs = clampf(kurs, -0.7, 0.7)
	quer += -sin(kurs) * v * dt
	s += cos(kurs) * v * dt
	var querbeschl := absf(dreh * v)
	var kipp_soll := querbeschl / 3.3 + maxf(0.0, absf(k) * v * v - 3.3) / 3.0
	kippt = lerpf(kippt, kipp_soll, 1.0 - exp(-2.5 * dt))
	if kippt > 1.0 and ladung > 0:
		_verlieren("Zu schnell in der Kurve – Stamm verloren!")
		kippt = 0.6
		v *= 0.7
	if absf(quer) > BREITE - 0.6:
		var rand_ := signf(quer)
		quer = rand_ * (BREITE - 0.65)
		kurs = rand_ * 0.04      # die Planke lenkt zurück zur Straße
		if v > 7.0:
			schaden_nehmen(0.12)
			ton("krach", -6.0)
			_verlieren("Leitplanke gestreift!")
			v *= 0.55
		else:
			v *= exp(-0.6 * dt)
	if s >= LAENGE:
		holz = ladung * 4.0
		ende("Im Sägewerk angekommen!")

func _verlieren(t: String) -> void:
	melde(t, 1.8)
	if ladung > 0:
		ladung -= 1
		var c: Node3D = truck_.ladung.get_child(ladung)
		c.visible = false
		var x := Bau.stamm(self, 8.8, 0.38, ort(s - 6.0, quer + 1.5) + Vector3(0, 0.4, 0))
		x.rotation.y = winkel_bei(s) + 1.0
	if ladung <= 0:
		ende("Ladung komplett verloren.")

func sterne() -> int:
	if s < LAENGE:
		return 0
	return clampi((1 if ladung >= 2 else 0) + (1 if ladung >= 5 else 0) + (1 if ladung >= 6 and rest > 45.0 else 0), 0, 3)

func aktualisiere(dt: float) -> void:
	var n: Node3D = truck_.knoten
	var p := ort(s, quer)
	var w := winkel_bei(s) + kurs
	var neig := -atan(gefaelle(s))
	n.transform = Transform3D(Basis(Vector3.UP, w) * Basis(Vector3.RIGHT, neig), p)
	var seite := signf(kurve(s))
	truck_.auflieger.rotation = Vector3(0, clampf(kurve(s - 5.0) * 5.0 - kurs * 0.3, -0.4, 0.4) * -0.5, -seite * kippt * 0.09)
	truck_.zug.rotation.z = -seite * kippt * 0.05
	for i in truck_.raeder.size():
		var r: Node3D = truck_.raeder[i]
		r.get_meta("dreh").rotation.x -= v * dt / 0.55
		if i < 2:
			r.rotation.y = -lenk * 0.45
	var vor := Vector3(-sin(winkel_bei(s)), 0, -cos(winkel_bei(s)))
	var kam := ort(maxf(0.0, s - 17.0), quer * 0.6) + Vector3(0, 8.5, 0)
	if s < 17.0:
		kam = p - vor * 17.0 + Vector3(0, 8.5, 0)
	folge(kam, ort(s + 16.0, quer * 0.3) + Vector3(0, 0.5, 0), dt, 5.0)
	var voraus := ""
	for d in [25.0, 50.0, 75.0]:
		var k := kurve(s + d)
		if absf(k) > 0.008:
			var emp := sqrt(2.6 / absf(k)) * 3.6
			voraus = "%s Kurve in %d m – max. %d km/h" % ["<< Links" if k > 0 else "Rechts >>", int(d), int(emp)]
			break
	hinweis = voraus if voraus else "Motorbremse schont die Bremsen. Vor der Kurve bremsen!"

func anzeige() -> Dictionary:
	return {"tasten": ["GAS", "BREMSE", "MOTORBR. " + ("AN" if motorbremse else "AUS")],
		"balken": [["Bremsen heiß", bremse_t, Color(0.35, 0.8, 0.4) if bremse_t < 0.6 else Color(0.95, 0.3, 0.2)], ["Kippgefahr", clampf(kippt, 0, 1), Color(0.95, 0.7, 0.2)]],
		"ziel": "%d km/h  ·  Ladung %d/6  ·  noch %d m" % [int(v * 3.6), ladung, int(maxf(0.0, LAENGE - s))]}

func auto() -> Eingabe:
	var e := Eingabe.new()
	var soll := 17.0
	for d in [0.0, 12.0, 25.0, 40.0, 55.0]:
		var k := kurve(s + d)
		if absf(k) > 0.004:
			soll = minf(soll, sqrt(2.0 / absf(k)) + d * 0.08)
	e.a = v < soll - 1.0
	e.b = v > soll + 0.5
	e.c_neu = not motorbremse
	var k := kurve(s + v * 0.25)
	var dreh_soll := -k * v + (quer - 1.0) * -0.12 + kurs * 1.6
	var roh := dreh_soll / (0.055 * maxf(1.0, v))
	e.stick.x = clampf(roh, -1, 1)
	return e
