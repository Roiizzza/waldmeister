class_name Brett
extends Node3D
# Zeichnet ein Rätsel und spielt Ereignisse der Reihe nach ab
signal klang(n: String)
const THEMEN := [
	[
		{"boden": "d9cdb8", "boden2": "cfc2ab", "wand": "a9654a", "wand2": "b8745a", "tief": "3a4a5c", "m": 1},
		{"boden": "c3ccd6", "boden2": "b7c1cc", "wand": "4f6d8f", "wand2": "5c7ba0", "tief": "27364a", "m": 4},
		{"boden": "dcc08c", "boden2": "d1b47e", "wand": "7a5a3f", "wand2": "8a694b", "tief": "1f5f7d", "m": 5},
		{"boden": "b8b3c9", "boden2": "aca6bf", "wand": "5a4a7a", "wand2": "69588c", "tief": "2a2140", "m": 4},
	], [
		{"boden": "c9d4ea", "boden2": "bcc8e0", "wand": "5667a8", "wand2": "6476b8", "tief": "1b1f45", "m": 4},
		{"boden": "b7a9dd", "boden2": "ab9cd3", "wand": "5b3f96", "wand2": "694ca6", "tief": "140d30", "m": 1},
		{"boden": "a9dccb", "boden2": "9cd0be", "wand": "2f7f78", "wand2": "3b9088", "tief": "0c2f38", "m": 4},
		{"boden": "e6c3c9", "boden2": "dbb5bc", "wand": "8a3f5f", "wand2": "9a4c6d", "tief": "2d1028", "m": 4},
	]]
const BFARBE := [Color("ffc23d"), Color("4fd08a")]
var g := 0
var lv: Dictionary
var W := 0
var H := 0
var T: Dictionary
var stand: Dictionary
var bots: Array[Bot] = []
var bloecke: Array[Node3D] = []
var tueren: Array[Node3D] = []
var platten: Array = []       # [Feld, Knoten]
var ziele: Array = []         # [Feld, Farbe, Knoten]
var fuellung := {}
var geister := Node3D.new()
var weg_marke := Node3D.new()
var zeiger: Node3D
var zeiger_zeit := 0.0
var schlange: Array = []
var laeuft := false
var seil: MeshInstance3D
var zeit := 0.0
var gen := 0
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

func p3(c: int, y := 0.0) -> Vector3: return Vector3(c % W + 0.5, y, c / W + 0.5)
func feld(c: int) -> String: return lv.karte[c / W][c % W]
func _an(x: int, y: int) -> String: return "#" if x < 0 or y < 0 or x >= W or y >= H else lv.karte[y][x]

func _init(spiel: int, level: Dictionary, kapitel: int, a: Dictionary, umgebung := true) -> void:
	g = spiel
	lv = level
	W = (lv.karte[0] as String).length()
	H = lv.karte.size()
	T = THEMEN[g][kapitel]
	var felder := {}
	var waende := []
	for y in range(-1, H + 1):
		for x in range(-1, W + 1):
			var t := _an(x, y)
			var p := Vector3(x + 0.5, 0, y + 0.5)
			if t == "#":
				var nah := false
				for dy in [-1, 0, 1]: for dx in [-1, 0, 1]: if _an(x + dx, y + dy) != "#": nah = true
				if nah: waende.append(p + Vector3(0, -0.45, 0))
				continue
			var farbe := Color(T.boden) if (x + y) % 2 else Color(T.boden2)
			if t == "a" or t == "b": farbe = farbe.lerp(Bot.FARBE[g][0 if t == "a" else 1], 0.62)
			if t in ["g", "~"]:
				_schiene(p) if t == "g" else _loch(p, y * W + x)
				continue
			if not felder.has(farbe): felder[farbe] = []
			felder[farbe].append(p + Vector3(0, -0.7, 0))
			if t == "a" or t == "b": _abzeichen(p, 0 if t == "a" else 1)
			elif t == "p":
				var k := Node3D.new()
				k.position = p
				add_child(k)
				Formen.neu(k, Formen.box(Vector3(0.88, 0.05, 0.88), 0.02), Formen.mat(Color("f4f1ea")), Vector3(0, 0.01, 0))
				var kn := Formen.neu(k, Formen.box(Vector3(0.66, 0.14, 0.66), 0.05), Formen.mat(Color("e85bc0"), 0.25), Vector3(0, 0.08, 0))
				platten.append([y * W + x, kn])
			elif t == "D":
				var k := Node3D.new()
				k.position = p
				add_child(k)
				for q in [-0.3, 0, 0.3]:
					Formen.neu(k, Formen.zyl(0.1, 0.95, 14), Formen.mat(Color("f4f1ea")), Vector3(q, 0.4, q))
					Formen.neu(k, Formen.zyl(0.11, 0.14, 14), Formen.mat(Color("e85bc0"), 0.5), Vector3(q, 0.78, q))
				for q in [Vector3(-0.3, 0.4, 0.3), Vector3(0.3, 0.4, -0.3)]:
					Formen.neu(k, Formen.zyl(0.1, 0.95, 14), Formen.mat(Color("f4f1ea")), q)
					Formen.neu(k, Formen.zyl(0.11, 0.14, 14), Formen.mat(Color("e85bc0"), 0.5), q + Vector3(0, 0.38, 0))
				Formen.neu(self, Formen.box(Vector3(0.9, 0.04, 0.9), 0.015), Formen.mat(Color("e85bc0").darkened(0.25)), p + Vector3(0, 0.0, 0))
				tueren.append(k)
			elif t == "x" or t == "y": ziele.append([y * W + x, 0 if t == "x" else 1, _ziel(p, 0 if t == "x" else 1)])
	for f in felder: _viele(felder[f], Formen.box(Vector3(1, 1.4, 1), 0.04), stoff(f, T.m))
	_viele(waende, Formen.box(Vector3(1, 1.7, 1), 0.12), stoff(Color(T.wand), T.m, 0.6))
	var grund := PlaneMesh.new()
	grund.size = Vector2(50, 50)
	Formen.neu(self, grund, stoff(Color(T.tief), 1 if g else T.m, 0.3), Vector3(W / 2.0, -1.45, H / 2.0))
	if umgebung: _umgebung(kapitel)
	for b in lv.bloecke:
		var k := _block(int(b[1]))
		add_child(k)
		bloecke.append(k)
	for r in 2:
		var b := Bot.new(g, r)
		add_child(b)
		bots.append(b)
		b.ziel_dreh = 0
	seil = Formen.neu(self, Formen.box(Vector3(0.05, 0.05, 1), 0.02), Formen.mat(Color("e8b75c"), 0.1))
	seil.visible = false
	add_child(geister)
	add_child(weg_marke)
	zeiger = Node3D.new()
	add_child(zeiger)
	Formen.neu(zeiger, Formen.zyl(0.0, 0.34, 4, 0.24), Formen.mat(Color("fff04d"), 0.9))
	Formen.neu(zeiger, Formen.box(Vector3(0.15, 0.3, 0.15), 0.03), Formen.mat(Color("fff04d"), 0.9), Vector3(0, 0.3, 0))
	zeiger.visible = false
	setze(a)

func _viele(ps: Array, m: Mesh, farbe: Material) -> void:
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

func _schiene(p: Vector3) -> void:
	Formen.neu(self, Formen.box(Vector3(1, 0.6, 1), 0.03), Formen.mat(Color(T.tief).lerp(Color.BLACK, 0.25)), p + Vector3(0, -0.75, 0))
	for s in [-0.27, 0.27]:
		Formen.neu(self, Formen.box(Vector3(1.0, 0.1, 0.09), 0.03), Formen.mat(Color("dfe6f2"), 0.1, 0.25), p + Vector3(0, -0.08, s))
		Formen.neu(self, Formen.box(Vector3(0.09, 0.1, 1.0), 0.03), Formen.mat(Color("dfe6f2"), 0.1, 0.25), p + Vector3(s, -0.08, 0))

func _loch(p: Vector3, c: int) -> void:
	if g == 0: Formen.neu(self, Formen.box(Vector3(1, 0.2, 1), 0.02), Formen.mat(Color("3fa9d6"), 0.18, 0.15), p + Vector3(0, -0.42, 0))
	else:
		Formen.neu(self, Formen.box(Vector3(1, 0.2, 1), 0.02), Formen.mat(Color("0a0618")), p + Vector3(0, -1.2, 0))
		Formen.neu(self, Formen.box(Vector3(0.7, 0.05, 0.7), 0.02), Formen.mat(Color("7a3cff"), 0.8), p + Vector3(0, -1.05, 0))
	fuellung[c] = null

func _abzeichen(p: Vector3, r: int) -> void:
	var m := Formen.mat(Color(1, 1, 1, 0.75))
	if g == 1:
		Formen.neu(self, Formen.box(Vector3(0.4, 0.02, 0.11), 0.008), m, p + Vector3(0, 0.005, 0))
		if r == 0: Formen.neu(self, Formen.box(Vector3(0.11, 0.02, 0.4), 0.008), m, p + Vector3(0, 0.005, 0))
	else:
		# Schub: Balken wie ein Schild, Zug: Ring wie ein Haken
		if r == 0: for q in [-0.1, 0.1]: Formen.neu(self, Formen.box(Vector3(0.44, 0.02, 0.09), 0.008), m, p + Vector3(0, 0.005, q))
		else:
			var t := TorusMesh.new()
			t.inner_radius = 0.13
			t.outer_radius = 0.22
			Formen.neu(self, t, m, p + Vector3(0, 0.005, 0)).scale.y = 0.1

func _ziel(p: Vector3, f: int) -> Node3D:
	var k := Node3D.new()
	k.position = p
	add_child(k)
	var m := Formen.mat(BFARBE[f], 0.7)
	for e in [Vector3(-0.4, 0, 0), Vector3(0.4, 0, 0), Vector3(0, 0, -0.4), Vector3(0, 0, 0.4)]:
		Formen.neu(k, Formen.box(Vector3(0.1 if e.x else 0.9, 0.05, 0.9 if e.x else 0.1), 0.02), m, e + Vector3(0, 0.02, 0))
	_merkmal(k, f, Vector3(0, 0.015, 0), 0.2, m)
	return k

# Farben zusätzlich mit Form: Raute und Kreis
func _merkmal(k: Node3D, f: int, p: Vector3, gr: float, m: Material) -> void:
	if f == 0: Formen.neu(k, Formen.box(Vector3(gr * 1.7, 0.04, gr * 1.7), 0.015), m, p, Vector3(0, PI / 4, 0))
	else: Formen.neu(k, Formen.zyl(gr, 0.04, 24), m, p)

func _block(f: int, geist := false) -> Node3D:
	var k := Node3D.new()
	var c: Color = BFARBE[f]
	if geist:
		Formen.neu(k, Formen.box(Vector3(0.8, 0.8, 0.8), 0.1), Formen.mat(Color(c.lightened(0.15), 0.6), 0.5), Vector3(0, 0.42, 0))
		return k
	if g == 0:
		Formen.neu(k, Formen.box(Vector3(0.84, 0.8, 0.84), 0.06), Formen.mat(Color("c98b4f")), Vector3(0, 0.42, 0))
		for q in [-0.37, 0.37]:
			Formen.neu(k, Formen.box(Vector3(0.9, 0.12, 0.12), 0.03), Formen.mat(Color("96602f")), Vector3(0, 0.8, q))
			Formen.neu(k, Formen.box(Vector3(0.12, 0.12, 0.9), 0.03), Formen.mat(Color("96602f")), Vector3(q, 0.8, 0))
			for s in [-0.37, 0.37]: Formen.neu(k, Formen.box(Vector3(0.13, 0.84, 0.13), 0.03), Formen.mat(Color("96602f")), Vector3(q, 0.42, s))
		Formen.neu(k, Formen.box(Vector3(0.9, 0.16, 0.9), 0.03), Formen.mat(c, 0.1), Vector3(0, 0.42, 0))
	else:
		Formen.neu(k, Formen.box(Vector3(0.84, 0.72, 0.84), 0.13), Formen.mat(Color("5b6480"), 0, 0.35), Vector3(0, 0.44, 0))
		for q in [-0.35, 0.35]: for s in [-0.35, 0.35]: Formen.neu(k, Formen.box(Vector3(0.22, 0.8, 0.22), 0.06), Formen.mat(Color("cfd6e2"), 0, 0.3), Vector3(q, 0.44, s))
		Formen.neu(k, Formen.box(Vector3(0.88, 0.1, 0.88), 0.04), Formen.mat(c, 0.6), Vector3(0, 0.44, 0))
	_merkmal(k, f, Vector3(0, 0.85 if g == 0 else 0.82, 0), 0.2, Formen.mat(c, 0.6))
	return k

func _umgebung(kapitel: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(lv.karte)
	for i in 46:
		var p := Vector3(rng.randf_range(-7, W + 7), -1.45, rng.randf_range(-7, H + 6))
		if p.x > -2 and p.x < W + 2 and p.z > -2 and p.z < H + 2.2: continue
		var d := Node3D.new()
		d.position = p
		d.rotation.y = rng.randf() * TAU
		add_child(d)
		var bunt := Color.from_hsv(rng.randf(), 0.45, 0.8)
		if g == 0:
			match rng.randi() % 3:
				0: # Container
					d.rotation.y = roundf(rng.randf() * 3) * PI / 2
					Formen.neu(d, Formen.box(Vector3(2.4, 1.1, 1.1), 0.05), stoff(bunt.darkened(0.15), 4, 0), Vector3(0, 0.55, 0))
					for q in 9: Formen.neu(d, Formen.box(Vector3(0.08, 1.0, 1.16), 0.02), Formen.mat(bunt.darkened(0.3)), Vector3(-1.04 + q * 0.26, 0.55, 0))
				1: for q in 3: Formen.neu(d, Formen.zyl(0.32, 0.8, 18), Formen.mat(bunt), Vector3((q % 2) * 0.7, 0.4, (q / 2) * 0.68))
				2: for q in 3: Formen.neu(d, Formen.box(Vector3(0.8, 0.8, 0.8), 0.06), Formen.mat(Color("a87542")), Vector3((q % 2) * 0.9 if q < 2 else 0.4, 0.4 + (q / 2) * 0.82, 0), Vector3(0, q * 0.2, 0))
		else:
			match rng.randi() % 3:
				0: # Kristalle
					for q in 4: Formen.neu(d, Formen.zyl(0.2, rng.randf_range(0.8, 2.0), 6, 0.03), Formen.mat(bunt.lightened(0.2), 0.35, 0.2), Vector3(cos(q * 1.7) * 0.3, 0.5, sin(q * 1.7) * 0.3), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))
				1:
					Formen.neu(d, Formen.zyl(0.5, 0.3, 24), Formen.mat(Color("5b6480")), Vector3(0, 0.15, 0))
					Formen.neu(d, Formen.kugel(0.4), Formen.mat(bunt, 0.7), Vector3(0, 0.75, 0))
				2:
					Formen.neu(d, Formen.zyl(0.12, 1.8, 12), Formen.mat(Color("cfd6e2")), Vector3(0, 0.9, 0))
					for q in 3: Formen.neu(d, Formen.zyl(0.42 - q * 0.08, 0.1, 24), Formen.mat(bunt, 0.5), Vector3(0, 0.7 + q * 0.4, 0))

# --- Zustand ohne Bewegung setzen ---
func setze(a: Dictionary) -> void:
	gen += 1
	schlange.clear()
	laeuft = false
	seil.visible = false
	stand = a
	for i in bloecke.size():
		var c := int(a.S.b[i])
		bloecke[i].visible = c >= 0
		bloecke[i].scale = Vector3.ONE
		if c >= 0: bloecke[i].position = p3(c)
	for r in 2:
		bots[r].position = p3(int(a.S.p[r]))
		bots[r].alt_pos = Vector3.INF
	_versatz()
	_fuellen(a)
	_schalter(a, 0.0)

func _versatz() -> void: # beide auf einem Feld: nebeneinander stellen
	var gleich: bool = int(stand.S.p[0]) == int(stand.S.p[1])
	for r in 2: bots[r].koerper.position.x = (0.22 if r else -0.22) if gleich else 0.0

func _fuellen(a: Dictionary) -> void:
	var i := 0
	for c in fuellung:
		var voll := (int(a.S.f) >> i) & 1
		i += 1
		if voll and fuellung[c] == null:
			var k := Node3D.new()
			add_child(k)
			k.position = p3(c)
			Formen.neu(k, Formen.box(Vector3(0.96, 0.5, 0.96), 0.06), Formen.mat(Color("b57b43") if g == 0 else Color("7680a0")), Vector3(0, -0.27, 0))
			for q in [-0.3, 0, 0.3]: Formen.neu(k, Formen.box(Vector3(0.9, 0.03, 0.05), 0.01), Formen.mat(Color("8a5a2b") if g == 0 else Color("cfd6e2")), Vector3(0, -0.015, q))
			fuellung[c] = k
		elif not voll and fuellung[c] != null:
			fuellung[c].queue_free()
			fuellung[c] = null

func _schalter(a: Dictionary, dauer: float) -> void:
	for k in tueren:
		var y := -1.02 if a.auf else 0.0
		if absf(k.position.y - y) < 0.01: continue
		if dauer > 0:
			k.create_tween().tween_property(k, "position:y", y, dauer).set_trans(Tween.TRANS_QUAD)
			klang.emit("an")
		else: k.position.y = y
	for p in platten:
		var an: bool = float(p[0]) in a.S.b or int(p[0]) in a.S.b or float(p[0]) in a.S.p or int(p[0]) in a.S.p
		p[1].position.y = 0.01 if an else 0.08
		p[1].material_override = Formen.mat(Color("e85bc0"), 1.0 if an else 0.2)

# --- Ereignisse abspielen ---
func spiele(e: Dictionary) -> void:
	schlange.append(e)
	if not laeuft: _naechstes()

func ruhig() -> bool: return not laeuft

func _naechstes() -> void:
	if schlange.is_empty():
		laeuft = false
		return
	laeuft = true
	var meins := gen
	var e: Dictionary = schlange.pop_front()
	var f := 0.55 if schlange.size() > 2 else 1.0
	stand = e.a
	if e.t == "geh": await _gehe(int(e.r), e.pfad, f)
	else: await _zug(e, f)
	if meins != gen or not is_inside_tree(): return
	_fuellen(e.a)
	_schalter(e.a, 0.2)
	_versatz()
	_naechstes()

func _gehe(r: int, pfad: Array, f: float) -> void:
	if pfad.size() < 2: return
	bots[r].koerper.position.x = 0
	var tw := create_tween()
	for i in range(1, pfad.size()):
		var z := p3(int(pfad[i]))
		tw.tween_callback(func(): bots[r].schau(z - bots[r].position))
		tw.tween_property(bots[r], "position", z, 0.13 * f)
	_schritte(r)
	await tw.finished

func _schritte(_r: int) -> void: klang.emit("schritt")

func _zug(e: Dictionary, f: float) -> void:
	var r := int(e.r)
	var meins := gen
	await _gehe(r, e.an, f)
	if meins != gen: return
	var bot := bots[r]
	var bl := bloecke[int(e.b)]
	var von := p3(int(e.von))
	var weg: Array = e.weg
	var ziel := p3(int(weg[-1]))
	bot.koerper.position.x = 0
	bot.schau(von - bot.position)
	var n := weg.size()
	if g == 0:
		await get_tree().create_timer(0.1 * f).timeout
		if meins != gen: return
		bot.druck = 1.6
		klang.emit("schub")
		var dauer := 0.2 * n * f + 0.06
		var ende := p3(int(e.ende))
		var tw := create_tween().set_parallel()
		tw.tween_property(bl, "position", ziel, dauer).set_trans(Tween.TRANS_SINE)
		tw.tween_property(bot, "position", ende, dauer).set_trans(Tween.TRANS_SINE)
		if r == 1:
			seil.visible = true
			tw.tween_method(func(_x: float):
				seil.position = (bl.position + bot.position) / 2 + Vector3(0, 0.36, 0)
				seil.rotation.y = atan2(bl.position.x - bot.position.x, bl.position.z - bot.position.z), 0.0, 1.0, dauer)
		await tw.finished
		seil.visible = false
	else:
		bot.druck = 1.3
		klang.emit("funk")
		_wellen(bot.position, von, r)
		await get_tree().create_timer(0.22 * f).timeout
		if meins != gen: return
		klang.emit("schub")
		var tw := create_tween()
		tw.tween_property(bl, "position", ziel, (0.1 + 0.075 * n) * f).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		if meins != gen: return
		if not e.f:
			klang.emit("klick")
			funken(ziel + (ziel - von).normalized() * 0.45 + Vector3(0, 0.4, 0), Color("fff0b0"), 10)
			var d := (ziel - von).normalized() * -0.07
			var t2 := create_tween()
			t2.tween_property(bl, "position", ziel + d, 0.05)
			t2.tween_property(bl, "position", ziel, 0.07)
			await t2.finished
	if meins != gen: return
	if e.f:
		var tw := create_tween().set_parallel()
		tw.tween_property(bl, "position:y", -0.9, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await tw.finished
		if meins != gen: return
		bl.visible = false
		klang.emit("wachs")
		funken(ziel, Color("8fdcff") if g == 0 else Color("b48cff"), 26)
	else:
		for z in ziele:
			if int(z[0]) == int(weg[-1]) and int(z[1]) == int(lv.bloecke[int(e.b)][1]):
				klang.emit("knopf")
				funken(ziel + Vector3(0, 0.8, 0), BFARBE[z[1]], 22)

func _wellen(a: Vector3, b: Vector3, r: int) -> void:
	var d := b - a
	var m := Formen.mat(Color(Bot.FARBE[1][r].lightened(0.35), 0.8), 0.9)
	for i in 5:
		var t := TorusMesh.new()
		t.inner_radius = 0.24
		t.outer_radius = 0.3
		t.rings = 20
		t.ring_segments = 6
		var k := Formen.neu(self, t, m)
		k.rotation = Vector3(PI / 2, 0, 0) if absf(d.z) > absf(d.x) else Vector3(0, 0, PI / 2)
		var von := a if r == 0 else b
		var zu := b if r == 0 else a
		k.position = von + Vector3(0, 0.45, 0)
		k.scale = Vector3.ONE * 0.4
		var tw := k.create_tween()
		tw.tween_interval(i * 0.055)
		tw.set_parallel()
		tw.tween_property(k, "position", zu + Vector3(0, 0.45, 0), 0.26).set_delay(i * 0.055)
		tw.tween_property(k, "scale", Vector3.ONE * 1.2, 0.26).set_delay(i * 0.055)
		tw.set_parallel(false)
		tw.tween_callback(k.queue_free)

func funken(p: Vector3, farbe: Color, n: int) -> void:
	var q := CPUParticles3D.new()
	q.mesh = Formen.box(Vector3(0.1, 0.1, 0.1), 0.03)
	q.material_override = Formen.mat(farbe, 0.5)
	q.one_shot = true
	q.explosiveness = 0.95
	q.amount = n
	q.lifetime = 0.7
	q.direction = Vector3.UP
	q.spread = 75
	q.initial_velocity_min = 1.5
	q.initial_velocity_max = 3.6
	q.gravity = Vector3(0, -9, 0)
	q.scale_amount_min = 0.4
	q.scale_amount_max = 1.1
	q.position = p
	add_child(q)
	q.emitting = true
	q.finished.connect(q.queue_free)

# --- Auswahl und Hinweise ---
func zeig_moeglich(b: int, liste: Array) -> void:
	loesche_geister()
	if b < 0: return
	var farbe := int(lv.bloecke[b][1])
	var c := int(stand.S.b[b])
	var rahmen := Formen.mat(Color.WHITE, 0.9)
	for e in [Vector3(-0.47, 0, 0), Vector3(0.47, 0, 0), Vector3(0, 0, -0.47), Vector3(0, 0, 0.47)]:
		Formen.neu(geister, Formen.box(Vector3(0.05 if e.x else 0.98, 0.05, 0.98 if e.x else 0.05), 0.02), rahmen, p3(c, 0.9) + e)
	for m in liste:
		var k := _block(farbe, true)
		k.position = p3(int(m.z), -0.55 if m.f else 0.0)
		geister.add_child(k)
		for e in [Vector3(-0.44, 0, 0), Vector3(0.44, 0, 0), Vector3(0, 0, -0.44), Vector3(0, 0, 0.44)]:
			Formen.neu(geister, Formen.box(Vector3(0.09 if e.x else 0.96, 0.06, 0.96 if e.x else 0.09), 0.02), rahmen, p3(int(m.z), 0.05) + e)
		var a := p3(c, 0.06)
		var z := p3(int(m.z), 0.06)
		var d := z - a
		Formen.neu(geister, Formen.box(Vector3(maxf(absf(d.x), 0.08), 0.03, maxf(absf(d.z), 0.08)), 0.012), Formen.mat(Color(1, 1, 1, 0.55), 0.5), (a + z) / 2)

func loesche_geister() -> void:
	for k in geister.get_children(): k.queue_free()

func zeig(c: int, ziel: int) -> void:
	zeiger.position = p3(c, 1.5)
	zeiger.visible = true
	zeiger_zeit = 6
	for k in weg_marke.get_children(): k.queue_free()
	if ziel >= 0 and ziel != c:
		var m := Formen.mat(Color("fff04d"), 0.9)
		for e in [Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0), Vector3(0, 0, -0.42), Vector3(0, 0, 0.42)]:
			Formen.neu(weg_marke, Formen.box(Vector3(0.07 if e.x else 0.9, 0.05, 0.9 if e.x else 0.07), 0.02), m, p3(ziel, 0.08) + e)

func aktiv(r: int) -> void:
	for i in 2: bots[i].ring.visible = r == i or r == 2

func jubel() -> void:
	for b in bots:
		funken(b.position + Vector3(0, 1, 0), Color("ffd25e"), 30)
		var tw := b.create_tween()
		for i in 3:
			tw.tween_property(b, "position:y", 0.5, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(b, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

func _process(dt: float) -> void:
	zeit += dt
	geister.position.y = 0.03 + sin(zeit * 5) * 0.04
	zeiger.position.y = 1.45 + sin(zeit * 6) * 0.14
	zeiger.rotation.y = zeit * 2
	zeiger_zeit -= dt
	if zeiger_zeit <= 0 and zeiger.visible:
		zeiger.visible = false
		for k in weg_marke.get_children(): k.queue_free()
