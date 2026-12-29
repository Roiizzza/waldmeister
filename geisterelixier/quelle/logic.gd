class_name Logic
## Regeln und Levelbau, ganz ohne Grafik. Gitter: 0 leer, 1 Stein, 2 Kristall, 10+i Flasche i.
const N := 8
const RING := 44
const DIR := [Vector2i(0,-1), Vector2i(1,0), Vector2i(0,1), Vector2i(-1,0)]

static func conf(n: int) -> Dictionary:
	return {
		count = mini(10 + int((n - 1) * 6.0), 54),
		els = 3 if n < 2 else 4 if n < 3 else 5 if n < 5 else 6,
		mix = 1.5 if n < 2 else minf(4.0 + n * 1.4, 16.0),
		max = 34 if n < 2 else maxi(17, 34 - (n - 1) * 3),
		stones = 0 if n < 3 else mini(1 + n / 4, 5),
		crystals = 0 if n < 2 else mini(1 + n / 2, 5),
		ice = 0.0 if n < 3 else minf(0.07 + n * 0.012, 0.22),
		mist = 0.0 if n < 5 else minf(0.08 + n * 0.015, 0.32)}

## Jedes fünfte Rezept ab 10 ist eine Meisterprüfung.
static func master(n: int) -> bool: return n >= 10 and n % 5 == 0
## Je Level die Variante, die zur Schwierigkeitskurve passt (gesucht mit test/kurve.gd).
const VAR := [0, 0, 0, 23, 25, 31, 14, 18, 8, 3, 13, 10, 4, 5, 28, 38, 3, 10, 5, 8, 9, 32, 30, 42, 28, 32, 44, 12, 7, 6, 6, 2, 2, 10, 18, 4, 11, 16, 30, 2, 21, 19, 16, 24, 28, 36, 8, 2, 0, 32, 6, 17, 2, 19, 4, 10, 0, 4, 0, 26, 5, 41, 32, 38, 1, 0, 10, 3, 14, 24, 18, 31, 6, 5, 11, 38, 44, 15, 2, 2, 1, 15, 33, 11, 4, 10, 4, 14, 41, 17, 37, 6, 10, 35, 5, 1, 14, 7, 10, 0, 39, 28, 4, 35, 42, 4, 0, 12, 2, 32, 17, 9, 0, 32, 12, 4, 0, 9, 42, 1]

## Entfernung bis zum Hindernis; hit = -1 heißt freie Bahn.
static func scan(grid: Array, p: Vector2i, d: int) -> Dictionary:
	var q := p; var k := 0
	while true:
		q += DIR[d]
		if q.x < 0 or q.y < 0 or q.x >= N or q.y >= N: return {hit = -1, dist = k + 1}
		if grid[q.y * N + q.x] != 0: return {hit = q.y * N + q.x, dist = k}
		k += 1
	return {}

static func clear_near(grid: Array, p: Vector2i) -> Array:
	var out := []
	for d in DIR:
		var q: Vector2i = p + d
		if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and grid[q.y * N + q.x] == 2:
			grid[q.y * N + q.x] = 0; out.append(q)
	return out

static func cell_ok(kind: int, x: int, y: int) -> bool:
	var ax := absf(x - 3.5); var ay := absf(y - 3.5)
	match kind:
		1: return ax + ay < 5.6
		2: return not (ax < 1 and ay < 1)
		3: return ax < 2.6 or ay < 2.6
		4: return not (ax > 3 and ay < 1)
	return true

static func build(n: int, va := -1) -> Dictionary:
	if va < 0: va = VAR[n - 1] if n <= VAR.size() else 0
	var c := conf(n); var r := RandomNumberGenerator.new(); r.seed = n * 7919 + 41 + va * 104729
	var kind := n % 5; var cells := []
	for y in N: for x in N:
		if cell_ok(kind, x, y): cells.append([Vector2(x - 3.5, y - 3.5).length() + r.randf() * 2.2, Vector2i(x, y)])
	cells.sort_custom(func(a, b): return a[0] < b[0])
	cells = cells.slice(0, c.count + c.stones + c.crystals).map(func(a): return a[1])
	for i in range(cells.size() - 1, 0, -1):
		var j := r.randi_range(0, i); var t = cells[i]; cells[i] = cells[j]; cells[j] = t
	var grid := []; grid.resize(N * N); grid.fill(0)
	var bot := []
	for i in cells.size():
		var p: Vector2i = cells[i]
		if i < c.stones: grid[p.y * N + p.x] = 1
		elif i < c.stones + c.crystals: grid[p.y * N + p.x] = 2
		else:
			grid[p.y * N + p.x] = 10 + bot.size(); bot.append({p = p, id = bot.size()})
	var stones := []; var crystals := []
	for y in N: for x in N:
		if grid[y * N + x] == 1: stones.append(Vector2i(x, y))
		if grid[y * N + x] == 2: crystals.append(Vector2i(x, y))
	var left := bot.duplicate(); var order := []
	while left.size():
		var free := []; var near := []
		for b in left: for d in 4:
			var s := scan(grid, b.p, d)
			if s.hit < 0:
				free.append([b, d])
				if s.dist < 3: near.append([b, d])
		if free.is_empty():
			var drop = left.pick_random() if false else left[r.randi_range(0, left.size() - 1)]
			grid[drop.p.y * N + drop.p.x] = 0; left.erase(drop); continue
		# lange Wege bevorzugen: die Flasche zeigt dann über viele andere hinweg
		var pool := free.filter(func(f): return not near.has(f)) if r.randf() < 0.7 else free
		if pool.is_empty(): pool = free
		var f = pool[r.randi_range(0, pool.size() - 1)]
		f[0].d = f[1]; order.append(f[0]); left.erase(f[0]); grid[f[0].p.y * N + f[0].p.x] = 0; clear_near(grid, f[0].p)
	for i in order.size():
		var b = order[i]; var q := r.randf()
		b.cap = 4 if q < 0.34 else 6 if q < 0.76 else 8
		b.el = r.randi_range(0, c.els - 1)
		while i > 1 and order[i - 1].el == b.el and order[i - 2].el == b.el: b.el = r.randi_range(0, c.els - 1)
		b.ice = r.randi_range(2, mini(i, 12)) if i > 3 and r.randf() < c.ice else 0
		b.mist = b.ice == 0 and r.randf() < c.mist
	var w: float = c.mix; var qu := []; var tries := 0
	while true:
		qu = feed(order, w, r); tries += 1
		if solves(order, qu, c.max) or tries > 250: break
		if tries % 8 == 0: w *= 0.8
	return {order = order, queue = qu, max = c.max, stones = stones, crystals = crystals, kind = kind}

static func feed(order: Array, w: float, r: RandomNumberGenerator) -> Array:
	var ps := []
	for i in order.size():
		var l: int = order[i].cap
		while l > 0:
			var k := mini(l, 2 if r.randf() < 0.5 else 4); ps.append([i + r.randf() * w, order[i].el, k]); l -= k
	ps.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for e in ps: for k in e[2]: out.append(e[1])
	return out

static func fresh(q: Array, mx: int) -> Dictionary:
	var s := {q = q, i = 0, n = 0, max = mx, ring = [0,0,0,0,0,0], park = []}; settle(s); return s
static func settle(s: Dictionary) -> void:
	var go := true
	while go:
		go = false
		for p in s.park:
			var k := mini(p[1], s.ring[p[0]])
			if k > 0: p[1] -= k; s.ring[p[0]] -= k; s.n -= k; go = true
		s.park = s.park.filter(func(p): return p[1] > 0)
		while s.n < s.max and s.i < s.q.size(): s.ring[s.q[s.i]] += 1; s.i += 1; s.n += 1; go = true
static func solves(order: Array, q: Array, mx: int) -> bool:
	var s := fresh(q, mx)
	for b in order:
		if s.park.size() >= 4: return false
		s.park.append([b.el, b.cap]); settle(s)
	return s.park.is_empty()

## Spielt ein Level mit zufälligen oder überlegten Zügen durch (nur für Tests).
static func bot(L: Dictionary, smart: bool, slots := 4) -> int:
	var grid := []; grid.resize(64); grid.fill(0)
	for p in L.stones: grid[p.y * N + p.x] = 1
	for p in L.crystals: grid[p.y * N + p.x] = 2
	for b in L.order: grid[b.p.y * N + b.p.x] = 10
	var left: Array = L.order.duplicate(); var s := fresh(L.queue, L.max); var gone := 0
	while left.size():
		if s.park.size() >= slots: return 0
		var f := left.filter(func(b): return b.ice <= gone and scan(grid, b.p, b.d).hit < 0)
		if f.is_empty(): return -1
		var b = f.pick_random()
		if smart:
			var v := -1e9
			for o in f:
				var need := 0
				for p in s.park: if p[0] == o.el: need += p[1]
				var k: float = minf(0, s.ring[o.el] - need - o.cap) + randf() * 0.5
				if k > v: v = k; b = o
		left.erase(b); gone += 1; grid[b.p.y * N + b.p.x] = 0; clear_near(grid, b.p)
		s.park.append([b.el, b.cap]); settle(s)
	return 1 if s.park.is_empty() else -2
