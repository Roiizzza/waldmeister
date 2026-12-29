class_name Modelle
## Fahrer mit Gelenken, Board, Stangen, Münzen und Zielbogen.

static func schillern(versatz: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/schillern.gdshader")
	m.set_shader_parameter("versatz", versatz)
	return m

static func leuchtend(farbe: Color, kraft := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.emission_enabled = true
	m.emission = farbe
	m.emission_energy_multiplier = kraft
	return m

## Snowboarder. Ursprung = Boardmitte. Das Brett liegt längs zur Fahrtrichtung (-Z),
## der Körper steht seitlich darauf (Blick nach +X).
static func fahrer(eltern: Node3D, farbe_jacke := Color(0.95, 0.16, 0.34), farbe_akzent := Color(0.1, 0.85, 0.75)) -> Dictionary:
	var n := Bau.knoten(eltern)
	var board := Bau.knoten(n)
	var deck := Bau.stoff(Color(0.08, 0.08, 0.1), 0.3, 0.3)
	Bau.kiste(board, Vector3(0.36, 0.045, 1.25), deck, Vector3(0, 0.04, 0), Vector3.ZERO, 0.02)
	for s in [-1.0, 1.0]:
		# aufgebogene Spitzen
		Bau.kiste(board, Vector3(0.34, 0.04, 0.2), deck, Vector3(0, 0.075, s * 0.7), Vector3(-s * 0.38, 0, 0), 0.018)
		Bau.teil(board, Bau.zylinder(0.17, 0.04, 16), deck, Vector3(0, 0.11, s * 0.79), Vector3(-s * 0.38, 0, 0))
		Bau.kiste(board, Vector3(0.3, 0.012, 0.42), schillern(0.2 + s * 0.15), Vector3(0, 0.068, s * 0.27), Vector3.ZERO, 0.004)
	var jacke := Bau.stoff(farbe_jacke, 0.7)
	var hose := Bau.stoff(Color(0.07, 0.15, 0.24), 0.85)
	var stiefel := Bau.stoff(Color(0.05, 0.05, 0.06), 0.5)
	var haut := Bau.muster(Color(0.75, 0.52, 0.4), "stoff", 3.0, 0.65, 0.0, false)
	var handschuh := Bau.stoff(Color(0.1, 0.1, 0.11), 0.8)
	var akzent := Bau.stoff(farbe_akzent, 0.6)
	# Körper dreht sich zur Fahrtrichtung: quer zum Brett, Brust nach +X
	var koerper := Bau.knoten(n)
	var beine := []
	var knie := []
	for s in [-1.0, 1.0]:
		var fuss := Vector3(0, 0.16, s * 0.3)
		Bau.kiste(n, Vector3(0.3, 0.17, 0.17), stiefel, fuss, Vector3.ZERO, 0.06)
		Bau.kiste(n, Vector3(0.34, 0.03, 0.2), deck, fuss - Vector3(0, 0.085, 0), Vector3.ZERO, 0.01)
		var k := Bau.kapsel(koerper, Vector3.ZERO, Vector3(0, 0.3, 0), 0.085, hose)
		var o := Bau.kapsel(koerper, Vector3.ZERO, Vector3(0, 0.3, 0), 0.11, hose)
		beine.append(k)
		knie.append(o)
	var rumpf := Bau.knoten(koerper)
	Bau.teil(rumpf, Bau.zylinder(0.17, 0.18, 14), hose, Vector3(0, 0.02, 0)).scale.x = 0.8
	Bau.teil(rumpf, Bau.zylinder(0.19, 0.46, 16, 0.25), jacke, Vector3(0, 0.3, 0)).scale.x = 0.7
	Bau.kapsel(rumpf, Vector3(0, 0.5, -0.17), Vector3(0, 0.5, 0.17), 0.12, jacke)
	Bau.teil(rumpf, Bau.zylinder(0.205, 0.06, 16), akzent, Vector3(0, 0.3, 0)).scale.x = 0.74
	Bau.rohr(rumpf, Vector3(0.155, 0.12, 0), Vector3(0.178, 0.5, 0), 0.012, stiefel, 6)
	Bau.kiste(rumpf, Vector3(0.16, 0.34, 0.26), akzent, Vector3(-0.19, 0.33, 0), Vector3.ZERO, 0.08)
	var kopf := Bau.knoten(rumpf, Vector3(0, 0.72, 0))
	Bau.ball(kopf, 0.125, haut, Vector3.ZERO)
	var helm := SphereMesh.new()
	helm.radius = 0.15
	helm.height = 0.15
	helm.is_hemisphere = true
	Bau.teil(kopf, helm, Bau.lack(Color(0.95, 0.95, 0.97)), Vector3(0, 0.02, 0))
	Bau.teil(kopf, Bau.zylinder(0.152, 0.025, 18), akzent, Vector3(0, 0.025, 0))
	Bau.kapsel(kopf, Vector3(0.115, 0.0, -0.065), Vector3(0.115, 0.0, 0.065), 0.045, schillern(0.0))
	Bau.kapsel(kopf, Vector3(0.09, -0.08, -0.04), Vector3(0.09, -0.08, 0.04), 0.05, handschuh)
	var arme := []
	var ellbogen := []
	for s in [-1.0, 1.0]:
		var a := Bau.knoten(rumpf, Vector3(0, 0.49, s * 0.25))
		Bau.kapsel(a, Vector3.ZERO, Vector3(0, -0.27, 0), 0.078, jacke)
		var e := Bau.knoten(a, Vector3(0, -0.28, 0))
		Bau.kapsel(e, Vector3.ZERO, Vector3(0, -0.23, 0), 0.066, jacke)
		Bau.ball(e, 0.075, handschuh, Vector3(0, -0.3, 0), Vector3(1, 1.2, 1))
		arme.append(a)
		ellbogen.append(e)
		Bau.verschmelze(a)
		Bau.verschmelze(e)
	Bau.verschmelze(kopf)
	Bau.verschmelze(rumpf)
	Bau.verschmelze(board)
	Bau.verschmelze(n)
	return {"knoten": n, "board": board, "koerper": koerper, "rumpf": rumpf, "kopf": kopf, "beine": beine, "knie": knie, "arme": arme, "ellbogen": ellbogen}

## Haltung: hocke 0..1, grab 0..1, neigung = in die Kurve legen, zeit für Flattern
static func pose(m: Dictionary, hocke: float, grab: float, balance: float, zeit: float) -> void:
	var huefte := Vector3(balance * 0.05 - grab * 0.04, 0.9 - hocke * 0.32 - grab * 0.18, 0)
	m.rumpf.position = huefte
	m.rumpf.rotation = Vector3(0, 0, -0.18 - hocke * 0.55 - grab * 0.3)
	m.kopf.rotation = Vector3(0, -0.5 * (1.0 - grab), 0.15 + hocke * 0.45)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var fuss := Vector3(0, 0.22, s * 0.3)
		var knie := (fuss + huefte) * 0.5 + Vector3(0.1 + hocke * 0.2 + grab * 0.2, 0, s * 0.07)
		for q in [[m.beine[i], fuss, knie], [m.knie[i], knie, huefte + Vector3(0, 0, s * 0.11)]]:
			var d: Vector3 = q[2] - q[1]
			var b := Bau.richtung(d)
			b.y *= d.length() / 0.3
			q[0].transform = Transform3D(b, (q[1] + q[2]) * 0.5)
		var flattern := sin(zeit * 7.0 + i * 2.0) * 0.06
		m.arme[i].rotation = Vector3(-s * (0.95 + flattern + balance * s * 0.8 - hocke * 0.4), 0, 0.3 + hocke * 0.5)
		m.ellbogen[i].rotation = Vector3(0, 0, 0.5)
	if grab > 0.01:
		# vordere Hand ans Brett, hintere in die Höhe
		m.arme[0].rotation = m.arme[0].rotation.lerp(Vector3(-0.15, 0, 0.55), grab)
		m.ellbogen[0].rotation = Vector3(0, 0, 0.1)
		m.arme[1].rotation = m.arme[1].rotation.lerp(Vector3(-2.5, 0, -0.2), grab)

static func stange(eltern: Node3D, p: Piste, r: Dictionary) -> void:
	var a := Vector3(r.x, p.rail_hoehe(r, r.s), -r.s)
	var b := Vector3(r.x, p.rail_hoehe(r, r.s + r.l), -(r.s + r.l))
	var stahl := Bau.stahl()
	var farbe := leuchtend(Color(1.0, 0.45, 0.05) if r.art == "rail" else Color(0.1, 0.8, 0.95), 1.6)
	if r.art == "rail":
		Bau.rohr(eltern, a, b, 0.09, stahl, 10)
		for s in [-1.0, 1.0]:
			Bau.rohr(eltern, a + Vector3(s * 0.09, -0.04, 0), b + Vector3(s * 0.09, -0.04, 0), 0.02, farbe, 5)
	else:
		var d := b - a
		var kasten := Bau.kiste(eltern, Vector3(0.9, 0.24, 1.0), Bau.lack(Color(0.16, 0.2, 0.55)), (a + b) / 2.0 - Vector3(0, 0.13, 0), Vector3(atan2(d.y, -d.z), 0, 0), 0.05)
		kasten.scale.z = d.length()
		for s in [-1.0, 1.0]:
			Bau.rohr(eltern, a + Vector3(s * 0.45, 0, 0), b + Vector3(s * 0.45, 0, 0), 0.04, farbe, 6)
	var i := 0.0
	while i <= r.l:
		var oben := a.lerp(b, i / r.l)
		Bau.rohr(eltern, Vector3(oben.x, p.boden(r.x, r.s + i) - 0.1, oben.z), oben - Vector3(0, 0.08, 0), 0.06, stahl, 6)
		i += 4.0

static func bogen(eltern: Node3D, p: Piste, s: float, text: String, farbe: Color) -> void:
	var n := Bau.knoten(eltern, Vector3(0, p.grund(s), -s))
	var w := p.breite + 0.5
	var lack := Bau.lack(farbe)
	for x in [-w, w]:
		Bau.rohr(n, Vector3(x, p.boden(x, s) - p.grund(s) - 0.5, 0), Vector3(x, 10.6, 0), 0.3, lack)
		Bau.ball(n, 0.35, leuchtend(farbe.lightened(0.3), 3.0), Vector3(x, 10.8, 0))
	Bau.kiste(n, Vector3(w * 2.0, 1.1, 0.25), lack, Vector3(0, 10.0, 0))
	var l := Label3D.new()
	l.text = text
	l.font_size = 120
	l.pixel_size = 0.0075
	l.outline_size = 30
	l.position = Vector3(0, 10.0, 0.16)
	n.add_child(l)
