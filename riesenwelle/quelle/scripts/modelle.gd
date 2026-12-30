class_name Modelle
## Surfer mit Gelenken und Brett.

static func schillern(versatz: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/schillern.gdshader")
	m.set_shader_parameter("versatz", versatz)
	return m

static func leuchtend(farbe: Color, kraft := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# über 1, damit der Bloom die Lichter erfasst
	m.albedo_color = Color(farbe.r * minf(kraft, 1.35), farbe.g * minf(kraft, 1.35), farbe.b * minf(kraft, 1.35))
	m.emission_enabled = true
	m.emission = farbe
	m.emission_energy_multiplier = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

## Snowboarder. Ursprung = Boardmitte. Das Brett liegt längs zur Fahrtrichtung (-Z),
## der Körper steht seitlich darauf (Blick nach +X).
static func fahrer(eltern: Node3D, farbe_jacke := Color(0.95, 0.16, 0.34), farbe_akzent := Color(0.1, 0.85, 0.75)) -> Dictionary:
	var n := Bau.knoten(eltern)
	var board := Bau.knoten(n)
	var deck := Bau.lack(Color(0.97, 0.95, 0.9))
	var streifen := Bau.lack(farbe_akzent)
	Bau.ball(board, 1.0, deck, Vector3(0, 0.03, 0), Vector3(0.31, 0.05, 1.15))
	Bau.kiste(board, Vector3(0.07, 0.012, 1.95), streifen, Vector3(0, 0.082, 0), Vector3.ZERO, 0.004)
	Bau.kiste(board, Vector3(0.4, 0.012, 0.35), schillern(0.3), Vector3(0, 0.076, 0.55), Vector3.ZERO, 0.004)
	for q in [-0.13, 0.0, 0.13]:
		Bau.kiste(board, Vector3(0.025, 0.14, 0.16), streifen, Vector3(q, -0.07, 0.85), Vector3(0.3, 0, 0), 0.008)
	var jacke := Bau.stoff(Color(0.05, 0.08, 0.11), 0.45)
	var hose := Bau.stoff(Color(0.05, 0.08, 0.11), 0.45)
	var haut := Bau.muster(Color(0.72, 0.47, 0.32), "stoff", 3.0, 0.55, 0.0, false)
	var stiefel := haut
	var handschuh := haut
	var akzent := Bau.stoff(farbe_akzent, 0.6)
	var haare := Bau.stoff(Color(0.82, 0.62, 0.28), 0.8)
	# Körper dreht sich zur Fahrtrichtung: quer zum Brett, Brust nach +X
	var koerper := Bau.knoten(n)
	var beine := []
	var knie := []
	for s in [-1.0, 1.0]:
		var fuss := Vector3(0, 0.14, s * 0.3)
		Bau.kiste(n, Vector3(0.24, 0.08, 0.11), stiefel, fuss, Vector3.ZERO, 0.04)
		var k := Bau.kapsel(koerper, Vector3.ZERO, Vector3(0, 0.3, 0), 0.085, hose)
		var o := Bau.kapsel(koerper, Vector3.ZERO, Vector3(0, 0.3, 0), 0.11, hose)
		beine.append(k)
		knie.append(o)
	var rumpf := Bau.knoten(koerper)
	Bau.teil(rumpf, Bau.zylinder(0.17, 0.18, 14), hose, Vector3(0, 0.02, 0)).scale.x = 0.8
	Bau.teil(rumpf, Bau.zylinder(0.19, 0.46, 16, 0.25), jacke, Vector3(0, 0.3, 0)).scale.x = 0.7
	Bau.kapsel(rumpf, Vector3(0, 0.5, -0.17), Vector3(0, 0.5, 0.17), 0.12, jacke)
	Bau.teil(rumpf, Bau.zylinder(0.205, 0.06, 16), akzent, Vector3(0, 0.3, 0)).scale.x = 0.74
	var kopf := Bau.knoten(rumpf, Vector3(0, 0.72, 0))
	Bau.ball(kopf, 0.125, haut, Vector3.ZERO)
	Bau.ball(kopf, 0.14, haare, Vector3(-0.025, 0.055, 0), Vector3(1.0, 0.75, 1.05))
	Bau.ball(kopf, 0.07, haare, Vector3(-0.11, -0.03, 0), Vector3(0.8, 1.5, 1.3))
	for s in [-1.0, 1.0]:
		Bau.ball(kopf, 0.018, jacke, Vector3(0.115, 0.012, s * 0.045))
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
	# er schaut zur Welle
	for c in n.get_children():
		if c != board:
			c.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * c.transform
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

