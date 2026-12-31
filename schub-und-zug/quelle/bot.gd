class_name Bot
extends Node3D
# Spielfiguren. g 0: Schub (Räumschild) und Zug (Seilwinde). g 1: Plus und Minus (schwebende Magnetbots)
const FARBE := [[Color("f29a2e"), Color("2f9fb0")], [Color("ee4b5a"), Color("3f7df0")]]
var g := 0
var r := 0
var koerper := Node3D.new()
var augen: Array[Node3D] = []
var raeder: Array[Node3D] = []
var ring: MeshInstance3D
var magnet: Node3D
var zeit := randf() * 5
var blinzel := 2.0
var tempo := 0.0
var alt_pos := Vector3.INF
var ziel_dreh := 0.0
var druck := 0.0      # Anstrengung beim Schieben, Ziehen, Stoßen

func _init(spiel: int, rolle: int) -> void:
	g = spiel
	r = rolle
	add_child(koerper)
	var f: Color = FARBE[g][r]
	var m := Formen.mat(f, 0, 0.45)
	var dunkel := Formen.mat(Color("2c2f45"), 0, 0.5)
	var hell := Formen.mat(f.lightened(0.55), 0, 0.5)
	var stahl := Formen.mat(Color("cfd6e2"), 0, 0.3)
	if g == 0:
		for s in [-1, 1]:
			Formen.neu(koerper, Formen.box(Vector3(0.17, 0.24, 0.66), 0.1), dunkel, Vector3(s * 0.27, 0.13, 0))
			for q in 3:
				var rad := Formen.neu(koerper, Formen.zyl(0.075, 0.19, 12), stahl, Vector3(s * 0.27, 0.13, -0.2 + q * 0.2), Vector3(0, 0, PI / 2))
				raeder.append(rad)
		Formen.neu(koerper, Formen.box(Vector3(0.5, 0.36, 0.52), 0.12), m, Vector3(0, 0.4, 0))
		if r == 0:
			Formen.neu(koerper, Formen.box(Vector3(0.74, 0.34, 0.08), 0.035), stahl, Vector3(0, 0.23, 0.42), Vector3(-0.12, 0, 0))
			for s in [-1, 1]: Formen.neu(koerper, Formen.box(Vector3(0.07, 0.07, 0.24), 0.02), dunkel, Vector3(s * 0.2, 0.22, 0.3))
			for q in 4: Formen.neu(koerper, Formen.box(Vector3(0.09, 0.05, 0.02), 0.008), dunkel, Vector3(-0.27 + q * 0.18, 0.33, 0.47), Vector3(-0.12, 0, 0.6))
			Formen.neu(koerper, Formen.zyl(0.045, 0.26, 10), dunkel, Vector3(-0.17, 0.66, -0.17))
		else:
			var w := Formen.neu(koerper, Formen.zyl(0.14, 0.4, 18), stahl, Vector3(0, 0.42, 0.3), Vector3(0, 0, PI / 2))
			for q in 5: Formen.neu(w, Formen.zyl(0.152, 0.035), Formen.mat(Color("e8b75c")), Vector3(0, -0.14 + q * 0.07, 0))
			raeder.append(w)
			var h := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = 0.07
			t.outer_radius = 0.12
			h.mesh = t
			h.material_override = Formen.mat(Color("ffd25e"), 0.1, 0.3)
			h.position = Vector3(0, 0.22, 0.44)
			h.rotation.x = 0.3
			koerper.add_child(h)
	else:
		Formen.neu(koerper, Formen.kugel(0.33), m, Vector3(0, 0.42, 0)).scale = Vector3(1, 0.86, 1)
		Formen.neu(koerper, Formen.zyl(0.355, 0.07, 28), dunkel, Vector3(0, 0.38, 0))
		Formen.neu(koerper, Formen.zyl(0.1, 0.1, 18, 0.2), Formen.mat(Color("8ff3ff"), 0.9), Vector3(0, 0.12, 0))
		magnet = Node3D.new()
		magnet.position = Vector3(0, 0.86, 0)
		koerper.add_child(magnet)
		for s in [-1, 1]:
			Formen.neu(magnet, Formen.box(Vector3(0.1, 0.22, 0.12), 0.03), m, Vector3(s * 0.14, 0.02, 0))
			Formen.neu(magnet, Formen.box(Vector3(0.11, 0.1, 0.13), 0.02), stahl, Vector3(s * 0.14, 0.17, 0))
		Formen.neu(magnet, Formen.box(Vector3(0.38, 0.11, 0.12), 0.05), m, Vector3(0, -0.09, 0))
		var z := Formen.mat(Color.WHITE, 0.5)
		Formen.neu(koerper, Formen.box(Vector3(0.2, 0.055, 0.04), 0.015), z, Vector3(0, 0.27, 0.31), Vector3(0.35, 0, 0))
		if r == 0: Formen.neu(koerper, Formen.box(Vector3(0.055, 0.2, 0.04), 0.015), z, Vector3(0, 0.27, 0.31), Vector3(0.35, 0, 0))
	# Kopf mit Bildschirmgesicht
	var ky := 0.68 if g == 0 else 0.5
	var kz := 0.02 if g == 0 else 0.13
	if g == 0: Formen.neu(koerper, Formen.box(Vector3(0.52, 0.34, 0.42), 0.13), hell, Vector3(0, ky, 0.02))
	Formen.neu(koerper, Formen.box(Vector3(0.42, 0.22, 0.08), 0.035), dunkel, Vector3(0, ky + 0.01, kz + 0.2))
	for s in [-1, 1]:
		var a := Node3D.new()
		a.position = Vector3(s * 0.1, ky + 0.01, kz + 0.245)
		koerper.add_child(a)
		augen.append(a)
		Formen.neu(a, Formen.box(Vector3(0.075, 0.12, 0.02), 0.009), Formen.mat(Color("9ff6ff") if r == 1 else Color("fff0a0"), 1.0))
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.4
	tm.outer_radius = 0.47
	ring.mesh = tm
	ring.material_override = Formen.mat(Color.WHITE, 0.8)
	ring.scale.y = 0.25
	ring.position.y = 0.03
	add_child(ring)

func schau(d: Vector3) -> void:
	if Vector2(d.x, d.z).length() > 0.01: ziel_dreh = atan2(d.x, d.z)

func _process(dt: float) -> void:
	zeit += dt
	if alt_pos != Vector3.INF:
		var v := position.distance_to(alt_pos) / maxf(dt, 0.001)
		tempo = lerpf(tempo, minf(v, 6), 1 - exp(-dt * 12))
	alt_pos = position
	rotation.y = lerp_angle(rotation.y, ziel_dreh, 1 - exp(-dt * 16))
	druck = maxf(0, druck - dt * 2.5)
	ring.rotation.y = -rotation.y
	var gang := clampf(tempo / 4, 0, 1)
	if g == 0:
		koerper.position.y = absf(sin(zeit * 17)) * 0.025 * gang
		koerper.rotation.x = -0.1 * gang + (0.16 if r == 0 else -0.16) * druck
		koerper.scale = Vector3(1 - 0.02 * sin(zeit * 3), 1 + 0.02 * sin(zeit * 3), 1)
		for w in raeder: w.rotate_object_local(Vector3.UP, dt * tempo * 5)
	else:
		koerper.position.y = 0.09 + sin(zeit * 2.4) * 0.04
		koerper.rotation.x = 0.22 * gang + (-0.35 if r == 0 else 0.35) * druck
		koerper.rotation.z = sin(zeit * 1.7) * 0.04
		magnet.rotation.y += dt * (0.7 + druck * 14)
		magnet.scale = Vector3.ONE * (1 + druck * 0.35)
	blinzel -= dt
	if blinzel < 0: blinzel = randf_range(1.6, 4.5)
	for a in augen: a.scale.y = 0.12 if blinzel < 0.1 else 1.0
