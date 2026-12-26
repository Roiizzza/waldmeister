class_name Buggy
extends Fahrzeug
## Wüstenbuggy mit Rohrkäfig. Räder drehen, lenken und federn, der Aufbau neigt sich.

var schub := 0.0
var aufbau: Node3D          ## federnder Teil
var _raeder: Array[Node3D] = []
var _flammen: Array[MeshInstance3D] = []
var staub: CPUParticles3D
var _dreh := 0.0
var fahrer: MeshInstance3D  ## wird beim Umsteigen ausgeblendet

func _rad(breit: float, r: float) -> ArrayMesh:
	var k := Node3D.new(); var g := m(Color(0.04, 0.04, 0.042), 0.35, 0.9); var fe := m(Color(0.78, 0.78, 0.76), 0.2, 0.3)
	var b := breit * 0.5
	Formen.instanz(k, Formen.ring([Vector3(-b * 0.8, 0, 0), Vector3(-b, 0, 0), Vector3(-b * 0.75, 0, 0), Vector3(b * 0.75, 0, 0), Vector3(b, 0, 0), Vector3(b * 0.8, 0, 0)], [r * 0.58, r * 0.84, r * 0.97, r * 0.97, r * 0.84, r * 0.58], 26), g)
	for i in 18:   # grobe Stollen
		for s in 2:
			var w := TAU * (i + s * 0.5) / 18; var q := Formen.instanz(k, Formen.kasten(Vector3(breit * 0.46, 0.05, 0.075), 0.01), g, Vector3((s - 0.5) * breit * 0.52, cos(w) * r * 0.985, sin(w) * r * 0.985)); q.rotation.x = w
	for x in [-1.0, 1.0]:
		Formen.instanz(k, Formen.ring([Vector3(x * b * 0.74, 0, 0), Vector3(x * b * 0.84, 0, 0)], r * 0.58, 20), fe)
		for i in 5: var w := TAU * i / 5; var q := Formen.instanz(k, Formen.kasten(Vector3(0.03, r * 0.24, 0.07), 0.01), g, Vector3(x * b * 0.86, cos(w) * r * 0.36, sin(w) * r * 0.36)); q.rotation.x = w
	var x := backe(k); k.free(); return x

func baue(mat: ShaderMaterial, gischt_mat: Material) -> void:
	basis_mat = mat; aufbau = Node3D.new(); add_child(aufbau)
	var teile := Node3D.new(); var lack := m(HAUPT, 0.2, 0.25); var weiss := m(Color(0.94, 0.94, 0.90), 0.2, 0.3); var orange := m(Color(0.95, 0.20, 0.02), 0.15, 0.3)
	var rohr := m(Color(0.07, 0.07, 0.08), 0.15, 0.35); var dunkel := m(Color(0.05, 0.05, 0.055), 0.2, 0.7); var alu := m(Color(0.70, 0.70, 0.70), 0.2, 0.3)
	Formen.instanz(teile, Formen.kasten(Vector3(1.05, 0.16, 2.9), 0.04), dunkel, Vector3(0, 0.50, 0))
	Formen.instanz(teile, Formen.ring([Vector3(0, 0, -1.75), Vector3(0, 0.02, -1.62), Vector3(0, 0.08, -1.1), Vector3(0, 0.14, -0.5), Vector3(0, 0.14, -0.25)], [0.10, 0.24, 0.36, 0.42, 0.36], 20), lack, Vector3(0, 0.66, 0)).scale = Vector3(1.35, 0.72, 1)
	Formen.instanz(teile, Formen.kasten(Vector3(0.24, 0.05, 1.2), 0.02), weiss, Vector3(0, 0.97, -0.92), Vector3(0.10, 0, 0))
	for x in [-1.0, 1.0]:
		Formen.instanz(teile, Formen.kasten(Vector3(0.20, 0.36, 1.35), 0.07), lack, Vector3(x * 0.68, 0.72, 0.18))
		Formen.instanz(teile, Formen.kasten(Vector3(0.215, 0.08, 1.2), 0.02), orange, Vector3(x * 0.68, 0.76, 0.18))
		Formen.instanz(teile, Formen.kasten(Vector3(0.46, 0.05, 0.95), 0.02), lack, Vector3(x * 0.98, 1.10, 1.02), Vector3(-0.10, 0, 0))   # Kotflügel
		# Käfig
		Formen.instanz(teile, Formen.ring([Vector3(x * 0.60, 0.80, -0.55), Vector3(x * 0.54, 1.38, -0.20), Vector3(x * 0.50, 1.66, 0.12), Vector3(x * 0.50, 1.68, 0.62), Vector3(x * 0.56, 1.20, 1.15), Vector3(x * 0.60, 0.72, 1.45)], 0.036, 8), rohr)
		Formen.instanz(teile, Formen.ring([Vector3(x * 0.60, 0.60, 0.62), Vector3(x * 0.50, 1.68, 0.62)], 0.034, 8), rohr)
		# Achsen und Dämpfer
		for z in [-1.18, 1.10]:
			kapsel(teile, Vector3(x * 0.40, 0.48, z), Vector3(x * 0.92, 0.46, z), 0.04, rohr); kapsel(teile, Vector3(x * 0.42, 1.02, z * 0.96), Vector3(x * 0.80, 0.52, z), 0.035, orange)
		Formen.instanz(teile, Formen.ring([Vector3(x * 0.26, 0.66, 1.42), Vector3(x * 0.30, 0.72, 1.70), Vector3(x * 0.32, 0.92, 1.82)], 0.055, 10), alu)
	for q in [[1.66, 0.12], [1.68, 0.62]]: kapsel(teile, Vector3(-0.50, q[0], q[1]), Vector3(0.50, q[0], q[1]), 0.034, rohr)
	kapsel(teile, Vector3(-0.52, 1.68, 0.62), Vector3(0.56, 0.85, 0.62), 0.028, rohr); kapsel(teile, Vector3(-0.56, 1.20, 1.15), Vector3(0.56, 1.20, 1.15), 0.03, rohr)
	Formen.instanz(teile, Formen.kasten(Vector3(1.02, 0.035, 0.66), 0.012), lack, Vector3(0, 1.72, 0.36))
	for x in [-0.33, -0.11, 0.11, 0.33]: Formen.instanz(teile, Formen.ring([Vector3(0, 0, 0), Vector3(0, 0, 0.09)], 0.075, 12), weiss, Vector3(x, 1.80, 0.02))
	# Motor, Heck, Ersatzrad
	Formen.instanz(teile, Formen.kasten(Vector3(0.62, 0.40, 0.55), 0.05), alu, Vector3(0, 0.80, 1.20))
	for i in 4: Formen.instanz(teile, Formen.kasten(Vector3(0.66, 0.03, 0.50), 0.01), dunkel, Vector3(0, 0.70 + i * 0.09, 1.20))
	kapsel(teile, Vector3(-0.78, 0.62, 1.72), Vector3(0.78, 0.62, 1.72), 0.045, rohr); kapsel(teile, Vector3(-0.62, 0.62, -1.78), Vector3(0.62, 0.62, -1.78), 0.045, rohr)
	Formen.instanz(teile, Formen.kasten(Vector3(0.95, 0.05, 0.40), 0.015), weiss, Vector3(0, 1.36, 1.42), Vector3(-0.22, 0, 0))   # Heckflügel
	for x in [-0.5, 0.5]: Formen.instanz(teile, Formen.kasten(Vector3(0.03, 0.26, 0.42), 0.01), orange, Vector3(x, 1.36, 1.42))
	Formen.instanz(aufbau, backe(teile), vertexmat(0.35, 0.22)); teile.free()
	for x in [-0.52, 0.52]:
		var li := m(Color(1.0, 0.05, 0.02), 0.0, 0.3); li.set_shader_parameter("leuchten", 1.4); Formen.instanz(aufbau, Formen.kasten(Vector3(0.20, 0.09, 0.05), 0.02), li, Vector3(x, 0.80, 1.70))
	# Fahrer
	var f := Node3D.new(); var stoff := m(HAUPT, 0.08, 0.55)
	Formen.instanz(f, Formen.ring([Vector3(0, 0.55, 0.32), Vector3(0, 0.80, 0.34), Vector3(0, 1.10, 0.28), Vector3(0, 1.24, 0.24)], [0.17, 0.19, 0.20, 0.09], 14), stoff).scale = Vector3(1.15, 1, 0.9)
	for x in [-1.0, 1.0]: kapsel(f, Vector3(x * 0.24, 1.12, 0.24), Vector3(x * 0.34, 0.92, -0.05), 0.055, stoff); kapsel(f, Vector3(x * 0.34, 0.92, -0.05), Vector3(x * 0.15, 0.98, -0.34), 0.048, stoff)
	kopf(f, Vector3(0, 1.34, 0.20)); Formen.instanz(f, Formen.kasten(Vector3(0.44, 0.62, 0.10), 0.05), dunkel, Vector3(0, 0.98, 0.50), Vector3(0.1, 0, 0))
	fahrer = Formen.instanz(aufbau, backe(f), vertexmat(0.5, 0.06)); f.free()
	var vr := _rad(0.34, 0.46); var hr := _rad(0.42, 0.52)
	for q in [[-1.02, -1.18, vr, 0.46], [1.02, -1.18, vr, 0.46], [-1.04, 1.10, hr, 0.52], [1.04, 1.10, hr, 0.52]]:
		var halt := Node3D.new(); halt.position = Vector3(q[0], q[3], q[1]); add_child(halt); Formen.instanz(halt, q[2], vertexmat(0.85, 0.35)); _raeder.append(halt)
	var glut := StandardMaterial3D.new(); glut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glut.albedo_color = Color(2.4, 0.85, 0.16)
	for x in [-0.32, 0.32]:
		var fl := Formen.instanz(aufbau, Formen.ring([Vector3.ZERO, Vector3(0, 0, 0.18), Vector3(0, 0, 0.55), Vector3(0, 0, 1.4)], [0.05, 0.12, 0.09, 0.004], 12), glut, Vector3(x, 0.94, 1.86)); fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _flammen.append(fl)
	staub = CPUParticles3D.new(); staub.amount = 46; staub.lifetime = 0.9; staub.emitting = false; staub.layers = 2; staub.gravity = Vector3(0, 0.6, 0); staub.direction = Vector3(0, 0.5, 1); staub.spread = 26; staub.initial_velocity_min = 2.0; staub.initial_velocity_max = 6.0
	var qm := QuadMesh.new(); qm.size = Vector2.ONE * 1.5; qm.material = gischt_mat; staub.mesh = qm; staub.scale_amount_min = 0.5; staub.scale_amount_max = 1.5; staub.position = Vector3(0, 0.25, 1.5); staub.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; staub.emission_box_extents = Vector3(1.1, 0.1, 0.2); staub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(staub)

func animiere(dt: float, tempo: float, lenk: float, luft: bool, bremse: float, unruhe: float) -> void:
	_dreh = fmod(_dreh - dt * tempo / 0.5, TAU); var z := Kurs.zeit
	for i in 4:
		_raeder[i].rotation = Vector3(0, -lenk * 0.45 if i < 2 else 0.0, 0) if true else Vector3.ZERO
		_raeder[i].get_child(0).rotation.x = _dreh; _raeder[i].position.y = (0.46 if i < 2 else 0.52) + (-0.12 if luft else 0.03 * sin(z * 31.0 + i * 1.9) * unruhe)
	var g := 1.0 - exp(-dt * 8.0)
	aufbau.rotation = aufbau.rotation.lerp(Vector3(-0.05 * schub - 0.05 * -bremse, 0, lenk * 0.09), g); aufbau.position.y = lerpf(aufbau.position.y, (0.10 if luft else 0.0) + 0.02 * sin(z * 27.0) * unruhe, g * 1.5)
	for f in _flammen: f.visible = schub > 0.02; f.scale = Vector3.ONE * (0.5 + schub * (0.7 + randf() * 0.4))
	staub.emitting = not luft and tempo > 9.0 and visible
