class_name Ansicht
extends Node3D
# Zeichnet ein Level aus Sicht der Rolle r
const FARBEN := [
	{"boden": "f3dcb6", "boden2": "ecd0a4", "wand": "c9805c", "wand2": "d99a6c", "tief": "4a2f45", "akzent": "ffd25e"},
	{"boden": "7d78a8", "boden2": "746f9f", "wand": "3d3a66", "wand2": "4a4678", "tief": "15132b", "akzent": "ffcf5a"},
	{"boden": "f6d5d8", "boden2": "f0c6cc", "wand": "7a9fc4", "wand2": "8db2d6", "tief": "3a3560", "akzent": "ff9db0"},
	{"boden": "a9d68c", "boden2": "9ccc80", "wand": "6f9a5c", "wand2": "80ad69", "tief": "2d5b7a", "akzent": "ffb7d5"},
	{"boden": "8fa3b8", "boden2": "8498ae", "wand": "465a72", "wand2": "546a84", "tief": "17202e", "akzent": "5ee0c8"},
]
const GESTERN := {"boden": "ecd9a4", "boden2": "e4cf96", "wand": "b08a5a", "wand2": "c09a68", "tief": "7a5a3a", "akzent": "ffb7d5"}
const TFARBE := ["ff9f43", "4d96ff", "9b5de5", "2bb673"]

var sim: Sim
var r := 0
var F: Dictionary
var dyn := Node3D.new()
var fallen := Node3D.new()
var stern: Node3D
var figuren: Array[Figur] = []
var alt_st: Array = []
var alt_m := -1
var alt_seq := -1
var tueren := {}      # Zelle -> [Node, offen]
var zeit := 0.0
var ziele: Array[MeshInstance3D] = []
var pfeil: Node3D
var faeden := {}          # Objektnummer -> Faden
var zeichen_knoten: Array[Node3D] = []
var schweif: Array[Vector3] = []
var schweif_alt: Array[Vector3] = []
var schweif_netz := ImmediateMesh.new()
var staub: Array[CPUParticles3D] = []
var vorschau := Node3D.new()
var vorschau_nr := -2
var rund := Node3D.new()
var allein := false       # Schaubild: nur die eigene Figur zeigen
static var _stoffe := {}

static func stoff(c: Color, m: int, rand := 1.0) -> ShaderMaterial:
	var key := "%s_%d_%s" % [c.to_html(), m, rand]
	if _stoffe.has(key): return _stoffe[key]
	var s := ShaderMaterial.new()
	s.shader = preload("res://stoff.gdshader")
	s.set_shader_parameter("farbe", c)
	s.set_shader_parameter("muster", m)
	s.set_shader_parameter("rand_an", rand)
	_stoffe[key] = s
	return s

func p3(c: int, y := 0.0) -> Vector3: return Vector3(c % sim.w + 0.5, y, c / sim.w + 0.5)

func _init(s: Sim, rolle: int) -> void:
	sim = s
	r = rolle
	var welt := s.nr / 3
	F = FARBEN[welt]
	var muster := welt
	if s.lv.get("era", false) and r == 0:
		F = GESTERN
		muster = 5
	var boden1: Array[Vector3] = []
	var boden2: Array[Vector3] = []
	var wand1: Array[Vector3] = []
	var wand2: Array[Vector3] = []
	for c in s.n:
		var b: String = s.base[r][c]
		var x := c % s.w
		var y := c / s.w
		if b == "#": (wand1 if hash(c * 7 + s.nr) % 3 else wand2).append(p3(c, -0.35))
		elif b in [".", "Z", "x", "-", "n", "="]: 
			if b != "=": (boden1 if (x + y) % 2 else boden2).append(p3(c, -0.7))
		if b == "n": _tunnel(c)
		elif b == "=": _spalt(c)
		elif b == "Z":
			ziele.append(Formen.neu(self, Formen.box(Vector3(0.86, 0.06, 0.86), 0.03), Formen.mat(Color(F.akzent), 0.5), p3(c, 0.01)))
	_viele(boden1, Formen.box(Vector3(1, 1.4, 1), 0.04), stoff(Color(F.boden), muster))
	_viele(boden2, Formen.box(Vector3(1, 1.4, 1), 0.04), stoff(Color(F.boden2), muster))
	_viele(wand1, Formen.box(Vector3(1, 2.2, 1), 0.12), stoff(Color(F.wand), muster, 0.6))
	_viele(wand2, Formen.box(Vector3(1, 2.2, 1), 0.12), stoff(Color(F.wand2), muster, 0.6))
	var grund := PlaneMesh.new()
	grund.size = Vector2(60, 60)
	Formen.neu(self, grund, stoff(Color(F.tief), muster, 0.4), Vector3(s.w / 2.0, -1.45, s.h / 2.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = s.nr * 31 + 5
	for p in wand1 + wand2:
		if rng.randf() < 0.24: _deko(welt, p + Vector3(0, 1.1, 0), rng)
	add_child(rund)
	# große Dinge auf dem Tisch rund um das Level
	for i in 26:
		var o := Vector3(rng.randf_range(-7, s.w + 7), -1.45, rng.randf_range(-6, s.h + 6))
		if o.x > -1.2 and o.x < s.w + 1.2 and o.z > -1.2 and o.z < s.h + 1.2: continue
		var d := Node3D.new()
		d.position = o
		d.scale = Vector3.ONE * rng.randf_range(2.0, 3.4)
		rund.add_child(d)
		_deko_in(d, welt, rng)
	for o in s.objs:
		for c in o.cells[r]:
			match o.k:
				"thread": 
					Formen.neu(self, Formen.zyl(0.3, 0.05), Formen.mat(Color("d9a566")), p3(c, 0.02))
					Formen.neu(self, Formen.zyl(0.17, 0.06), Formen.mat(Color("5a3b4c")), p3(c, 0.025))
				"soil": Formen.neu(self, Formen.box(Vector3(0.8, 0.12, 0.8), 0.05), Formen.mat(Color("7a4e34")), p3(c, 0.03))
				"key":
					Formen.neu(self, Formen.box(Vector3(0.84, 0.7, 0.84), 0.1), Formen.mat(Color("e9eef5")), p3(c, 0.3))
					var zk := Node3D.new()
					zk.position = p3(c, 0.67)
					add_child(zk)
					zeichen_knoten.append(zk)
					Formen.zeichen(zk, o.a[0], 0.28, Formen.mat(Color(TFARBE[o.a[0]]), 0.5), Vector3.ZERO)
	add_child(dyn)
	add_child(fallen)
	add_child(vorschau)
	for i in s.objs.size():
		if s.objs[i].k == "thread":
			var fa := Faden.new(p3(s.objs[i].cells[0][0], 0.05), p3(s.objs[i].cells[0][1], 0.05))
			add_child(fa)
			faeden[i] = fa
	for c in s.n:
		if s.base[r][c] == "x":
			var f := Node3D.new()
			f.position = p3(c)
			fallen.add_child(f)
			Formen.neu(f, Formen.box(Vector3(0.84, 0.05, 0.84), 0.02), Formen.mat(Color("d8344a"), 0.35), Vector3(0, 0.02, 0))
			for q in [Vector3(-0.2, 0, -0.2), Vector3(0.2, 0, -0.2), Vector3(-0.2, 0, 0.2), Vector3(0.2, 0, 0.2)]:
				Formen.neu(f, Formen.zyl(0.09, 0.26, 8, 0.0), Formen.mat(Color("ffd7dc")), q + Vector3(0, 0.16, 0))
	if s.star >= 0:
		stern = Node3D.new()
		add_child(stern)
		stern.position = p3(s.star, 0.5)
		var g := Formen.mat(Color("ffcc33"), 0.45, 0.3)
		Formen.neu(stern, Formen.zyl(0.24, 0.08), g, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		for q in 4: Formen.neu(stern, Formen.zyl(0.035, 0.1, 8), Formen.mat(Color("8a5a12")), Vector3(0.08 * (1 if q % 2 else -1), 0.08 * (1 if q > 1 else -1), 0), Vector3(PI / 2, 0, 0))
	for i in 2:
		var f := Figur.new(i)
		add_child(f)
		figuren.append(f)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.43
	ring.mesh = tm
	ring.material_override = Formen.mat(Color(1, 1, 1, 0.75), 0.4)
	ring.scale.y = 0.2
	ring.position.y = 0.04
	figuren[r].add_child(ring)
	for i in 2:
		var q := CPUParticles3D.new()
		q.mesh = Formen.kugel(0.07)
		q.material_override = Formen.mat(Color(F.boden).lightened(0.35))
		q.amount = 10
		q.lifetime = 0.5
		q.local_coords = false
		q.direction = Vector3.UP
		q.spread = 60
		q.initial_velocity_min = 0.3
		q.initial_velocity_max = 0.9
		q.gravity = Vector3.ZERO
		var kurve := Curve.new()
		kurve.add_point(Vector2(0, 1))
		kurve.add_point(Vector2(1, 0))
		q.scale_amount_curve = kurve
		q.emitting = false
		add_child(q)
		staub.append(q)
	var sn := MeshInstance3D.new()
	sn.mesh = schweif_netz
	sn.material_override = Formen.mat(Color("ffd25e"), 0.15)
	sn.extra_cull_margin = 50
	add_child(sn)
	pfeil = Node3D.new()
	add_child(pfeil)
	Formen.neu(pfeil, Formen.zyl(0.0, 0.4, 4, 0.28), Formen.mat(Color("fff04d"), 0.9), Vector3(0, 0, 0))
	Formen.neu(pfeil, Formen.box(Vector3(0.18, 0.35, 0.18), 0.04), Formen.mat(Color("fff04d"), 0.9), Vector3(0, 0.35, 0))
	pfeil.visible = false

func _viele(ps: Array[Vector3], m: Mesh, farbe: Material) -> void:
	if ps.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = ps.size()
	for i in ps.size(): mm.set_instance_transform(i, Transform3D(Basis(), ps[i]))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = farbe
	add_child(n)

func _deko(welt: int, p: Vector3, rng: RandomNumberGenerator) -> void:
	var d := Node3D.new()
	d.position = p + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
	d.rotation.y = rng.randf() * TAU
	add_child(d)
	_deko_in(d, welt, rng)

func _deko_in(d: Node3D, welt: int, rng: RandomNumberGenerator) -> void:
	var bunt := Color.from_hsv(rng.randf(), 0.5, 0.95)
	match welt:
		0:
			if rng.randf() < 0.5:
				Formen.neu(d, Formen.zyl(0.26, 0.09), Formen.mat(bunt), Vector3(0, 0.05, 0))
				for q in 4: Formen.neu(d, Formen.zyl(0.035, 0.1, 8), Formen.mat(Color("4a2f45")), Vector3(0.08 * (1 if q % 2 else -1), 0.055, 0.08 * (1 if q > 1 else -1)))
			else:
				Formen.neu(d, Formen.zyl(0.22, 0.06), Formen.mat(Color("d9a566")), Vector3(0, 0.03, 0))
				Formen.neu(d, Formen.zyl(0.17, 0.34), Formen.mat(bunt), Vector3(0, 0.22, 0))
				Formen.neu(d, Formen.zyl(0.22, 0.06), Formen.mat(Color("d9a566")), Vector3(0, 0.42, 0))
		1:
			Formen.neu(d, Formen.zyl(0.1, 0.16), Formen.mat(Color("8d88b5")), Vector3(0, 0.08, 0))
			Formen.neu(d, Formen.kugel(0.17), Formen.mat(Color("ffd98a"), 0.8 if rng.randf() < 0.5 else 0.05), Vector3(0, 0.3, 0))
		2:
			Formen.neu(d, Formen.box(Vector3(0.36, 0.36, 0.36), 0.05), Formen.mat(bunt), Vector3(0, 0.18, 0))
			if rng.randf() < 0.5: Formen.neu(d, Formen.box(Vector3(0.28, 0.28, 0.28), 0.05), Formen.mat(bunt.lightened(0.4)), Vector3(0.03, 0.5, 0), Vector3(0, 0.5, 0))
		3:
			var alt := r == 1
			Formen.neu(d, Formen.kugel(0.26 if alt else 0.15), Formen.mat(Color("5c9a55") if alt else Color("9ab86a")), Vector3(0, 0.12, 0))
			for q in (3 if alt else 1): Formen.neu(d, Formen.kugel(0.07), Formen.mat(bunt), Vector3(cos(q * 2.1) * 0.15, 0.28, sin(q * 2.1) * 0.15) if alt else Vector3(0, 0.26, 0))
		4:
			Formen.neu(d, Formen.zyl(0.03, 0.7, 8), Formen.mat(Color("cdd7e4")), Vector3(0, 0.35, 0))
			Formen.neu(d, Formen.zyl(0.04, 0.1, 14, 0.2), Formen.mat(Color("e9eef5")), Vector3(0, 0.5, 0), Vector3(1.0, 0, 0))
			Formen.neu(d, Formen.kugel(0.05), Formen.mat(Color("ff5a5a"), 1.0), Vector3(0, 0.72, 0))

func _tunnel(c: int) -> void:
	var m := Formen.mat(Color(F.wand2).darkened(0.12))
	Formen.neu(self, Formen.box(Vector3(0.98, 0.42, 1.0), 0.08), m, p3(c, 0.86))
	Formen.neu(self, Formen.box(Vector3(0.98, 0.7, 0.2), 0.06), m, p3(c, 0.33) + Vector3(0, 0, -0.42))
	Formen.neu(self, Formen.box(Vector3(0.98, 0.7, 0.2), 0.06), m, p3(c, 0.33) + Vector3(0, 0, 0.42))
	for s in [-1, 1]: Formen.neu(self, Formen.box(Vector3(0.04, 0.55, 0.62), 0.015), Formen.mat(Color("2a2745")), p3(c, 0.28) + Vector3(s * 0.49, 0, 0))

func _spalt(c: int) -> void:
	for s in [-1, 1]: Formen.neu(self, Formen.box(Vector3(0.14, 0.36, 1.0), 0.05), Formen.mat(Color(F.akzent)), p3(c, -0.2) + Vector3(s * 0.45, 0, 0))

func _pop(k: Node3D) -> void:
	k.scale = Vector3.ONE * 0.05
	var t := k.create_tween()
	t.tween_property(k, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _seil(a: Vector3, b: Vector3, dick: float, farbe: Color) -> MeshInstance3D:
	var d := b - a
	var m := Formen.neu(dyn, Formen.box(Vector3(d.length(), dick, dick), dick * 0.45), Formen.mat(farbe), (a + b) / 2)
	m.rotation.y = atan2(-d.z, d.x)
	return m

func _neu_dyn() -> void:
	for k in dyn.get_children(): k.queue_free()
	tueren.clear()
	var s := sim.st
	for i in sim.objs.size():
		var o := sim.objs[i]
		var neu: bool = o.slot >= 0 and not alt_st.is_empty() and alt_st[o.slot] != s[o.slot]
		match o.k:
			"thread": faeden[i].setze(s[o.slot], alt_st.is_empty())
			"spool":
				for c in o.cells[r]:
					var an: bool = s[sim.objs[sim.by[o.a[0]]].slot] > 0
					Formen.neu(dyn, Formen.zyl(0.34, 0.1), Formen.mat(Color("d9a566")), p3(c, 0.05))
					var rolle := Formen.neu(dyn, Formen.zyl(0.16 if an else 0.27, 0.5), Formen.mat(Color("ffd25e")), p3(c, 0.32))
					for q in 5: Formen.neu(rolle, Formen.zyl(0.17 if an else 0.285, 0.04), Formen.mat(Color("e0a63a")), Vector3(0, -0.2 + q * 0.1, 0), Vector3(0.06, 0, 0))
					Formen.neu(dyn, Formen.zyl(0.34, 0.1), Formen.mat(Color("d9a566")), p3(c, 0.6))
			"cord":
				for c in o.cells[r]:
					if neu: funken(p3(c, 0.5), Color("d3557a"), 26)
					if s[o.slot] == 0:
						for q in 4: Formen.neu(dyn, Formen.zyl(0.1, 1.05, 10), Formen.mat(Color("b8405e") if q % 2 else Color("d3557a")), p3(c, 0.5) + Vector3(0, 0, -0.36 + q * 0.24))
						Formen.neu(dyn, Formen.box(Vector3(0.28, 0.12, 1), 0.05), Formen.mat(Color("ffd25e")), p3(c, 0.6))
			"lever":
				for c in o.cells[r]:
					var farbe := Color("ffcf5a") if sim.nr / 3 == 1 else Color("5ee0c8")
					Formen.neu(dyn, Formen.box(Vector3(0.6, 0.26, 0.6), 0.08), Formen.mat(Color("e9e4f7")), p3(c, 0.12 if sim.base[r][c] != "#" else 0.7))
					var win: float = (float(s[o.slot]) / (int(o.a[0]) - 1) - 0.5) * 1.3
					var st := Node3D.new()
					st.position = p3(c, 0.2)
					dyn.add_child(st)
					st.rotation.z = -win if not neu else win
					if neu: st.create_tween().tween_property(st, "rotation:z", -win, 0.25)
					Formen.neu(st, Formen.zyl(0.05, 0.6, 10), Formen.mat(Color("6b6496")), Vector3(0, 0.3, 0))
					Formen.neu(st, Formen.kugel(0.15), Formen.mat(farbe, 0.7), Vector3(0, 0.65, 0))
			"soil":
				if r == 0:
					for c in o.cells[0]:
						if s[o.slot] == 1:
							var k := Formen.neu(dyn, Formen.zyl(0.03, 0.4, 8), Formen.mat(Color("5c9a55")), p3(c, 0.28))
							if neu: funken(p3(c, 0.2), Color("7cc36a"), 14)
							for q in [-1, 1]: Formen.neu(k, Formen.kugel(0.12), Formen.mat(Color("7cc36a")), Vector3(q * 0.12, 0.2, 0))
							if neu: _pop(k)
				else: _pflanze(o, s, neu)
			"damm":
				for c in o.cells[0] if r == 0 else []:
					Formen.neu(dyn, Formen.box(Vector3(0.8, 0.3, 0.8), 0.08), Formen.mat(Color("8a8f9c")), p3(c, 0.12))
					var k := Formen.neu(dyn, Formen.zyl(0.28, 0.08, 6), Formen.mat(Color("d8344a") if s[o.slot] == 0 else Color("2bb673"), 0.3), p3(c, 0.5))
					Formen.neu(k, Formen.zyl(0.05, 0.3, 8), Formen.mat(Color("5b606c")), Vector3(0, -0.15, 0))
				if r == 1:
					for c in o.get("on", []):
						if s[o.slot] == 1:
							var k := Formen.neu(dyn, Formen.box(Vector3(1, 0.3, 1), 0.08), Formen.mat(Color("d9c08a")), p3(c, -0.2))
							for q in 3: Formen.neu(k, Formen.kugel(0.13), Formen.mat(Color("b9a27a")), Vector3(-0.25 + q * 0.25, 0.12, -0.2 + (q % 2) * 0.4))
							if neu: _pop(k)
						else: Formen.neu(dyn, Formen.box(Vector3(1, 0.1, 1), 0.04), Formen.mat(Color("5cc3f0", 0.85), 0.25, 0.2), p3(c, -0.12))
			"door":
				for c in o.cells[r]:
					var auf := sim.door_open(o, s, alt_m)
					var t := Node3D.new()
					dyn.add_child(t)
					t.position = p3(c, -0.95 if auf else 0.0)
					if alt_tuer.has(c) and alt_tuer[c] != auf:
						t.position.y = 0.0 if auf else -0.95
						t.create_tween().tween_property(t, "position:y", -0.95 if auf else 0.0, 0.25)
					alt_tuer[c] = auf
					Formen.neu(t, Formen.box(Vector3(0.94, 0.96, 0.94), 0.08), Formen.mat(Color("f7f1e3")), Vector3(0, 0.42, 0))
					Formen.neu(t, Formen.box(Vector3(0.6, 0.06, 0.6), 0.02), Formen.mat(_farbe(o), 0.45), Vector3(0, 0.91, 0))
			"crate":
				var c: int = s[o.slot]
				var voll := c >= sim.n
				var k := Formen.neu(dyn, Formen.box(Vector3(0.94, 0.9, 0.94), 0.07), Formen.mat(Color("c98b4f")), p3(c % sim.n, -0.45 if voll else 0.44))
				for q in [-0.3, 0.3]: Formen.neu(k, Formen.box(Vector3(0.98, 0.94, 0.13), 0.03), Formen.mat(Color("a86c38")), Vector3(0, 0, q))
				if neu:
					var ziel := k.position
					k.position = p3(int(alt_st[o.slot]) % sim.n, 0.44)
					k.create_tween().tween_property(k, "position", ziel, 0.2)
	for k in sim.plates.size():
		var o := sim.objs[sim.plates[k]]
		for c in o.cells[r]:
			var an := (alt_m >> k) & 1
			var farbe := _farbe(o)
			Formen.neu(dyn, Formen.box(Vector3(0.9, 0.05, 0.9), 0.02), Formen.mat(Color("f7f1e3")), p3(c, 0.015))
			Formen.neu(dyn, Formen.box(Vector3(0.7, 0.16, 0.7), 0.05), Formen.mat(farbe, 0.8 if an else 0.1), p3(c, 0.0 if an else 0.07))
			if sim.size_slot >= 0: Formen.neu(dyn, Formen.kugel(0.13), Formen.mat(Color("3b3a55")), p3(c, 0.1 if an else 0.17))
	var hebel := -1
	for i in sim.objs.size():
		var o := sim.objs[i]
		if o.k == "lever" and not alt_st.is_empty() and alt_st[o.slot] != s[o.slot]: hebel = o.cells[r][0]
	for c in sim.zone:
		var hell := sim.lit(c, s)
		var f := Formen.neu(dyn, Formen.box(Vector3(0.98, 1.4, 0.98), 0.05), Formen.mat(Color("ffdf80"), 0.5) if hell else Formen.mat(Color("2f2a5c")), p3(c, -0.7))
		var strahl: MeshInstance3D = null
		if hell:
			strahl = Formen.neu(dyn, Formen.box(Vector3(1, 1.5, 1), 0.01), _strahl(), p3(c, 0.75))
			strahl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else: Formen.neu(f, Formen.kugel(0.05), Formen.mat(Color("7a73c9"), 0.4), Vector3(0.25 * (1 if c % 2 else -1), 0.7, 0.2))
		if hebel >= 0 and hell != sim.lit(c, alt_st):
			var warte := p3(c).distance_to(p3(hebel)) * 0.045
			f.position.y = -1.3
			var tw := f.create_tween()
			tw.tween_interval(warte)
			tw.tween_property(f, "position:y", -0.7, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if strahl:
				strahl.scale = Vector3(1, 0.01, 1)
				var t2 := strahl.create_tween()
				t2.tween_interval(warte)
				t2.tween_property(strahl, "scale:y", 1.0, 0.4)

# Partikelstoß
func funken(p: Vector3, farbe: Color, n: int) -> void:
	var q := CPUParticles3D.new()
	q.mesh = Formen.box(Vector3(0.1, 0.1, 0.1), 0.03)
	q.material_override = Formen.mat(farbe, 0.2)
	q.one_shot = true
	q.explosiveness = 0.95
	q.amount = n
	q.lifetime = 0.8
	q.direction = Vector3.UP
	q.spread = 70
	q.initial_velocity_min = 1.8
	q.initial_velocity_max = 3.8
	q.gravity = Vector3(0, -9, 0)
	q.scale_amount_min = 0.5
	q.scale_amount_max = 1.2
	q.position = p
	add_child(q)
	q.emitting = true
	q.finished.connect(q.queue_free)

# Zeigt vor dem Benutzen, welche Felder sich ändern würden
func zeig_vorschau(i: int, t: Array) -> void:
	var key := hash([i, sim.st])
	if key == vorschau_nr: return
	vorschau_nr = key
	for k in vorschau.get_children(): k.queue_free()
	if t.is_empty(): return
	var m := Formen.mat(Color("fff04d"), 0.9)
	var felder := []
	for c in sim.zone: if sim.lit(c, sim.st) != sim.lit(c, t): felder.append(c)
	if sim.objs[i].k == "spool": felder = sim.objs[sim.by[sim.objs[i].a[0]]].on
	for c in felder:
		for e in [Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0), Vector3(0, 0, -0.42), Vector3(0, 0, 0.42)]:
			Formen.neu(vorschau, Formen.box(Vector3(0.05 if e.x else 0.5, 0.04, 0.5 if e.x else 0.05), 0.015), m, p3(c, 0.05) + e)

func dreh(w: float) -> void:
	for k in zeichen_knoten: k.rotation.y = w

var alt_tuer := {}
static var _sm: ShaderMaterial
static func _strahl() -> ShaderMaterial:
	if _sm == null:
		_sm = ShaderMaterial.new()
		_sm.shader = Shader.new()
		_sm.shader.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled; varying float h; void vertex(){ h = VERTEX.y / 1.5 + 0.5; } void fragment(){ ALBEDO = vec3(1.0,0.82,0.4) * 0.11 * (1.0 - h); }"
	return _sm

# Türen und Platten, die zusammengehören, haben dieselbe Farbe
func _farbe(o: Dictionary) -> Color:
	if o.k == "door":
		if o.a[0] == "?": return Color("5ee0c8")
		return _farbe(sim.objs[o.need[0]])
	if o.k == "lever": return Color("5ee0c8")
	for d in sim.objs:
		if d.k == "door" and d.a[0] != "?" and o.ch in d.a[0]: return Color(TFARBE[sim.plates.find(d.need[0]) % 4])
	return Color.WHITE

func _pflanze(o: Dictionary, s: Array, neu: bool) -> void:
	var da: bool = s[o.slot] == 1
	if da:
		for c in o.cells[1]: _baum(c, neu, 0.7)
		for c in o.get("off", []): _baum(c, neu, 1.0)
	for c in o.get("on", []):
		if da:
			var k := Formen.neu(dyn, Formen.box(Vector3(1.02, 0.16, 0.8), 0.07), Formen.mat(Color("8a6140")), p3(c, -0.05))
			for q in 4: Formen.neu(k, Formen.kugel(0.11), Formen.mat(Color("6fbf5f")), Vector3(-0.36 + q * 0.24, 0.05, 0.36 if q % 2 else -0.36))
			if neu: _pop(k)

func _baum(c: int, neu: bool, g: float) -> void:
	var b := Node3D.new()
	b.position = p3(c)
	dyn.add_child(b)
	Formen.neu(b, Formen.zyl(0.16 * g, 0.8 * g, 10, 0.11 * g), Formen.mat(Color("8a6140")), Vector3(0, 0.4 * g, 0))
	Formen.neu(b, Formen.kugel(0.42 * g), Formen.mat(Color("5fae58")), Vector3(0, 1.0 * g, 0))
	Formen.neu(b, Formen.kugel(0.28 * g), Formen.mat(Color("78c46c")), Vector3(0.22 * g, 1.2 * g, 0.1))
	if neu: _pop(b)

func zeichne(pos: Array, blick: Array, tempo: Array, m: int, dt: float) -> void:
	zeit += dt
	var sq := 0 if sim.seq_slot < 0 else int(sim.st[sim.seq_slot])
	if sim.st != alt_st or m != alt_m or sq != alt_seq:
		alt_m = m
		_neu_dyn()
		alt_st = sim.st.duplicate()
		alt_seq = sq
	for i in 2:
		var g := 1.0 if sim.size_slot < 0 else (1.35 if sim.big(i, sim.st) else 0.55)
		var ort3 := Vector3(pos[i].x, 0, pos[i].y)
		for k in faeden:
			var c := int(pos[i].y) * sim.w + int(pos[i].x)
			if c in sim.objs[k].on and faeden[k].visible:
				ort3.y = 0.02 - faeden[k].tiefe(faeden[k].ort(ort3), 0.16)
		figuren[i].bewege(ort3, blick[i], tempo[i], g, dt)
		staub[i].position = ort3 + Vector3(0, 0.06, 0)
		staub[i].emitting = tempo[i] > 0.4 and ort3.y > -0.01
		figuren[i].visible = not allein or i == r
	for k in faeden:
		var l := Vector4(-9, 0, -9, 0)
		for i in 2:
			if (int(pos[i].y) * sim.w + int(pos[i].x)) in sim.objs[k].on:
				l[i * 2] = faeden[k].ort(Vector3(pos[i].x, 0, pos[i].y))
				l[i * 2 + 1] = 0.16
		faeden[k].frame(dt, l)
	vorschau.visible = fmod(zeit, 0.7) < 0.45
	if not allein or r == 0: _schweif(dt)
	if stern:
		stern.rotation.y = zeit * 2.2
		stern.position.y = 0.5 + sin(zeit * 3) * 0.07
	for z in ziele: z.position.y = 0.01 + sin(zeit * 3 + z.position.x) * 0.02
	pfeil.position.y = 1.7 + sin(zeit * 5) * 0.15
	pfeil.rotation.y = zeit * 2

# Loser Faden, den Zwirn hinter sich herzieht
func _schweif(dt: float) -> void:
	var f := figuren[0]
	var anker := f.position + Vector3(0, 0.95 * f.gr, 0) - Vector3(sin(f.rotation.y), 0, cos(f.rotation.y)) * 0.2 * f.gr
	if schweif.is_empty() or schweif[0].distance_to(anker) > 2:
		schweif.clear()
		for i in 11: schweif.append(anker + Vector3(0, -0.08 * i, -0.02 * i))
		schweif_alt = schweif.duplicate()
	var l := 0.115 * maxf(f.gr, 0.6)
	const DT := 1.0 / 60
	for n in clampi(roundi(dt / DT), 1, 4):
		for i in range(1, 11):
			var v := (schweif[i] - schweif_alt[i]) * 0.93
			schweif_alt[i] = schweif[i]
			schweif[i] += v.limit_length(0.12) + Vector3(sin(zeit * 2 + i) * 0.05, -12, 0) * DT * DT
		schweif[0] = anker
		for k in 4:
			for i in range(1, 11):
				var d := schweif[i] - schweif[i - 1]
				var weg := d * (1 - l / maxf(d.length(), 0.001))
				if i == 1: schweif[i] -= weg
				else:
					schweif[i] -= weg * 0.5
					schweif[i - 1] += weg * 0.5
				schweif[i].y = maxf(schweif[i].y, f.position.y + 0.04)
	schweif_netz.clear_surfaces()
	schweif_netz.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := schweif[i]
		var b := schweif[i + 1]
		var vor := (b - a).normalized()
		var q := vor.cross(Vector3(0.3, 1, 0.2)).normalized() * 0.032
		var o := q.cross(vor).normalized() * 0.032
		for e in [[q, o], [o, -q], [-q, -o], [-o, q]]:
			schweif_netz.surface_set_normal((e[0] + e[1]).normalized())
			for p in [a + e[0], b + e[0], b + e[1], a + e[0], b + e[1], a + e[1]]: schweif_netz.surface_add_vertex(p)
	schweif_netz.surface_end()

func rand_deko(an: bool) -> void: rund.visible = an
