class_name Figur
extends Node3D
# Rolle 0 = Zwirn (Garnrolle auf dem Kopf), Rolle 1 = Flick (Nadel auf dem Rücken)
var koerper := Node3D.new()
var kopf := Node3D.new()
var beine: Array[Node3D] = []
var arme: Array[Node3D] = []
var augen: Array[Node3D] = []
var ohren: Array[Node3D] = []
var rolle: Node3D
var zeit := 0.0
var lauf := 0.0       # Schrittphase
var gang := 0.0       # 0 steht, 1 läuft
var huepf := 0.0
var gr := 1.0
var blinzel := 2.0
var neig := 0.0
var schritt := false  # wahr in dem Bild, in dem ein Fuß aufsetzt

func _init(r: int) -> void:
	add_child(koerper)
	koerper.add_child(kopf)
	kopf.position.y = 0.6
	var haut := Color("2fa3a6") if r == 0 else Color("f0654f")
	var hell := haut.lightened(0.5)
	var dunkel := haut.darkened(0.28)
	var tinte := Formen.mat(Color("2b2540"), 0, 0.3)
	var naht := Formen.mat(hell)
	var m := Formen.mat(haut)
	Formen.neu(koerper, Formen.box(Vector3(0.46, 0.42, 0.36), 0.16), m, Vector3(0, 0.38, 0))
	Formen.neu(koerper, Formen.box(Vector3(0.3, 0.26, 0.06), 0.03), naht, Vector3(0, 0.36, 0.17))
	for q in 3: Formen.neu(koerper, Formen.box(Vector3(0.07, 0.018, 0.02), 0.008), Formen.mat(dunkel), Vector3(0, 0.29 + q * 0.07, 0.205))
	Formen.neu(kopf, Formen.box(Vector3(0.66, 0.52, 0.5), 0.21), m, Vector3(0, 0.24, 0))
	for s in [-1, 1]:
		var auge := Node3D.new()
		auge.position = Vector3(s * 0.15, 0.25, 0.25)
		kopf.add_child(auge)
		augen.append(auge)
		Formen.neu(auge, Formen.zyl(0.1, 0.04, 20), Formen.mat(Color.WHITE), Vector3.ZERO, Vector3(PI / 2, 0, 0))
		Formen.neu(auge, Formen.zyl(0.066, 0.05, 18), tinte, Vector3(0, -0.005, 0.01), Vector3(PI / 2, 0, 0))
		Formen.neu(auge, Formen.kugel(0.024), Formen.mat(Color.WHITE, 0.6), Vector3(0.025, 0.028, 0.035))
		Formen.neu(kopf, Formen.kugel(0.055), Formen.mat(Color("ff9d8a") if r == 0 else Color("ffc38a")), Vector3(s * 0.26, 0.13, 0.19))
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.25, 0.5, 0)
		koerper.add_child(arm)
		arme.append(arm)
		Formen.neu(arm, Formen.box(Vector3(0.14, 0.28, 0.15), 0.065), Formen.mat(dunkel), Vector3(s * 0.05, -0.12, 0), Vector3(0, 0, s * 0.3))
		var bein := Node3D.new()
		bein.position = Vector3(s * 0.12, 0.2, 0)
		koerper.add_child(bein)
		beine.append(bein)
		Formen.neu(bein, Formen.box(Vector3(0.18, 0.2, 0.25), 0.08), Formen.mat(dunkel), Vector3(0, -0.1, 0.02))
	Formen.neu(kopf, Formen.box(Vector3(0.13, 0.03, 0.02), 0.01), tinte, Vector3(0, 0.1, 0.25))
	if r == 0:
		rolle = Node3D.new()
		rolle.position.y = 0.5
		kopf.add_child(rolle)
		var h := Formen.mat(Color("d9a566"))
		Formen.neu(rolle, Formen.zyl(0.24, 0.06), h, Vector3(0, 0.02, 0))
		Formen.neu(rolle, Formen.zyl(0.17, 0.24), Formen.mat(Color("ffd25e")), Vector3(0, 0.16, 0))
		for i in 4: Formen.neu(rolle, Formen.zyl(0.182, 0.028), Formen.mat(Color("e0a63a")), Vector3(0, 0.08 + i * 0.055, 0), Vector3(0.09, 0, 0))
		Formen.neu(rolle, Formen.zyl(0.24, 0.06), h, Vector3(0, 0.3, 0))
		Formen.neu(rolle, Formen.zyl(0.06, 0.08), Formen.mat(Color("5a3b4c")), Vector3(0, 0.31, 0))
	else:
		var silber := Formen.mat(Color("e8eef8"), 0.12, 0.2)
		var nadel := Node3D.new()
		nadel.position = Vector3(0, 0.62, -0.27)
		nadel.rotation.z = -0.62
		koerper.add_child(nadel)
		Formen.neu(nadel, Formen.zyl(0.0, 0.2, 10, 0.034), silber, Vector3(0, -0.62, 0))
		Formen.neu(nadel, Formen.zyl(0.034, 1.05, 10), silber)
		Formen.neu(nadel, Formen.kugel(0.085), Formen.mat(Color("ffd25e"), 0.1, 0.3), Vector3(0, 0.55, 0))
		for s in [-1, 1]:
			var ohr := Node3D.new()
			ohr.position = Vector3(s * 0.21, 0.42, 0)
			kopf.add_child(ohr)
			ohren.append(ohr)
			Formen.neu(ohr, Formen.box(Vector3(0.2, 0.34, 0.12), 0.055), m, Vector3(0, 0.12, 0), Vector3(0, 0, -s * 0.22))
			Formen.neu(ohr, Formen.box(Vector3(0.1, 0.2, 0.03), 0.014), naht, Vector3(s * 0.01, 0.12, 0.06), Vector3(0, 0, -s * 0.22))
		Formen.neu(kopf, Formen.box(Vector3(0.2, 0.2, 0.04), 0.018), Formen.mat(Color("ffd25e")), Vector3(-0.17, 0.42, 0.19), Vector3(-0.55, 0, 0.2))
		Formen.neu(koerper, Formen.box(Vector3(0.44, 0.1, 0.4), 0.05), Formen.mat(Color("5b7fd1")), Vector3(0, 0.58, 0))

func bewege(ziel: Vector3, blick: Vector2, tempo: float, groesse: float, dt: float) -> void:
	position = ziel
	gr = lerpf(gr, groesse, 1 - exp(-dt * 9))
	zeit += dt
	var dreh := 0.0
	if blick.length() > 0.1:
		var w := atan2(blick.x, blick.y)
		dreh = clampf(angle_difference(rotation.y, w), -1, 1)
		rotation.y = lerp_angle(rotation.y, w, 1 - exp(-dt * 13))
	gang = lerpf(gang, clampf(tempo, 0, 1), 1 - exp(-dt * 12))
	neig = lerpf(neig, dreh, 1 - exp(-dt * 8))
	var vorher := sin(lauf)
	lauf += dt * 13.0 * maxf(gang, 0.001) / sqrt(maxf(gr, 0.4))
	var s := sin(lauf)
	schritt = gang > 0.4 and signf(s) != signf(vorher)
	huepf = maxf(0, huepf - dt * 2.8)
	var sprung := sin(huepf * PI)
	# beim Absetzen stauchen, in der Luft strecken
	var fed := absf(cos(lauf)) * gang
	var atem := sin(zeit * 2.6) * 0.018 * (1 - gang)
	var hoch := 1 + atem + (fed - 0.5) * 0.09 * gang + sprung * 0.12
	koerper.scale = Vector3(2 - hoch, hoch, 2 - hoch) * gr
	koerper.position.y = (absf(s) * 0.09 * gang + sprung * 0.55) * gr
	koerper.rotation.x = 0.16 * gang
	koerper.rotation.z = -neig * 0.22 * gang + s * 0.05 * gang
	kopf.rotation.z = -s * 0.06 * gang + sin(zeit * 1.3) * 0.03 * (1 - gang)
	kopf.rotation.x = -0.12 * gang + sin(zeit * 2.6) * 0.02
	for i in 2:
		var v := s * (1 if i == 0 else -1) * gang
		beine[i].rotation.x = -v * 0.95
		beine[i].position.y = 0.2 + maxf(0, -cos(lauf + (0.0 if i == 0 else PI))) * 0.05 * gang
		arme[i].rotation.x = v * 1.0 - sprung * 2.4
	for i in ohren.size(): ohren[i].rotation.x = -0.35 * gang + s * 0.18 * gang + sin(zeit * 2 + i) * 0.04 - sprung * 0.5
	if rolle: rolle.rotation.y += dt * (1.5 * gang + huepf * 22)
	blinzel -= dt
	if blinzel < 0: blinzel = randf_range(1.8, 4.5)
	for a in augen: a.scale.y = 0.12 if blinzel < 0.11 else 1.0
