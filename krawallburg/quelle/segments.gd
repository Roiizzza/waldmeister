# Die Hindernis-Abschnitte. Jeder baut sich ab z, liefert sein Ende und weiß,
# wie Bots ihn durchqueren.
class_name Segments
extends RefCounted

class Seg:
	var c: Course
	var index := 0
	var z0 := 0.0
	var z1 := 0.0
	var cp_y := 0.0
	func build(z: float) -> float:
		return z
	func update(_dt: float) -> void:
		pass
	func interact(_r: Runner) -> void:
		pass
	func bot(r: Runner, _dt: float) -> void:
		run(r, r.lane)
		jump_gaps(r)
	func touched(_r: Runner, _s) -> void:
		pass
	func stepped(_r: Runner, _s) -> void:
		pass
	func run(r: Runner, x: float) -> void:
		r.cmd.move = Vector2(clampf((x - r.position.x) * 0.5, -1, 1), -1).normalized()
	func jump_gaps(r: Runner) -> void:
		if c.gap_ahead(r):
			r.cmd.jump = true

# Dreht sich ein Balken um "p", trifft er alles in Bodennähe.
static func bar_hit(r: Runner, p: Vector3, a: float, half: float, w: float) -> void:
	if r.position.y > p.y + 0.55 or r.position.y < p.y - 0.4:
		return
	var q := Vector2(r.position.x - p.x, r.position.z - p.z)
	var dir := Vector2(cos(a), sin(a))
	var along := q.dot(dir)
	if absf(along) < half and absf(q.cross(dir)) < 0.55:
		var tan := Vector2(-dir.y, dir.x) * signf(w * along)
		r.knock(Vector3(tan.x * 11.0, 7.0, tan.y * 11.0), 0.8)

static func bar_jump(seg: Seg, r: Runner, p: Vector3, a: float, half: float, w: float) -> void:
	var q := Vector2(r.position.x - p.x, r.position.z - p.z)
	if q.length() > half + 0.8 or not r.on_ground:
		return
	var soon := q + Vector2(r.vel.x, r.vel.z) * 0.17
	var a2 := a + w * 0.17
	if absf(soon.cross(Vector2(cos(a2), sin(a2)))) < 0.8 and r.brain.get("miss", 0.0) < seg.c.t:
		if seg.c.rng.randf() < 0.55 + r.skill * 0.4:
			r.cmd.jump = true
		else:
			r.brain.miss = seg.c.t + 0.7

class Doors extends Seg:
	var rows: Array = []
	func build(z: float) -> float:
		c.platform(0, z, z - 34.0, 14.0)
		for k in 3:
			var rz := z - 8.0 - k * 10.0
			var row := []
			var paper := [0, 1, 2, 3, 4]
			while paper.size() > 2:
				paper.remove_at(c.rng.randi() % paper.size())
			for i in 5:
				var x := -5.6 + i * 2.8
				var s := c.solid(Vector3(x, 1.5, rz), Vector3(2.4, 3.0, 0.3), c.candy(c.theme.trim), self)
				c.box_mesh(Vector3(0, 0.6, 0), Vector3(1.6, 0.3, 0.36), c.candy(Color(1, 0.95, 0.8)), s.node)
				c.ball_mesh(0.18, Vector3(0.7, -0.2, 0.2), Art.flat(Color(1, 0.8, 0.2), 0.3, 0.6), s.node)
				s.data = {"paper": i in paper, "x": x, "z": rz, "shake": 0.0}
				row.append(s)
			for i in 6:
				c.solid(Vector3(-7.0 + i * 2.8, 1.8, rz), Vector3(0.4, 3.6, 0.7), c.candy(c.theme.side))
			c.solid(Vector3(0, 3.8, rz), Vector3(14.6, 0.5, 0.9), c.candy(Color(1, 0.95, 0.85)))
			c.berry(Vector3(-5.6 + (c.rng.randi() % 5) * 2.8, 0.8, rz - 4.0))
			rows.append(row)
		return z - 34.0

	func touched(r: Runner, s) -> void:
		if not s.data.has("paper"):
			return
		if s.data.paper:
			s.solid = false
			s.node.visible = false
			r.vel.z *= 0.8
			c.effects.append(["break", Vector3(s.data.x, 1.4, s.data.z)])
		else:
			if s.data.shake <= 0.0:
				s.data.shake = 0.35
				if Vector2(r.vel.x, r.vel.z).length() > 2.0 or r.dive_t > 0.0:
					c.effects.append(["thud", Vector3(s.data.x, 1.0, s.data.z)])
				r.vel.z = 5.0
			if not r.is_player:
				r.brain.get_or_add("bad", {})[s] = true
				r.brain.erase("door")
				r.brain.back = 0.3

	func update(dt: float) -> void:
		for row in rows:
			for s in row:
				if s.data.shake > 0.0:
					s.data.shake -= dt
					s.node.position.x = s.data.x + sin(s.data.shake * 70.0) * s.data.shake * 0.3

	func bot(r: Runner, dt: float) -> void:
		var row: Array = []
		for k in rows.size():
			if r.position.z > rows[k][0].data.z - 0.4:
				row = rows[k]
				break
		if row.is_empty():
			run(r, r.lane)
			return
		if r.brain.get("back", 0.0) > 0.0:
			r.brain.back -= dt
			r.cmd.move = Vector2(0, 1)
			return
		var door = r.brain.get("door")
		var open := row.filter(func(s): return not s.solid)
		if door == null or not door in row or (not open.is_empty() and door.solid and c.rng.randf() < dt * 3.0 * r.skill):
			var bad: Dictionary = r.brain.get("bad", {})
			var pick: Array = open if not open.is_empty() else row.filter(func(s): return not bad.has(s))
			if pick.is_empty():
				pick = row
			pick.sort_custom(func(a, b): return absf(a.data.x - r.position.x) < absf(b.data.x - r.position.x))
			door = pick[0] if (not open.is_empty() or c.rng.randf() < 0.5) else pick[c.rng.randi() % pick.size()]
			r.brain.door = door
		var dx: float = door.data.x - r.position.x
		if r.position.z - door.data.z < 1.8 and absf(dx) > 0.7:
			r.cmd.move = Vector2(signf(dx), 0.35).normalized()
		else:
			r.cmd.move = Vector2(clampf(dx * 0.9, -1, 1), -1).normalized()

class Sweepers extends Seg:
	var bars: Array = []
	func build(z: float) -> float:
		c.platform(0, z, z - 36.0, 13.0)
		for k in 3:
			var p := Vector3(0, 0, z - 7.0 - k * 11.0)
			var piv := Node3D.new()
			piv.position = p + Vector3(0, 0.45, 0)
			c.add_child(piv)
			var col: Color = [Color(1.0, 0.35, 0.4), Color(0.2, 0.75, 0.95), Color(1.0, 0.75, 0.15)][k]
			c.box_mesh(Vector3.ZERO, Vector3(11.8, 0.45, 0.45), c.candy(col), piv)
			for s in [-5.9, 5.9]:
				c.ball_mesh(0.42, Vector3(s, 0, 0), c.candy(col), piv)
			c.cyl(0.55, 0.75, 1.5, p + Vector3(0, 0.75, 0), c.candy(c.theme.side))
			c.solid(p + Vector3(0, 0.75, 0), Vector3(0.9, 1.5, 0.9))
			bars.append({"p": p, "n": piv, "a": c.rng.randf() * TAU, "w": (1.5 + k * 0.3) * (1.0 if k % 2 == 0 else -1.0)})
			c.berry(p + Vector3(3.5 if k % 2 == 0 else -3.5, 2.3, 0))
		return z - 36.0

	func update(dt: float) -> void:
		for b in bars:
			b.a += b.w * dt
			b.n.rotation.y = -b.a

	func interact(r: Runner) -> void:
		for b in bars:
			Segments.bar_hit(r, b.p, b.a, 6.1, b.w)

	func bot(r: Runner, _dt: float) -> void:
		run(r, 3.0 if r.lane > 0 else -3.0)
		for b in bars:
			Segments.bar_jump(self, r, b.p, b.a, 6.1, b.w)

class Hammers extends Seg:
	const L := 6.5
	var pends: Array = []
	func build(z: float) -> float:
		c.platform(0, z, z - 36.0, 5.0)
		for k in 5:
			var hz := z - 5.0 - k * 6.4
			var piv := Node3D.new()
			piv.position = Vector3(0, L + 1.1, hz)
			c.add_child(piv)
			c.box_mesh(Vector3(0, -L * 0.5, 0), Vector3(0.25, L, 0.25), c.candy(Color(0.95, 0.9, 0.8)), piv)
			var head := c.cyl(0.95, 0.95, 2.0, Vector3(0, -L, 0), c.candy(Color(0.95, 0.3, 0.45)), 9, piv)
			head.rotation.z = PI * 0.5
			for s in [-1.0, 1.0]:
				var cap := c.cyl(1.05, 1.05, 0.25, Vector3(s * 1.05, -L, 0), c.candy(Color(1, 0.85, 0.25)), 9, piv)
				cap.rotation.z = PI * 0.5
				c.box_mesh(Vector3(s * 7.4, 3.0, hz), Vector3(0.7, 11.0, 0.7), c.candy(c.theme.side))
			c.box_mesh(Vector3(0, L + 1.45, hz), Vector3(15.4, 0.6, 0.6), c.candy(c.theme.trim))
			pends.append({"z": hz, "n": piv, "w": 1.7 + c.rng.randf() * 0.6, "ph": c.rng.randf() * TAU})
			if k % 2 == 0:
				c.berry(Vector3(0, 0.8, hz - 3.2))
		return z - 36.0

	func ang(p: Dictionary, time: float) -> float:
		return sin(time * p.w + p.ph)

	func update(_dt: float) -> void:
		for p in pends:
			p.n.rotation.z = ang(p, c.t)

	func interact(r: Runner) -> void:
		for p in pends:
			if absf(r.position.z - p.z) > 1.4:
				continue
			var a := ang(p, c.t)
			var head := Vector3(sin(a) * L, L + 1.1 - cos(a) * L, p.z)
			var d := head - (r.position + Vector3(0, 0.6, 0))
			if absf(d.x) < 1.45 and absf(d.y) < 1.3 and absf(d.z) < 1.3:
				r.knock(Vector3(signf(cos(c.t * p.w + p.ph)) * 12.0, 8.0, 1.0))

	func bot(r: Runner, dt: float) -> void:
		run(r, r.lane * 0.2)
		for p in pends:
			var d: float = r.position.z - p.z
			if d > 1.7 and d < 2.6 and r.on_ground and r.brain.get("rush", 0.0) <= 0.0:
				for k in 6:
					if absf(sin(ang(p, c.t + 0.1 + k * 0.09)) * L) < 2.3:
						r.cmd.move = Vector2.ZERO
						if c.rng.randf() < dt * (1.0 - r.skill) * 0.4:
							r.brain.rush = 1.0
		r.brain.rush = r.brain.get("rush", 0.0) - dt

class Bounce extends Seg:
	var pads: Array = []
	func build(z: float) -> float:
		for k in 3:
			var pz := z - 4.6 - k * 7.0
			for x in [-4.6, 0.0, 4.6]:
				var s := c.solid(Vector3(x, -0.75, pz), Vector3(3.8, 0.7, 3.8))
				s.surf = "bounce"
				s.node = Node3D.new()
				s.node.position = Vector3(x, -0.4, pz)
				c.add_child(s.node)
				c.cyl(1.9, 2.1, 0.55, Vector3(0, -0.3, 0), c.candy(c.theme.trim), 10, s.node)
				c.cyl(1.5, 1.5, 0.1, Vector3(0, 0.02, 0), Art.flat(Color(0.35, 0.2, 0.6), 0.3, 0.35), 10, s.node)
				c.cyl(0.3, 0.3, 2.0, Vector3(x, -1.8, pz), c.candy(c.theme.side), 7)
				s.data = {"hit": 0.0}
				pads.append(s)
			c.berry(Vector3([-4.6, 0.0, 4.6][c.rng.randi() % 3], 4.0, pz - 1.0))
		var end := z - 23.0
		return end

	func update(dt: float) -> void:
		for s in pads:
			s.data.hit = maxf(0.0, s.data.hit - dt)
			s.node.position.y = -0.4 - sin(s.data.hit * 25.0) * s.data.hit * 1.2

	func bot(r: Runner, _dt: float) -> void:
		var x := 0.0 if absf(r.lane) < 1.8 else signf(r.lane) * 4.6
		var first := z0 - 4.0 - 4.6
		r.brain.air = true
		if r.on_ground:
			run(r, x)
			jump_gaps(r)
			return
		# Nächstes Ziel: das Trampolin hinter dem, von dem man gerade kommt.
		var hop := 0
		if r.vel.y > 13.0:
			r.brain.hop = clampi(int(round((first - r.position.z) / 7.0)) + 1, 0, 3)
		hop = r.brain.get("hop", 0)
		var target := first - hop * 7.0 if hop < 3 else z1 - 2.0
		var y := r.position.y + 0.4
		var time: float
		if r.vel.y > 0.0:
			time = r.vel.y / Runner.RISE + sqrt(maxf(0.0, 2.0 * (y + r.vel.y * r.vel.y / (2.0 * Runner.RISE)) / Runner.FALL))
		else:
			time = (r.vel.y + sqrt(maxf(0.0, r.vel.y * r.vel.y + 2.0 * Runner.FALL * y))) / Runner.FALL
		var want := (target - r.position.z) / maxf(time, 0.12)
		r.cmd.move = Vector2(clampf((x - r.position.x) * 0.6, -0.6, 0.6), clampf(want / Runner.SPEED, -1.0, 1.0))

class Bumpers extends Seg:
	func build(z: float) -> float:
		c.platform(0, z, z - 30.0, 14.0)
		for row in 5:
			var n := 3 if row % 2 == 0 else 4
			for i in n:
				var x := (i - (n - 1) * 0.5) * 3.8 + c.rng.randf_range(-0.4, 0.4)
				var p := Vector3(x, 0, z - 5.0 - row * 5.0)
				var node := Node3D.new()
				node.position = p
				c.add_child(node)
				c.cyl(0.9, 1.0, 0.4, Vector3(0, 0.2, 0), c.candy(c.theme.side), 9, node)
				c.cyl(0.65, 0.65, 0.9, Vector3(0, 0.8, 0), Art.flat(Color(1.0, 0.3, 0.55), 0.3, 0.25), 9, node)
				c.ball_mesh(0.75, Vector3(0, 1.4, 0), c.candy(Color(1, 0.85, 0.2)), node)
				c.bumpers.append({"p": p, "r": 0.85, "node": node, "hit": 0.0})
			c.berry(Vector3(c.rng.randf_range(-5, 5), 0.8, z - 7.5 - row * 5.0))
		return z - 30.0

	func bot(r: Runner, _dt: float) -> void:
		run(r, r.lane)
		for bu in c.bumpers:
			var d: float = r.position.z - bu.p.z
			var dx: float = r.position.x - bu.p.x
			if d > 0.0 and d < 1.5 + r.skill * 2.0 and absf(dx) < 1.5:
				var away := 1.0 if dx > 0.0 else -1.0
				if absf(bu.p.x + away * 1.9) > 6.5:
					away = -away
				r.cmd.move = Vector2(away, -0.6).normalized()

class Belts extends Seg:
	var stripes: Array = []
	var hurdles: Array = []
	func build(z: float) -> float:
		var lanes := [[-4.4, 4.5], [0.0, -4.0], [4.4, 4.5]]
		if c.rng.randf() < 0.5:
			lanes = [[-4.4, -4.0], [0.0, 4.5], [4.4, 4.5]]
		for l in lanes:
			var s := c.platform(l[0], z, z - 30.0, 4.3)
			s.belt = Vector3(0, 0, l[1])
			for i in 10:
				var m := c.box_mesh(Vector3(l[0], 0.03, z - 1.5 - i * 3.0), Vector3(3.4, 0.03, 0.6), c.candy(Color(0.2, 0.9, 0.5) if l[1] < 0 else Color(0.95, 0.3, 0.3)))
				m.set_meta("dyn", true)
				stripes.append([m, l[1]])
		for k in 3:
			var hz := z - 8.0 - k * 8.0
			c.solid(Vector3(0, 0.4, hz), Vector3(13.2, 0.8, 0.5), c.candy(c.theme.trim))
			hurdles.append(hz)
			c.berry(Vector3(c.rng.randi_range(-1, 1) * 4.4, 2.2, hz))
		return z - 30.0

	func update(dt: float) -> void:
		for s in stripes:
			s[0].position.z += s[1] * dt
			if s[0].position.z > z0 - 4.3:
				s[0].position.z -= 29.4
			elif s[0].position.z < z1 + 0.3:
				s[0].position.z += 29.4

	func bot(r: Runner, _dt: float) -> void:
		var fast := 0.0
		for s in c.buckets.get(c._key(r.position.z - 3.0), []):
			if s.belt.z < 0.0:
				fast = (s.a.x + s.b.x) * 0.5
		run(r, fast + r.lane * 0.2)
		for hz in hurdles:
			if r.position.z - hz > 0.4 and r.position.z - hz < 1.7:
				r.cmd.jump = true
		jump_gaps(r)

class Discs extends Seg:
	var list: Array = []
	var bar := {}
	func build(z: float) -> float:
		var dz := z - 5.6
		for k in 4:
			var center := Vector3(c.rng.randf_range(-1.2, 1.2), 0, dz)
			var node := Node3D.new()
			node.position = center
			c.add_child(node)
			var col: Color = [Color(1.0, 0.45, 0.55), Color(0.3, 0.75, 1.0), Color(1.0, 0.8, 0.2), Color(0.55, 0.85, 0.35)][k]
			c.cyl(4.8, 4.2, 0.9, Vector3(0, -0.45, 0), c.candy(col), 14, node)
			for i in 4:
				var a := TAU * i / 4
				c.box_mesh(Vector3(cos(a) * 3.0, 0.02, sin(a) * 3.0), Vector3(1.1, 0.05, 1.1), c.candy(Color(1, 0.97, 0.9)), node)
			c.cyl(0.8, 0.8, 5.0, center + Vector3(0, -3.2, 0), c.candy(c.theme.side), 8)
			var w := (0.55 + c.rng.randf() * 0.35) * (1.0 if k % 2 == 0 else -1.0)
			c.discs.append({"c": center, "r": 4.8, "w": w})
			list.append({"n": node, "c": center, "w": w})
			c.berry(center + Vector3(3.2, 0.8, 0))
			dz -= 10.4
		var piv := Node3D.new()
		piv.position = list[2].c + Vector3(0, 0.45, 0)
		c.add_child(piv)
		c.box_mesh(Vector3.ZERO, Vector3(7.6, 0.4, 0.4), c.candy(Color(0.6, 0.3, 0.85)), piv)
		bar = {"p": list[2].c, "n": piv, "a": 0.0, "w": -1.5}
		return z - 42.0

	func update(dt: float) -> void:
		for d in list:
			d.n.rotation.y -= d.w * dt
		bar.a += bar.w * dt
		bar.n.rotation.y = -bar.a

	func interact(r: Runner) -> void:
		Segments.bar_hit(r, bar.p, bar.a, 3.9, bar.w)

	func bot(r: Runner, _dt: float) -> void:
		var target := Vector3(r.lane * 0.2, 0, z1 - 2.0)
		for d in list:
			if d.c.z < r.position.z - 2.0:
				target = d.c
				break
		var v := Vector2(target.x - r.position.x, target.z - r.position.z).normalized()
		r.cmd.move = v
		jump_gaps(r)
		Segments.bar_jump(self, r, bar.p, bar.a, 3.9, bar.w)

class Pistons extends Seg:
	var list: Array = []
	func build(z: float) -> float:
		c.platform(0, z, z - 34.0, 8.0)
		for k in 6:
			var pz := z - 4.5 - k * 5.0
			var side := 1.0 if k % 2 == 0 else -1.0
			var home := Vector3(side * 8.0, 0.95, pz)
			var s := c.solid(home, Vector3(7.0, 1.9, 1.8), c.candy(Color(0.95, 0.35, 0.4) if k % 2 == 0 else Color(0.35, 0.55, 0.95)), self)
			c.box_mesh(Vector3(-side * 3.6, 0, 0), Vector3(0.4, 2.1, 2.0), c.candy(Color(1, 0.9, 0.3)), s.node)
			c.box_mesh(Vector3(side * 12.0, 0.6, pz), Vector3(1.0, 3.6, 2.6), c.candy(c.theme.side))
			list.append({"s": s, "side": side, "z": pz, "ph": k * 1.1 + c.rng.randf(), "out": 0.0, "v": 0.0})
			if k % 2 == 1:
				c.berry(Vector3(-side * 2.5, 0.8, pz))
		return z - 34.0

	func ext(p: Dictionary, time: float) -> float:
		# schnell raus, kurz halten, langsam zurück
		var k := fposmod(time * 0.42 + p.ph * 0.3, 1.0)
		if k < 0.45:
			return 0.0
		if k < 0.55:
			return (k - 0.45) / 0.1
		if k < 0.7:
			return 1.0
		return 1.0 - (k - 0.7) / 0.3

	func update(dt: float) -> void:
		for p in list:
			var e := ext(p, c.t)
			p.v = (e - p.out) / maxf(dt, 0.001)
			p.out = e
			p.s.center_to(Vector3(p.side * (8.0 - e * 7.0), 0.95, p.z))
			p.s.carry = Vector3.ZERO

	func interact(r: Runner) -> void:
		for p in list:
			if p.v > 1.0 and absf(r.position.z - p.z) < 1.35 and r.position.y < 1.8:
				var front: float = p.s.a.x if p.side > 0 else p.s.b.x
				if (r.position.x - front) * -p.side < 0.7:
					r.knock(Vector3(-p.side * 13.0, 7.0, 0), 0.7)

	func bot(r: Runner, _dt: float) -> void:
		run(r, r.lane * 0.25)
		for p in list:
			var d: float = r.position.z - p.z
			if d > 1.45 and d < 2.3 and r.on_ground:
				if (ext(p, c.t + 0.15) > 0.05 or ext(p, c.t + 0.5) > 0.05) and c.rng.randf() < 0.97 + r.skill * 0.03:
					r.cmd.move = Vector2.ZERO

class Wind extends Seg:
	var fans: Array = []
	var puffs: Array = []
	func build(z: float) -> float:
		c.platform(0, z, z - 32.0, 7.5)
		for k in 3:
			var wz := z - 6.0 - k * 10.0
			var side := 1.0 if k % 2 == 0 else -1.0
			var x := -side * 8.0
			c.cyl(0.5, 0.7, 5.0, Vector3(x, -0.5, wz), c.candy(c.theme.side))
			var hub := Node3D.new()
			hub.position = Vector3(x + side * 0.7, 2.0, wz)
			c.add_child(hub)
			for i in 4:
				var blade := Node3D.new()
				blade.rotation.x = TAU * i / 4
				hub.add_child(blade)
				c.box_mesh(Vector3(0, 1.1, 0), Vector3(0.18, 2.2, 0.8), c.candy(c.theme.trim), blade)
			c.ball_mesh(0.5, Vector3.ZERO, c.candy(Color(1, 0.95, 0.85)), hub)
			var cp := CPUParticles3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.9, 0.05, 0.05)
			cp.mesh = bm
			cp.material_override = Art.flat(Color(1, 1, 1), 0.5, 0.6)
			cp.position = Vector3(x + side * 1.5, 1.5, wz)
			cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			cp.emission_box_extents = Vector3(0.2, 1.4, 3.0)
			cp.direction = Vector3(side, 0, 0)
			cp.spread = 2.0
			cp.gravity = Vector3.ZERO
			cp.initial_velocity_min = 11.0
			cp.initial_velocity_max = 15.0
			cp.amount = 24
			cp.lifetime = 1.0
			c.add_child(cp)
			fans.append({"z": wz, "side": side, "hub": hub, "p": cp, "ph": k * 1.7, "on": false})
			c.berry(Vector3(side * 2.8, 0.8, wz))
		return z - 32.0

	func update(dt: float) -> void:
		for f in fans:
			f.on = sin(c.t * 1.5 + f.ph) > -0.2
			f.p.emitting = f.on
			f.hub.rotation.x += dt * (22.0 if f.on else 3.0)

	func interact(r: Runner) -> void:
		for f in fans:
			if f.on and absf(r.position.z - f.z) < 3.2 and r.position.y > -0.5 and r.tumble <= 0.0:
				r.position.x += f.side * (3.4 if r.on_ground else 6.0) / 60.0

	func bot(r: Runner, _dt: float) -> void:
		var x := 0.0
		for f in fans:
			if f.on and absf(r.position.z - f.z) < 5.0:
				x = -f.side * 2.0 * r.skill
		run(r, x)
		r.cmd.move.x = clampf((x - r.position.x) * 1.2, -1, 1)
		r.cmd.move = r.cmd.move.limit_length(1.0)
		jump_gaps(r)

class Movers extends Seg:
	var list: Array = []
	func build(z: float) -> float:
		var pz := z - 3.6
		for k in 4:
			var s := c.solid(Vector3(0, -0.4, pz), Vector3(5.6, 0.8, 4.6), c.candy([Color(0.3, 0.8, 0.95), Color(1.0, 0.6, 0.3), Color(0.7, 0.5, 0.95), Color(0.45, 0.9, 0.55)][k]))
			c.box_mesh(Vector3(0, 0.42, 0), Vector3(3.8, 0.05, 2.8), c.candy(Color(1, 0.97, 0.9)), s.node)
			list.append({"s": s, "z": pz, "ph": k * 1.9 + c.rng.randf(), "w": 0.8 + c.rng.randf() * 0.35})
			c.berry(Vector3(4.0 if k % 2 == 0 else -4.0, 1.0, pz))
			pz -= 6.6
		return z - 28.0

	func xat(p: Dictionary, time: float) -> float:
		return sin(time * p.w + p.ph) * 4.0

	func update(_dt: float) -> void:
		for p in list:
			p.s.center_to(Vector3(xat(p, c.t), -0.4, p.z))

	func bot(r: Runner, _dt: float) -> void:
		var next = null
		for p in list:
			if p.z < r.position.z - 3.0:
				next = p
				break
		var tx: float = xat(next, c.t + 0.45) if next else r.lane * 0.2
		var cur = null
		for p in list:
			if absf(r.position.z - p.z) < 2.9:
				cur = p
		var edge: float = (cur.z - 2.3) if cur else z0 - 4.0
		var dist := r.position.z - edge
		if not r.on_ground:
			if next:
				r.cmd.move = Vector2(clampf((tx - r.position.x) * 0.7, -1, 1), clampf((next.z - r.position.z) * 0.4, -1, 0.5))
			else:
				run(r, tx)
			return
		var stay: float = cur.s.a.x + 2.8 if cur else r.position.x
		if next == null:
			run(r, tx)
			jump_gaps(r)
		elif dist > 1.2:
			r.cmd.move = Vector2(clampf((stay - r.position.x) * 0.5, -1, 1), -0.8)
		elif absf(tx - r.position.x) < 2.4:
			r.cmd.move = Vector2(clampf((tx - r.position.x) * 0.5, -0.6, 0.6), -1)
			if dist < 0.8:
				r.cmd.jump = true
		else:
			r.cmd.move = Vector2(clampf((stay - r.position.x) * 0.5, -1, 1), 0.3 if dist < 0.8 else 0.0)

class Tiles extends Seg:
	var list: Array = []
	func build(z: float) -> float:
		var holes := {}
		for row in 9:
			for col in 5:
				if row > 0 and row < 8 and c.rng.randf() < 0.2 and not holes.has(Vector2i(col, row - 1)):
					holes[Vector2i(col, row)] = true
					continue
				var p := Vector3(-5.2 + col * 2.6, -0.3, z - 1.4 - row * 2.6)
				var colr: Color = c.theme.trim if (row + col) % 2 == 0 else c.theme.top
				var s := c.solid(p, Vector3(2.4, 0.6, 2.4), c.candy(colr), self)
				s.data = {"home": p, "time": -1.0}
				list.append(s)
				if c.rng.randf() < 0.1:
					c.berry(p + Vector3(0, 1.1, 0))
		return z - 24.0

	func stepped(_r: Runner, s) -> void:
		if s.data.time < 0.0:
			s.data.time = 0.0

	func update(dt: float) -> void:
		for s in list:
			if s.data.time < 0.0:
				continue
			s.data.time += dt
			var k: float = s.data.time
			if k < 0.8:
				s.node.position = s.data.home + Vector3(sin(k * 55.0) * 0.07 * k, -k * 0.12, 0)
			elif k < 4.0:
				s.solid = false
				s.node.position = s.data.home + Vector3(0, -(k - 0.8) * (k - 0.8) * 9.0, 0)
				s.node.visible = k < 1.5
			else:
				s.data.time = -1.0
				s.solid = true
				s.node.visible = true
				s.node.position = s.data.home

	func bot(r: Runner, _dt: float) -> void:
		var col := clampi(int(round((r.position.x + 5.2) / 2.6)), 0, 4)
		# Spalte mit Boden voraus suchen.
		var best := col
		var ok := false
		for off in [0, -1, 1, -2, 2]:
			var k: int = col + off
			if k < 0 or k > 4:
				continue
			var probe := c.support_at(Vector3(-5.2 + k * 2.6, 0.0, r.position.z - 2.6), 0.1, true)
			if not probe.is_empty():
				best = k
				ok = true
				break
		run(r, -5.2 + best * 2.6 if ok else r.position.x)
		jump_gaps(r)

class HillSlide extends Seg:
	const H := 9.0
	var barrels: Array = []
	var next := 0.0
	func build(z: float) -> float:
		var up0 := z
		var up1 := z - 26.0
		var top1 := up1 - 7.0
		var down1 := top1 - 34.0
		_ramp(up0, up1, 0.0, H, "", c.top_mat())
		c.platform(0, up1, top1, 12.0, H)
		_ramp(top1, down1, H, 0.0, "ice", Art.flat(Color(0.65, 0.88, 1.0), 0.08, 0.12))
		# Turbofelder und Hüpfer auf der Eisbahn
		for k in 3:
			var bz := top1 - 7.0 - k * 9.0
			var x := c.rng.randi_range(-1, 1) * 3.5
			var y := H * (bz - down1) / (top1 - down1)
			var pad := c.box_mesh(Vector3(x, y + 0.06, bz), Vector3(2.6, 0.08, 2.6), Art.flat(Color(1.0, 0.55, 0.1), 0.3, 1.0))
			pad.rotation.x = -atan(H / (top1 - down1))
			boosts.append(Vector3(x, y, bz))
			var bx := -x if x != 0.0 else 3.5
			var by := H * (bz - 3.0 - down1) / (top1 - down1)
			var node := Node3D.new()
			node.position = Vector3(bx, by, bz - 3.0)
			c.add_child(node)
			c.cyl(0.5, 0.8, 1.4, Vector3(0, 0.7, 0), c.candy(Color(1.0, 0.35, 0.55)), 8, node)
			c.ball_mesh(0.65, Vector3(0, 1.4, 0), c.candy(Color(1, 0.9, 0.3)), node)
			c.bumpers.append({"p": node.position, "r": 0.7, "node": node, "hit": 0.0})
			c.berry(Vector3(x, y + 0.8, bz - 4.0))
		c.platform(0, down1, down1 - 5.0, 14.0)
		return down1 - 5.0

	var boosts: Array = []

	func _ramp(a: float, b: float, ya: float, yb: float, surf: String, mat: Material) -> void:
		c.ramps.append({"x0": -6.2, "x1": 6.2, "z0": a, "z1": b, "y0": ya, "y1": yb, "surf": surf})
		var run_ := a - b
		var slope := atan((yb - ya) / run_)
		var ln := sqrt(run_ * run_ + (yb - ya) * (yb - ya))
		var mid := Vector3(0, (ya + yb) * 0.5 - 0.5 * cos(slope), (a + b) * 0.5 - 0.5 * sin(slope))
		var m := c.box_mesh(mid, Vector3(12.4, 1.0, ln), mat)
		m.rotation.x = slope
		for s in [-1.0, 1.0]:
			var rail := c.box_mesh(mid + Vector3(s * 6.6, 0.8, 0), Vector3(0.7, 1.2, ln), c.candy(c.theme.trim))
			rail.rotation.x = slope
		for k in 3:
			var pz := lerpf(a, b, (k + 0.5) / 3.0)
			var ph := lerpf(ya, yb, (k + 0.5) / 3.0) + 2.0
			c.cyl(1.0, 1.0, ph, Vector3(0, ph * 0.5 - 3.0, pz), c.candy(c.theme.side), 8)

	func update(dt: float) -> void:
		var up0 := z0 - 4.0
		var up1 := up0 - 26.0
		next -= dt
		if next <= 0.0:
			next = c.rng.randf_range(0.8, 1.4)
			var n := c.cyl(0.85, 0.85, 1.9, Vector3.ZERO, c.candy(Color(0.72, 0.4, 0.2)), 9)
			c.cyl(0.92, 0.92, 0.3, Vector3.ZERO, c.candy(c.theme.trim), 9, n)
			barrels.append({"n": n, "x": c.rng.randf_range(-5.0, 5.0), "z": up1, "r": 0.0})
		for b in barrels.duplicate():
			b.z += 9.0 * dt
			b.r += 9.0 * dt / 0.85
			var y := H * clampf((up0 - b.z) / 26.0, 0.0, 1.0)
			b.n.position = Vector3(b.x, y + 0.85, b.z)
			b.n.rotation = Vector3(b.r, 0, PI * 0.5)
			if b.z > up0 + 0.5:
				c.effects.append(["dust", b.n.position])
				b.n.queue_free()
				barrels.erase(b)

	func interact(r: Runner) -> void:
		for b in barrels:
			var p: Vector3 = b.n.position
			if absf(r.position.x - p.x) < 1.3 and absf(r.position.z - p.z) < 1.15 and r.position.y + 0.6 - p.y < 1.15 and r.position.y > p.y - 2.0:
				r.knock(Vector3(signf(r.position.x - p.x) * 4.0, 6.0, 9.0), 0.8)
		for bp in boosts:
			if absf(r.position.x - bp.x) < 1.5 and absf(r.position.z - bp.z) < 1.5 and r.on_ground and r.boost <= 0.3:
				r.boost = 1.2
				r.vel.z = minf(r.vel.z, -15.0)
				r.events.append("boost")

	func bot(r: Runner, _dt: float) -> void:
		var steer := 0.0
		for b in barrels:
			var ahead: float = r.position.z - b.z
			if ahead > 0.0 and ahead < 2.5 + r.skill * 4.0 and absf(b.x - r.position.x) < 1.8:
				var away: float = 1.0 if r.position.x >= b.x else -1.0
				if absf(b.x + away * 2.0) > 5.6:
					away = -away
				steer += away
		for bu in c.bumpers:
			var d: float = r.position.z - bu.p.z
			if d > 0.0 and d < 5.0 and absf(r.position.x - bu.p.x) < 1.5:
				steer += 1.0 if r.position.x > bu.p.x else -1.0
		if steer != 0.0:
			r.cmd.move = Vector2(clampf(steer, -1, 1), -1).normalized()
		else:
			run(r, r.lane * 0.7)

class CrownClimb extends Seg:
	const TOP := 4.8
	var bars: Array = []
	var crown: Node3D
	func build(z: float) -> float:
		c.platform(0, z, z - 12.0, 11.0)
		_bar(Vector3(0, 0, z - 7.0), 1.7)
		for s in 8:
			c.platform(0, z - 12.0 - s * 1.0, z - 13.0 - s * 1.0, 10.0, 0.3 * (s + 1))
		c.platform(0, z - 20.0, z - 30.0, 11.0, 2.4)
		_bar(Vector3(0, 2.4, z - 25.0), -2.0)
		for s in 8:
			c.platform(0, z - 30.0 - s * 1.0, z - 31.0 - s * 1.0, 8.0, 2.4 + 0.3 * (s + 1))
		c.platform(0, z - 38.0, z - 52.0, 12.0, TOP)
		crown = Node3D.new()
		crown.position = Vector3(0, TOP + 2.2, z - 46.0)
		c.add_child(crown)
		var mat := Art.shader(Art.IRIDESCENT)
		c.cyl(1.1, 0.8, 0.8, Vector3.ZERO, mat, 8, crown)
		for k in 6:
			c.cyl(0.0, 0.26, 0.75, Vector3(cos(k * TAU / 6) * 0.95, 0.72, sin(k * TAU / 6) * 0.95), mat, 5, crown)
		c.cyl(2.0, 2.6, 0.6, Vector3(0, TOP + 0.3, z - 46.0), c.candy(c.theme.trim), 10)
		for x in [-5.0, 5.0]:
			c.cyl(0.4, 0.5, 4.0, Vector3(x, TOP + 2.0, z - 50.0), c.candy(c.theme.side))
			c.ball_mesh(0.6, Vector3(x, TOP + 4.4, z - 50.0), Art.flat(Color(1, 0.8, 0.2), 0.3, 1.4))
		return z - 52.0

	func _bar(p: Vector3, w: float) -> void:
		var piv := Node3D.new()
		piv.position = p + Vector3(0, 0.45, 0)
		c.add_child(piv)
		c.box_mesh(Vector3.ZERO, Vector3(9.6, 0.42, 0.42), c.candy(Color(1.0, 0.4, 0.4)), piv)
		c.cyl(0.4, 0.5, 1.2, p + Vector3(0, 0.6, 0), c.candy(c.theme.side))
		bars.append({"p": p, "n": piv, "a": 0.0, "w": w})

	func update(dt: float) -> void:
		for b in bars:
			b.a += b.w * dt
			b.n.rotation.y = -b.a
		crown.rotation.y += dt * 1.6
		crown.position.y = TOP + 2.2 + sin(c.t * 2.0) * 0.25

	func interact(r: Runner) -> void:
		for b in bars:
			Segments.bar_hit(r, b.p, b.a, 4.9, b.w)

	func bot(r: Runner, _dt: float) -> void:
		run(r, (2.2 if r.lane > 0 else -2.2) if r.position.z > z1 + 14.0 else 0.0)
		for b in bars:
			if absf(r.position.y - b.p.y) < 0.3:
				Segments.bar_jump(self, r, b.p, b.a, 4.9, b.w)
