class_name Rad
extends Fahrzeug
## Mountainbike mit Fahrer im Wingsuit. Die Beine treten mit, der Fahrer legt sich in die Kurve.

var schub := 0.0
var fahrer: Node3D
var _raeder: Array[Node3D] = []
var _kurbel: Node3D
var _beine := []
var _lenker: Node3D
var _takt := 0.0
var _dreh := 0.0
var staub: CPUParticles3D

func _laufrad() -> ArrayMesh:
	var k := Node3D.new(); var g := m(Color(0.04, 0.04, 0.042), 0.3, 0.9); var fe := m(Color(0.10, 0.10, 0.11), 0.1, 0.3); var sp := m(Color(0.75, 0.75, 0.75), 0.05, 0.3); var kr := []; var fr := []
	for i in 30: var w := TAU * i / 30; kr.append(Vector3(0, cos(w), sin(w)) * 0.335); fr.append(Vector3(0, cos(w), sin(w)) * 0.295)
	Formen.instanz(k, Formen.ring(kr, 0.036, 8, true), g); Formen.instanz(k, Formen.ring(fr, 0.018, 6, true), fe)
	for i in 26: var w := TAU * i / 26; var q := Formen.instanz(k, Formen.kasten(Vector3(0.075, 0.018, 0.022), 0.004), g, Vector3(0, cos(w), sin(w)) * 0.368); q.rotation.x = w
	for i in 12: var w := TAU * i / 12; kapsel(k, Vector3(0.02 * (1 if i % 2 else -1), 0, 0), Vector3(0, cos(w), sin(w)) * 0.285, 0.004, sp)
	kapsel(k, Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.025, sp); var x := backe(k); k.free(); return x

func baue(mat: ShaderMaterial, gischt_mat: Material) -> void:
	basis_mat = mat; var t := Node3D.new(); var lack := m(HAUPT, 0.12, 0.2); var sw := m(Color(0.05, 0.05, 0.055), 0.1, 0.5); var orange := m(Color(0.95, 0.20, 0.02), 0.1, 0.3)
	var tret := Vector3(0, 0.36, 0.05); var sattel := Vector3(0, 0.80, 0.22); var steuer := Vector3(0, 0.84, -0.40); var hinten := Vector3(0, 0.37, 0.58)
	kapsel(t, tret, sattel, 0.024, lack); kapsel(t, tret, steuer - Vector3(0, 0.10, 0), 0.034, lack); kapsel(t, sattel - Vector3(0, 0.08, 0), steuer, 0.028, lack)
	for x in [-0.055, 0.055]: kapsel(t, tret + Vector3(x * 0.6, 0, 0), hinten + Vector3(x, 0, 0), 0.015, lack); kapsel(t, sattel + Vector3(x * 0.5, -0.12, 0), hinten + Vector3(x, 0, 0), 0.013, lack)
	kapsel(t, sattel, sattel + Vector3(0, 0.08, 0.03), 0.016, sw); Formen.instanz(t, Formen.ring([Vector3(0, 0, -0.14), Vector3(0, 0.01, 0), Vector3(0, 0.02, 0.10), Vector3(0, 0.02, 0.14)], [0.02, 0.045, 0.075, 0.05], 10), sw, sattel + Vector3(0, 0.10, 0.03)).scale = Vector3(1, 0.5, 1)
	Formen.instanz(self, backe(t), vertexmat(0.3, 0.15)); t.free()
	_lenker = Node3D.new(); _lenker.position = steuer; add_child(_lenker); var l := Node3D.new()
	for x in [-0.06, 0.06]: kapsel(l, Vector3(x, -0.02, 0), Vector3(x, -0.47, -0.16), 0.022, orange)
	kapsel(l, Vector3.ZERO, Vector3(0, 0.12, 0.02), 0.024, sw); kapsel(l, Vector3(-0.36, 0.15, 0.03), Vector3(0.36, 0.15, 0.03), 0.014, sw)
	for x in [-0.33, 0.33]: kapsel(l, Vector3(x - 0.05, 0.15, 0.03), Vector3(x + 0.05, 0.15, 0.03), 0.021, orange)
	Formen.instanz(_lenker, backe(l), vertexmat(0.3, 0.1)); l.free()
	var lr := _laufrad()
	var v := Node3D.new(); v.position = Vector3(0, -0.47, -0.16); _lenker.add_child(v); Formen.instanz(v, lr, vertexmat(0.8, 0.3)); _raeder.append(v)
	var h := Node3D.new(); h.position = hinten; add_child(h); Formen.instanz(h, lr, vertexmat(0.8, 0.3)); _raeder.append(h)
	_kurbel = Node3D.new(); _kurbel.position = tret; add_child(_kurbel); var kb := Node3D.new(); var kr := []
	for i in 20: var w := TAU * i / 20; kr.append(Vector3(0.05, cos(w) * 0.09, sin(w) * 0.09))
	Formen.instanz(kb, Formen.ring(kr, 0.012, 5, true), sw); kapsel(kb, Vector3(-0.09, 0, 0), Vector3(-0.09, 0.17, 0), 0.014, sw); kapsel(kb, Vector3(0.09, 0, 0), Vector3(0.09, -0.17, 0), 0.014, sw)
	for x in [-1.0, 1.0]: Formen.instanz(kb, Formen.kasten(Vector3(0.10, 0.02, 0.08), 0.006), sw, Vector3(x * 0.14, -x * 0.17, 0))
	Formen.instanz(_kurbel, backe(kb), vertexmat(0.3, 0.1)); kb.free()
	# Fahrer: steht leicht in den Pedalen, Oberkörper nach vorn
	fahrer = Node3D.new(); add_child(fahrer); var stoff := m(HAUPT, 0.08, 0.55); var hell := m(Color(0.93, 0.93, 0.88), 0.08, 0.55); var sch := m(Color(0.035, 0.04, 0.05), 0.05, 0.6); var o := Node3D.new()
	Formen.instanz(o, Formen.ring([Vector3(0, 0.98, 0.34), Vector3(0, 1.04, 0.28), Vector3(0, 1.22, 0.08), Vector3(0, 1.36, -0.08), Vector3(0, 1.41, -0.15)], [0.12, 0.16, 0.175, 0.17, 0.08], 14), stoff).scale = Vector3(1.12, 1, 1)
	for x in [-1.0, 1.0]:
		kapsel(o, Vector3(x * 0.20, 1.34, -0.06), Vector3(x * 0.37, 1.14, -0.16), 0.052, stoff); kapsel(o, Vector3(x * 0.37, 1.14, -0.16), Vector3(x * 0.33, 1.01, -0.36), 0.042, hell); kapsel(o, Vector3(x * 0.33, 1.0, -0.36), Vector3(x * 0.33, 0.995, -0.39), 0.045, sch)
		# zusammengefaltete Stoffbahn des Wingsuits
		Formen.instanz(o, Formen.kasten(Vector3(0.03, 0.30, 0.16), 0.012), hell, Vector3(x * 0.235, 1.16, 0.10), Vector3(0.8, 0, x * 0.35))
	kopf(o, Vector3(0, 1.50, -0.20)); sack(o, Vector3(0, 1.33, 0.13), Vector3(-0.78, 0, 0))
	Formen.instanz(fahrer, backe(o), vertexmat(0.5, 0.06)); o.free()
	for x in [-1.0, 1.0]: _beine.append([kapsel(fahrer, Vector3.ZERO, Vector3(0, 0.40, 0), 0.075, stoff), kapsel(fahrer, Vector3.ZERO, Vector3(0, 0.40, 0), 0.055, stoff), kapsel(fahrer, Vector3.ZERO, Vector3(0, 0, 0.12), 0.045, sch)])
	staub = CPUParticles3D.new(); staub.amount = 22; staub.lifetime = 0.7; staub.emitting = false; staub.layers = 2; staub.gravity = Vector3(0, 0.4, 0); staub.direction = Vector3(0, 0.6, 1); staub.spread = 24; staub.initial_velocity_min = 1.0; staub.initial_velocity_max = 3.0
	var qm := QuadMesh.new(); qm.size = Vector2.ONE * 0.6; qm.material = gischt_mat; staub.mesh = qm; staub.scale_amount_max = 1.5; staub.position = Vector3(0, 0.1, 0.8); staub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(staub)
	animiere(0.016, 0.0, 0.0, false)

func animiere(dt: float, tempo: float, lenk: float, luft: bool) -> void:
	_dreh = fmod(_dreh - dt * tempo / 0.37, TAU); _takt += dt * (3.0 + tempo * 0.32) * (0.0 if luft or tempo < 1.0 else 1.0)
	for r in _raeder: r.rotation.x = _dreh
	_lenker.rotation.y = -lenk * 0.22; _kurbel.rotation.x = -_takt
	fahrer.position = fahrer.position.lerp(Vector3(lenk * 0.05, 0.10 if luft else 0.012 * sin(_takt * 2.0), 0.05 if luft else 0.0), 1.0 - exp(-dt * 12.0))
	for i in 2:
		var x := -1.0 if i == 0 else 1.0; var w := -_takt + (0.0 if i == 0 else PI)
		var pedal := Vector3(x * 0.14, 0.36 + cos(w) * 0.17 + 0.05, 0.05 + sin(w) * 0.17) - fahrer.position; var hueft := Vector3(x * 0.10, 0.98, 0.32)
		var weg := pedal - hueft; var l := minf(weg.length(), 0.80); var knie := (hueft + pedal) * 0.5 + Vector3(x * 0.08, 0.35, -1.0).normalized() * sqrt(maxf(0.0, 0.41 * 0.41 - l * l * 0.25))
		strecke(_beine[i][0], hueft, knie); strecke(_beine[i][1], knie, pedal); strecke(_beine[i][2], pedal + Vector3(0, 0, 0.05), pedal + Vector3(0, -0.01, -0.09))
	staub.emitting = visible and not luft and tempo > 7.0

## Laufende Figur für die Wechsel
func laeufer() -> ArrayMesh:
	var o := Node3D.new(); var stoff := m(HAUPT, 0.08, 0.55); var hell := m(Color(0.93, 0.93, 0.88), 0.08, 0.55); var sch := m(Color(0.035, 0.04, 0.05), 0.05, 0.6)
	Formen.instanz(o, Formen.ring([Vector3(0, 0.88, 0), Vector3(0, 0.98, 0), Vector3(0, 1.22, -0.04), Vector3(0, 1.40, -0.08), Vector3(0, 1.48, -0.09)], [0.13, 0.16, 0.175, 0.17, 0.07], 14), stoff).scale = Vector3(1.12, 1, 0.85)
	for x in [-1.0, 1.0]:
		var z: float = x * 0.30; kapsel(o, Vector3(x * 0.10, 0.90, 0), Vector3(x * 0.11, 0.50, -z * 0.8 - 0.10), 0.08, stoff); kapsel(o, Vector3(x * 0.11, 0.50, -z * 0.8 - 0.10), Vector3(x * 0.11, 0.12, -z * 0.2 + 0.18), 0.06, stoff); kapsel(o, Vector3(x * 0.11, 0.07, -z * 0.2 + 0.20), Vector3(x * 0.11, 0.05, -z * 0.2 + 0.08), 0.05, sch)
		kapsel(o, Vector3(x * 0.22, 1.36, -0.07), Vector3(x * 0.30, 1.10, z * 0.6), 0.052, stoff); kapsel(o, Vector3(x * 0.30, 1.10, z * 0.6), Vector3(x * 0.22, 1.12, z * 0.6 - 0.26), 0.043, hell)
	kopf(o, Vector3(0, 1.58, -0.12)); sack(o, Vector3(0, 1.22, 0.14), Vector3(-0.12, 0, 0)); var a := backe(o); o.free(); return a
