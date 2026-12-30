class_name KI
extends RefCounted
# KI-Partner: plant mit dem Planer, laeuft und benutzt Dinge fuer Rolle r.
var g: Node          # Hauptspiel
var r := 0
var planer := Planer.new()
var laeuft := false
var plan: Array = []
var merk := ""
var warte := 0.0
var ratlos := false
var hinweis: Dictionary = {}
var dran := 0.0      # Sekunden, die der Mensch schon dran ist
var funk := 1.0
var haengt := 0.0
var nur_plan := false   # Berater: plant fuer den Menschen, laeuft aber nicht

func _init(spiel: Node, rolle: int) -> void:
	g = spiel
	r = rolle

func _merk() -> String:
	var ot := 1 - r
	if nur_plan and planer.sim: return planer._key(g.zelle(0), g.zelle(1), g.sim.st)
	return "%d_%s" % [planer._pk(ot, g.zelle(ot), g.sim.st) if planer.sim else -1, g.sim.st]

func neu_planen() -> void:
	planer = Planer.new()
	planer.begin(g.sim, g.zelle(0), g.zelle(1), 0 if nur_plan else r)
	merk = _merk()
	laeuft = true
	plan = []

func tick(dt: float) -> Vector2:
	var sim: Sim = g.sim
	warte = maxf(0, warte - dt)
	funk -= dt
	if funk <= 0 and not nur_plan: _funken()
	if laeuft:
		planer.work(2500)
		if not planer.done: return Vector2.ZERO
		laeuft = false
		if _merk() == merk:
			plan = planer.plan
			ratlos = not planer.found
			hinweis = plan[0] if not plan.is_empty() and plan[0].r != r else {}
			warte = maxf(warte, 0.15)
		return Vector2.ZERO
	if planer.sim != sim or _merk() != merk:
		neu_planen()
		return Vector2.ZERO
	if plan.is_empty():
		haengt += dt
		if haengt > 1.5 and not ratlos:
			haengt = 0
			merk = ""
		return Vector2.ZERO
	if nur_plan: return Vector2.ZERO
	var s: Dictionary = plan[0]
	if s.r != r:
		dran += dt
		return Vector2.ZERO
	dran = 0
	var z := g.zelle(r) as int
	var ziel := Vector2(int(s.c) % sim.w + 0.5, int(s.c) / sim.w + 0.5)
	var hier: Vector2 = g.pos[r]
	if s.t == "push" and z == s.c:
		var ab := (ziel - hier) * Vector2(absi(s.d.y), absi(s.d.x))
		haengt += dt
		if haengt > 2:
			merk = ""
			haengt = 0
		return Vector2(s.d) * 0.9 if ab.length() < 0.1 else ab * 6.0
	if z == s.c and hier.distance_to(ziel) < 0.14:
		if s.t == "go":
			plan.pop_front()
			if not plan.is_empty() and plan[0].r != r: hinweis = plan[0]
			warte = 0.2
			return Vector2.ZERO
		if warte > 0: return Vector2.ZERO
		var ot := 1 - r
		var t: Array = sim.use(r, s.i, sim.st) if s.t == "use" else sim.swap(sim.st, g.zelle(0), g.zelle(1))
		if t.is_empty():
			warte = 0.5
			merk = ""
			return Vector2.ZERO
		if not sim.can(ot, g.zelle(ot), t, sim.pressed(t, g.zelle(0), g.zelle(1))): return Vector2.ZERO
		warte = 0.7
		if s.t == "use": g.benutze(r, s.i)
		else: g.tausche(r)
		return Vector2.ZERO
	var m: int = sim.pressed(sim.st, -1 if r == 0 else g.zelle(0), g.zelle(1) if r == 0 else -1)
	var weg := _weg(z, s.c, m)
	if weg.is_empty():
		haengt += dt
		if haengt > 1.0:
			haengt = 0
			merk = ""
		return Vector2.ZERO
	haengt = 0
	var naechste: int = weg[0]
	var n := Vector2(naechste % sim.w + 0.5, naechste / sim.w + 0.5)
	var mitte := Vector2(z % sim.w + 0.5, z / sim.w + 0.5)
	# erst quer zur Laufrichtung einmitten, dann weiter
	var richt := (n - mitte)
	var quer := (mitte - hier) * (Vector2.ONE - richt.abs())
	if quer.length() > 0.12: richt = Vector2.ZERO
	var v := richt + quer * 6.0
	if naechste == z: v = (ziel - hier) * 6.0
	return v.limit_length(1.0)

func _weg(von: int, nach: int, m: int) -> Array:
	if von == nach: return [von]
	var sim: Sim = g.sim
	var prev := {nach: -1}
	var q := [nach]
	var k := 0
	while k < q.size():
		var c: int = q[k]
		k += 1
		for d in [1, -1, sim.w, -sim.w]:
			var z: int = c + d
			if z == von: return [c]
			if z >= 0 and z < sim.n and not prev.has(z) and sim.can(r, z, sim.st, m, true):
				prev[z] = c
				q.append(z)
	return []

func _funken() -> void:
	funk = 1.0
	if not g.sim.lv.get("funk", false): return
	if r == 0:
		if g.sim.seq_slot >= 0 and g.sim.st[g.sim.seq_slot] < g.sim.seq.size():
			g.funke(0)
			funk = 2.5
	else:
		var p: Vector2 = g.pos[0]
		for c in g.sim.n:
			if g.sim.base[0][c] == "x" and p.distance_to(Vector2(c % g.sim.w + 0.5, c / g.sim.w + 0.5)) < 3.2:
				g.funke(1)
				funk = 3.5
				return
