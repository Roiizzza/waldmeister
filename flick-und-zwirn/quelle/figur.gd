class_name Figur
extends Node3D
# Rolle 0 = Zwirn (Garnrolle auf dem Kopf), Rolle 1 = Flick (Nadel auf dem Rücken)
var koerper := Node3D.new()
var beine: Array[MeshInstance3D] = []
var arme: Array[MeshInstance3D] = []
var zeit := 0.0
var huepf := 0.0
var gr := 1.0

func _init(r: int) -> void:
	add_child(koerper)
	var haut := Color("3aa6a8") if r == 0 else Color("ef6b57")
	var hell := haut.lightened(0.45)
	var dunkel := haut.darkened(0.3)
	var m := Formen.mat(haut)
	Formen.neu(koerper, Formen.box(Vector3(0.44, 0.42, 0.34), 0.15), m, Vector3(0, 0.36, 0))
	Formen.neu(koerper, Formen.box(Vector3(0.3, 0.26, 0.06), 0.03), Formen.mat(hell), Vector3(0, 0.34, 0.165))
	Formen.neu(koerper, Formen.box(Vector3(0.58, 0.46, 0.44), 0.18), m, Vector3(0, 0.78, 0))
	for s in [-1, 1]:
		var auge := Formen.neu(koerper, Formen.zyl(0.075, 0.04, 16), Formen.mat(Color("2b2540"), 0, 0.3), Vector3(s * 0.13, 0.8, 0.225), Vector3(PI / 2, 0, 0))
		Formen.neu(auge, Formen.kugel(0.022), Formen.mat(Color.WHITE, 0.6), Vector3(0.02, 0.025, -0.02))
		Formen.neu(koerper, Formen.kugel(0.05), Formen.mat(Color("ff9d8a") if r == 0 else Color("ffc38a")), Vector3(s * 0.22, 0.69, 0.19))
		arme.append(Formen.neu(koerper, Formen.box(Vector3(0.13, 0.3, 0.14), 0.06), Formen.mat(dunkel), Vector3(s * 0.28, 0.38, 0)))
		beine.append(Formen.neu(koerper, Formen.box(Vector3(0.16, 0.2, 0.2), 0.07), Formen.mat(dunkel), Vector3(s * 0.12, 0.1, 0)))
	Formen.neu(koerper, Formen.box(Vector3(0.12, 0.025, 0.02), 0.01), Formen.mat(Color("2b2540")), Vector3(0, 0.69, 0.225))
	if r == 0:
		var h := Formen.mat(Color("d9a566"))
		Formen.neu(koerper, Formen.zyl(0.2, 0.05), h, Vector3(0, 1.03, 0))
		Formen.neu(koerper, Formen.zyl(0.15, 0.2), Formen.mat(Color("ffd25e")), Vector3(0, 1.14, 0))
		for i in 3: Formen.neu(koerper, Formen.zyl(0.158, 0.02), Formen.mat(Color("e8b13c")), Vector3(0, 1.08 + i * 0.06, 0))
		Formen.neu(koerper, Formen.zyl(0.2, 0.05), h, Vector3(0, 1.26, 0))
	else:
		var silber := Formen.mat(Color("dfe6f2"), 0.15, 0.25)
		Formen.neu(koerper, Formen.zyl(0.03, 1.15, 10, 0.02), silber, Vector3(0.05, 0.75, -0.26), Vector3(0, 0, -0.6))
		Formen.neu(koerper, Formen.kugel(0.06), silber, Vector3(0.38, 1.23, -0.26))
		for s in [-1, 1]: # Stoffohren
			Formen.neu(koerper, Formen.box(Vector3(0.17, 0.26, 0.1), 0.05), m, Vector3(s * 0.2, 1.05, 0), Vector3(0, 0, -s * 0.25))
		Formen.neu(koerper, Formen.box(Vector3(0.2, 0.2, 0.03), 0.015), Formen.mat(Color("ffd25e")), Vector3(-0.14, 0.93, 0.2), Vector3(-0.3, 0, 0.2))

func bewege(ziel: Vector3, blick: Vector2, tempo: float, groesse: float, dt: float) -> void:
	position = ziel
	gr = lerpf(gr, groesse, 1 - exp(-dt * 10))
	if blick.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(blick.x, blick.y), 1 - exp(-dt * 14))
	zeit += dt * (12.0 if tempo > 0.3 else 2.4)
	huepf = maxf(0, huepf - dt * 3)
	var s := sin(zeit)
	var geht := tempo > 0.3
	koerper.position.y = absf(s) * 0.07 if geht else 0.0
	koerper.position.y += sin(huepf * PI) * 0.5
	koerper.rotation.z = s * 0.06 if geht else 0.0
	var q := 0.0 if geht else s * 0.02
	koerper.scale = Vector3(1 - q, 1 + q, 1 - q) * gr
	for i in 2:
		var v := s * (1 if i == 0 else -1) * (0.8 if geht else 0.0)
		beine[i].position.z = v * 0.14
		arme[i].rotation.x = -v * 0.9 if huepf <= 0 else -2.6
