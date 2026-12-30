class_name Planer
extends RefCounted
# Breitensuche ueber beide Figuren und den Weltzustand. Dient als KI-Hirn, Hinweisgeber und Levelpruefer.
var sim: Sim
var queue: Array = []
var head := 0
var seen := {}
var pass_cache := {}
var flood_cache := {}
var label_cache := {}
var done := false
var plan: Array = []
var found := false
var first := 0
var goal_cell := -1   # Pruefmodus: irgendwer erreicht diese Zelle
var goal_role := 0

func begin(s: Sim, p0: int, p1: int, erst := 0) -> void:
	sim = s
	first = erst
	queue = [[p0, p1, s.st.duplicate(), -1, {}]]
	head = 0
	seen = {}
	flood_cache = {}
	pass_cache = {}
	label_cache = {}
	done = false
	found = false
	plan = []
	seen[_key(p0, p1, s.st)] = true

func skey(s: Array) -> int:
	var k := 1
	for v in s: k = (k << 8) | int(v)
	return k

func _label(r: int, s: Array) -> Array:
	var ck := r
	for i in sim.crates: ck = (ck << 8) | int(s[sim.objs[i].slot])
	if label_cache.has(ck): return label_cache[ck]
	var lab := []
	lab.resize(sim.n)
	lab.fill(-1)
	for c in sim.n:
		if lab[c] >= 0 or not _stat(r, c, s): continue
		lab[c] = c
		var q := [c]
		var k := 0
		while k < q.size():
			for d in [1, -1, sim.w, -sim.w]:
				var z: int = q[k] + d
				if lab[z] < 0 and _stat(r, z, s):
					lab[z] = c
					q.append(z)
			k += 1
	label_cache[ck] = lab
	return lab

func _stat(r: int, c: int, s: Array) -> bool:
	return sim.static_cell(r, c) and (sim.crates.is_empty() or sim.crate_at(c, s) < 0)

func _pk(r: int, c: int, s: Array) -> int:
	if sim.base[r][c] == "Z": return 253
	var i: int = sim.at[r][c]
	if i >= 0 and sim.objs[i].k == "plate": return c
	var l: int = _label(r, s)[c]
	return l if l >= 0 else c

func _key(a: int, b: int, s: Array) -> String:
	return "%d_%d_%d" % [_pk(0, a, s), _pk(1, b, s), skey(s)]

func flood(r: int, von: int, s: Array, m: int) -> Dictionary:
	var pk := "%d_%d_%d" % [r, skey(s), m]
	var ck := "%s_%d" % [pk, von]
	if flood_cache.has(ck): return flood_cache[ck]
	var ok = pass_cache.get(pk)
	if ok == null:
		ok = []
		ok.resize(sim.n)
		for c in sim.n: ok[c] = sim.can(r, c, s, m, true)
		pass_cache[pk] = ok
	var prev := {von: -1}
	var q := [von]
	var k := 0
	while k < q.size():
		var c: int = q[k]
		k += 1
		for d in [1, -1, sim.w, -sim.w]:
			var z: int = c + d
			if z >= 0 and z < sim.n and ok[z] and not prev.has(z):
				prev[z] = c
				q.append(z)
	flood_cache[ck] = prev
	return prev

# Rechnet hoechstens us Mikrosekunden; danach spaeter weitermachen.
func work(us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not done:
		if head >= queue.size() or head > 9000:
			done = true
			return
		_expand(head)
		head += 1
		if Time.get_ticks_usec() - t0 > us: return

func _expand(k: int) -> void:
	var nd: Array = queue[k]
	var s: Array = nd[2]
	for rr in 2:
		var r := rr if first == 0 else 1 - rr
		var me: int = nd[r]
		var ot: int = nd[1 - r]
		var m := sim.pressed(s, -1 if r == 0 else ot, ot if r == 0 else -1)
		var f := flood(r, me, s, m)
		if goal_cell >= 0 and r == goal_role and f.has(goal_cell):
			_finish(k)
			return
		for i in sim.objs.size():
			var kind: String = sim.objs[i].k
			if kind == "plate" or kind == "door" or kind == "crate": continue
			var t := sim.use(r, i, s)
			if t.is_empty() or (sim.seq_slot >= 0 and kind == "key" and t[sim.seq_slot] <= s[sim.seq_slot]): continue
			var best := -1
			for c in sim.spots(r, i):
				if f.has(c) and _stat(r, c, s):
					best = c
					break
			if best < 0: continue
			if not sim.can(1 - r, ot, t, sim.pressed(t, best if r == 0 else ot, ot if r == 0 else best), true): continue
			_add(k, r, best, ot, t, {"r": r, "t": "use", "i": i, "c": best})
			if done: return
		if sim.size_slot >= 0:
			var t2 := sim.swap(s, nd[0], nd[1])
			if not t2.is_empty():
				_add(k, r, me, ot, t2, {"r": r, "t": "swap", "c": me})
				if done: return
			for i in sim.crates:
				var c: int = s[sim.objs[i].slot]
				if c >= sim.n: continue
				for d in Sim.DIRS:
					var a := sim.id(sim.xy(c) - d)
					if not f.has(a): continue
					var t := sim.push(r, c, d, s)
					if t.is_empty() or sim.id(sim.xy(c) + d) == ot: continue
					_add(k, r, a, ot, t, {"r": r, "t": "push", "c": a, "d": d})
					if done: return
		var lab := _label(r, s)
		var had := {_pk(r, me, s): true}
		for c in f:
			if lab[c] < 0 or c == me: continue
			var pk := _pk(r, c, s)
			if had.has(pk): continue
			had[pk] = true
			_add(k, r, c, ot, s, {"r": r, "t": "go", "c": c})
			if done: return

func _add(k: int, r: int, me: int, ot: int, s: Array, step: Dictionary) -> void:
	var a := me if r == 0 else ot
	var b := ot if r == 0 else me
	var key := _key(a, b, s)
	if seen.has(key): return
	seen[key] = true
	queue.append([a, b, s, k, step])
	if goal_cell < 0 and sim.base[0][a] == "Z" and sim.base[1][b] == "Z": _finish(queue.size() - 1)

func _finish(k: int) -> void:
	done = true
	found = true
	while k > 0:
		plan.push_front(queue[k][4])
		k = queue[k][3]
