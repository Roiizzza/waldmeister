class_name Courses
extends RefCounted

const COUNT := 5

static func create(i: int) -> Course:
	var c: Course = [Doors, Stones, Pendulums, Hill, Crown][i].new()
	return c

# ---------- 1: Türensturm ----------
class Doors extends Course:
	var rows: Array = []
	const ROW_Z := [-12.0, -21.0, -30.0, -39.0, -48.0]
	func build() -> void:
		title = "Türensturm"
		hint = "Nur manche Türen sind aus Papier. Renn durch!"
		quota = 9
		length = 55.0
		platform(0, 6, -62, 15.0)
		for z in ROW_Z:
			var row := []
			var paper := [0, 1, 2, 3, 4]
			while paper.size() > 2:
				paper.remove_at(rng.randi() % paper.size())
			for i in 5:
				var x := -5.6 + i * 2.8
				var b := add_box(Vector3(x, 1.5, z), Vector3(2.45, 3.0, 0.25), Art.wood())
				b.paper = i in paper
				b.x = x
				b.z = z
				b.shake = 0.0
				for k in [-1.0, 1.0]:
					var deco := MeshInstance3D.new()
					var m := BoxMesh.new()
					m.size = Vector3(2.3, 0.18, 0.3)
					deco.mesh = m
					deco.material_override = Art.flat(Color(0.9, 0.62, 0.2), 0.4)
					deco.position = Vector3(0, k * 0.8, 0)
					b.node.add_child(deco)
				row.append(b)
			for i in 6:
				add_box(Vector3(-7.0 + i * 2.8, 1.7, z), Vector3(0.35, 3.4, 0.6), Art.stone())
			mesh_box(Vector3(0, 3.55, z), Vector3(14.4, 0.4, 0.7), Art.roof())
			rows.append(row)
		finish_arch()

	func touched(r: Runner, b: Dictionary) -> void:
		if not b.has("paper"):
			return
		if b.paper:
			b.solid = false
			b.node.visible = false
			effects.append(["break", Vector3(b.x, 1.4, b.z)])
		else:
			if b.shake <= 0.0:
				b.shake = 0.3
				effects.append(["thud", Vector3(b.x, 1.0, b.z)])
			if not r.is_player:
				r.brain.get_or_add("bad", {})[b] = true
				r.brain.erase("door")
				r.brain.back = 0.35

	func update(dt: float) -> void:
		for row in rows:
			for b in row:
				if b.shake > 0.0:
					b.shake -= dt
					b.node.position.x = b.x + sin(b.shake * 80.0) * b.shake * 0.25

	func bot(r: Runner, dt: float) -> void:
		var row_i := -1
		for i in ROW_Z.size():
			if r.position.z > ROW_Z[i] - 0.5:
				row_i = i
				break
		if row_i < 0:
			r.cmd.move = Vector2(-r.position.x * 0.2, -1).normalized()
			return
		if r.brain.get("back", 0.0) > 0.0:
			r.brain.back -= dt
			r.cmd.move = Vector2(0, 1)
			return
		var row: Array = rows[row_i]
		var door = r.brain.get("door")
		var open := row.filter(func(b): return not b.solid)
		if door == null or not door in row or (not open.is_empty() and door.solid and rng.randf() < dt * 3.0 * r.skill):
			var bad: Dictionary = r.brain.get("bad", {})
			var choice: Array = open if not open.is_empty() else row.filter(func(b): return not bad.has(b))
			choice.sort_custom(func(a, b): return absf(a.x - r.position.x) < absf(b.x - r.position.x))
			door = choice[0] if (not open.is_empty() or rng.randf() < 0.5) else choice[rng.randi() % choice.size()]
			r.brain.door = door
		var dx: float = door.x - r.position.x
		var near: bool = r.position.z - door.z < 1.6
		if near and absf(dx) > 0.7:
			r.cmd.move = Vector2(signf(dx), 0.35)
		else:
			r.cmd.move = Vector2(clampf(dx * 0.9, -1, 1), -1).normalized()

# ---------- 2: Wackelsteine ----------
class Stones extends Course:
	const ROWS := 10
	const COLS := [-4.5, -1.5, 1.5, 4.5]
	var stones: Array = []
	var safe: Array = []
	func row_z(i: int) -> float:
		return -6.0 - i * 2.6 - (2.6 if i >= 5 else 0.0)
	func build() -> void:
		title = "Wackelsteine"
		hint = "Falsche Steine versinken. Merk dir den Weg!"
		quota = 7
		platform(0, 6, -4, 13.0)
		platform(0, row_z(4) - 1.7, row_z(5) + 1.7, 13.0)
		var last := row_z(ROWS - 1) - 1.7
		platform(0, last, last - 12, 13.0)
		length = -last + 5.0
		time_limit = 90.0
		checkpoints = [Vector3(0, 0, (row_z(4) + row_z(5)) * 0.5)]
		var col := 1 + rng.randi() % 2
		for i in ROWS:
			col = clampi(col + rng.randi_range(-1, 1), 0, 3)
			safe.append(col)
			var row := []
			for c in 4:
				var b := add_box(Vector3(COLS[c], -1.3, row_z(i)), Vector3(1.9, 2.6, 1.9), Art.moss())
				b.fake = c != col and rng.randf() < 0.7
				b.timer = -1.0
				b.home = b.node.position
				b.c = c
				row.append(b)
			stones.append(row)
		finish_arch()

	func stepped(_r: Runner, b: Dictionary) -> void:
		if b.has("fake") and b.fake and b.timer < 0.0:
			b.timer = 0.0
			effects.append(["thud", b.home])

	func update(dt: float) -> void:
		for row in stones:
			for b in row:
				if b.timer < 0.0:
					continue
				b.timer += dt
				var off := Vector3.ZERO
				if b.timer < 0.35:
					off.x = sin(b.timer * 60.0) * 0.07
				elif b.timer < 3.2:
					off.y = -minf(2.2, (b.timer - 0.35) * 7.0)
					b.solid = b.timer < 0.45
				else:
					b.timer = -1.0
					b.solid = true
				b.node.position = b.home + off

	func bot(r: Runner, dt: float) -> void:
		var p := r.position
		if not r.on_ground:
			if r.brain.has("air"):
				r.cmd.move = r.brain.air
			return
		var next := -1
		for i in ROWS:
			if row_z(i) < p.z - 1.2:
				next = i
				break
		var target: Vector3
		if next < 0:
			target = Vector3(clampf(p.x, -3, 3), 0, -length - 3.0)
		else:
			if r.brain.get("row", -1) != next:
				r.brain.row = next
				r.brain.wait = rng.randf_range(0.05, 0.55) * (1.6 - r.skill)
				var c: int = safe[next]
				if rng.randf() > 0.35 + r.skill * 0.4:
					c = clampi(c + rng.randi_range(-1, 1), 0, 3)
				r.brain.col = c
			target = Vector3(COLS[r.brain.col], 0, row_z(next))
		var d := Vector2(target.x - p.x, target.z - p.z)
		# Liegt vor uns eine lange Plattform, erst bis zur Kante laufen.
		var edge_z := 100.0
		for b in boxes:
			if b.solid and p.x > b.a.x and p.x < b.b.x and p.z <= b.b.z and p.z >= b.a.z:
				edge_z = b.a.z
		if d.length() > 4.6:
			r.cmd.move = d.normalized()
			if p.z - edge_z < 0.5:
				_hop(r, d.limit_length(4.4))
			return
		r.brain.wait = r.brain.get("wait", 0.0) - dt
		if r.brain.wait > 0.0:
			r.cmd.move = Vector2.ZERO
			return
		_hop(r, d)

	func _hop(r: Runner, d: Vector2) -> void:
		var v := d / (2.0 * Runner.JUMP / Runner.GRAVITY)
		var speed := Runner.SPEED
		v = v.limit_length(speed)
		r.vel.x = v.x
		r.vel.z = v.y
		r.brain.air = v / speed
		r.cmd.move = r.brain.air
		r.cmd.jump = true

# ---------- 3: Pendelbrücke ----------
class Pendulums extends Course:
	const Z := [-10.0, -16.0, -25.0, -31.0, -42.0, -48.0]
	const GAPS := [[-19.5, -21.6], [-35.5, -37.6]]
	const L := 6.0
	const PIVOT := 7.1
	var pends: Array = []
	func build() -> void:
		title = "Pendelbrücke"
		hint = "Timing zählt. Spring über die Lücken!"
		quota = 5
		length = 57.0
		platform(0, 6, -4, 13.0)
		var z := -4.0
		for g in GAPS:
			platform(0, z, g[0], 4.2, 0.0, Art.wood())
			checkpoints.append(Vector3(0, 0, g[1] - 0.9))
			z = g[1]
		platform(0, z, -54, 4.2, 0.0, Art.wood())
		platform(0, -54, -66, 13.0)
		for i in Z.size():
			var pivot := Node3D.new()
			pivot.position = Vector3(0, PIVOT, Z[i])
			add_child(pivot)
			var ball := SphereMesh.new()
			ball.radius = 0.9
			ball.height = 1.8
			var bm := mesh(ball, Vector3.ZERO, Art.flat(Color(0.85, 0.2, 0.25), 0.3))
			bm.reparent(pivot, false)
			bm.position.y = -L
			var rope := mesh_box(Vector3.ZERO, Vector3(0.14, L, 0.14), Art.wood())
			rope.reparent(pivot, false)
			rope.position.y = -L * 0.5
			for s in [-1.0, 1.0]:
				mesh_box(Vector3(s * 6.4, 2.6, Z[i]), Vector3(0.6, 11.0, 0.6), Art.stone())
			mesh_box(Vector3(0, PIVOT + 0.3, Z[i]), Vector3(13.4, 0.5, 0.5), Art.wood())
			pends.append({"node": pivot, "z": Z[i], "w": 1.6 + rng.randf() * 0.5, "ph": rng.randf() * TAU})
		finish_arch()

	func angle(p: Dictionary, time: float) -> float:
		return sin(time * p.w + p.ph) * 1.0

	func update(dt: float) -> void:
		t += dt
		for p in pends:
			p.node.rotation.z = angle(p, t)

	func interact(r: Runner) -> void:
		for p in pends:
			if absf(r.position.z - p.z) > 1.3:
				continue
			var a := angle(p, t)
			var ball := Vector3(sin(a) * L, PIVOT - cos(a) * L, p.z)
			if ball.distance_to(r.position + Vector3(0, 0.8, 0)) < 1.25:
				var dir := signf(cos(t * p.w + p.ph))
				r.knock(Vector3(dir * 9.0, 5.0, 0.5))

	func bot(r: Runner, dt: float) -> void:
		var z := r.position.z
		r.cmd.move = Vector2(clampf(-r.position.x * 0.8, -1, 1), -1).normalized()
		if gap_ahead(r):
			r.cmd.jump = true
		for p in pends:
			var d: float = z - p.z
			if d > 1.6 and d < 2.4 and r.on_ground:
				var free := true
				for k in 7:
					if absf(sin(angle(p, t + 0.12 + k * 0.09)) * L) < 1.9:
						free = false
				if not free and r.brain.get("rush", 0.0) <= 0.0:
					r.cmd.move = Vector2.ZERO
					# Ungeduldige Bots laufen manchmal trotzdem los.
					if rng.randf() < dt * (1.0 - r.skill):
						r.brain.rush = 1.0
		r.brain.rush = r.brain.get("rush", 0.0) - dt

# ---------- 4: Kullerhang ----------
class Hill extends Course:
	const TOP := 9.0
	var balls: Array = []
	var next := 0.0
	func build() -> void:
		title = "Kullerhang"
		hint = "Bergauf! Weich aus oder spring über die Fässer."
		quota = 3
		length = 53.0
		goal_y = TOP
		half_width = 6.2
		platform(0, 6, -4, 13.0)
		ramps.append({"x0": -6.5, "x1": 6.5, "z0": -4.0, "z1": -46.0, "y0": 0.0, "y1": TOP})
		var slope := atan(TOP / 42.0)
		var len_ := sqrt(42.0 * 42.0 + TOP * TOP)
		var m := mesh_box(Vector3(0, TOP * 0.5 - 0.5 * cos(slope), -25.0 - 0.5 * sin(slope)), Vector3(13.0, 1.0, len_), Art.sand())
		m.rotation.x = slope
		for s in [-1.0, 1.0]:
			var w := mesh_box(Vector3(s * 6.8, TOP * 0.5 + 0.2, -25.0), Vector3(0.6, 1.4, len_), Art.stone())
			w.rotation.x = slope
		platform(0, -46, -62, 13.0, TOP)
		for k in 4:
			var pz := -13.0 - k * 9.0
			var ph := TOP * (-4.0 - pz) / 42.0 + 3.0
			for s in [-5.0, 5.0]:
				mesh_box(Vector3(s, ph * 0.5 - 4.0, pz), Vector3(1.4, ph, 1.4), Art.stone())
		finish_arch(TOP)

	func update(dt: float) -> void:
		t += dt
		next -= dt
		if next <= 0.0:
			next = rng.randf_range(0.65, 1.1)
			var barrel := CylinderMesh.new()
			barrel.top_radius = 0.85
			barrel.bottom_radius = 0.85
			barrel.height = 1.8
			barrel.radial_segments = 16
			var mi := mesh(barrel, Vector3.ZERO, Art.wood())
			mi.rotation.z = PI * 0.5
			var band := CylinderMesh.new()
			band.top_radius = 0.89
			band.bottom_radius = 0.89
			band.height = 0.22
			var bm := mesh(band, Vector3.ZERO, Art.flat(Color(0.3, 0.3, 0.38), 0.35))
			bm.reparent(mi, false)
			bm.position = Vector3.ZERO
			balls.append({"node": mi, "x": rng.randf_range(-5.4, 5.4), "z": -46.0, "roll": 0.0})
		for b in balls.duplicate():
			b.z += 9.0 * dt
			b.roll += 9.0 * dt / 0.85
			var y := TOP * clampf((-4.0 - b.z) / 42.0, 0.0, 1.0)
			b.node.position = Vector3(b.x, y + 0.85, b.z)
			b.node.rotation = Vector3(b.roll, 0, PI * 0.5)
			if b.z > -3.0:
				effects.append(["dust", b.node.position])
				b.node.queue_free()
				balls.erase(b)

	func interact(r: Runner) -> void:
		for b in balls:
			var p: Vector3 = b.node.position
			if absf(r.position.x - p.x) < 1.2 and absf(r.position.z - p.z) < 1.1 and r.position.y + 0.8 - p.y < 1.25:
				r.knock(Vector3(signf(r.position.x - p.x) * 3.0, 4.0, 7.0), 0.8)

	func bot(r: Runner, _dt: float) -> void:
		var x := r.position.x
		var steer := 0.0
		for b in balls:
			var ahead: float = r.position.z - b.z
			if ahead > 0.0 and ahead < 3.0 + r.skill * 4.0 and absf(b.x - x) < 1.7:
				var away: float = signf(x - b.x) if absf(x - b.x) > 0.05 else 1.0
				if absf(b.x + away * 1.9) > 6.0:
					away = -away
				steer += away
				if ahead < 2.3 and r.on_ground and rng.randf() < r.skill * 0.15:
					r.cmd.jump = true
		r.cmd.move = Vector2(clampf(steer, -1, 1), -1).normalized()

# ---------- 5: Finale ----------
class Crown extends Course:
	const CENTERS := [-10.0, -21.5, -33.0]
	var bars: Array = []
	func build() -> void:
		title = "Sturm auf die Krone"
		hint = "Spring über die Drehbalken und schnapp dir die Krone!"
		quota = 1
		time_limit = 120.0
		half_width = 5.0
		platform(0, 5, -3.5, 10.0)
		for i in CENTERS.size():
			var z: float = CENTERS[i]
			platform(0, z + 4.7, z - 4.7, 9.4)
			checkpoints.append(Vector3(0, 0, z + 3.9))
			var pivot := Node3D.new()
			pivot.position = Vector3(0, 0.55, z)
			add_child(pivot)
			var arm := mesh_box(Vector3.ZERO, Vector3(9.6, 0.35, 0.35), Art.flat(Color(0.9, 0.25, 0.2) if i % 2 == 0 else Color(0.15, 0.6, 0.75), 0.35))
			arm.reparent(pivot, false)
			var post := mesh_box(Vector3(0, 0.6, z), Vector3(0.7, 1.2, 0.7), Art.wood())
			post.name = "post"
			add_box(Vector3(0, 0.6, z), Vector3(0.7, 1.2, 0.7), null, false)
			bars.append({"node": pivot, "z": z, "w": (1.5 + i * 0.35) * (1.0 if i % 2 == 0 else -1.0), "a": rng.randf() * TAU})
		var z0 := -39.0
		for s in 8:
			platform(0, z0 - s * 0.9, z0 - (s + 1) * 0.9, 8.0, 0.3 * (s + 1), Art.wood())
		platform(0, -46.2, -56.0, 10.0, 2.4)
		length = 49.0
		goal_y = 2.4
		var cm := CylinderMesh.new()
		cm.top_radius = 0.75
		cm.bottom_radius = 0.55
		cm.height = 0.55
		cm.radial_segments = 20
		cm.cap_top = false
		var crown := mesh(cm, Vector3(0, 4.6, -50.0), Art.shader(Art.IRIDESCENT))
		for k in 6:
			var tip := CylinderMesh.new()
			tip.top_radius = 0.0
			tip.bottom_radius = 0.18
			tip.height = 0.5
			var tm := mesh(tip, Vector3.ZERO, Art.shader(Art.IRIDESCENT))
			tm.reparent(crown, false)
			tm.position = Vector3(cos(k * TAU / 6) * 0.7, 0.5, sin(k * TAU / 6) * 0.7)
		crown.name = "crown"
		finish_arch(2.4, 8.0)

	func update(dt: float) -> void:
		t += dt
		for b in bars:
			b.a += b.w * dt
			b.node.rotation.y = -b.a
		get_node("crown").rotation.y = t

	func interact(r: Runner) -> void:
		if r.position.y > 0.75 or r.position.y < -0.2:
			return
		for b in bars:
			var p := Vector2(r.position.x, r.position.z - b.z)
			var dir := Vector2(cos(b.a), sin(b.a))
			var along := p.dot(dir)
			if absf(along) < 4.8 and absf(p.cross(dir)) < 0.5:
				var tangent := Vector2(-dir.y, dir.x) * signf(b.w * along)
				r.knock(Vector3(tangent.x * 8.0, 5.0, tangent.y * 8.0), 0.65)

	func bot(r: Runner, _dt: float) -> void:
		r.cmd.move = Vector2(clampf((signf(r.position.x + 0.01) * 2.4 - r.position.x) * 0.6, -1, 1), -1).normalized()
		if gap_ahead(r):
			r.cmd.jump = true
		for b in bars:
			var p := Vector2(r.position.x, r.position.z - b.z)
			if p.length() > 5.6 or not r.on_ground:
				continue
			# Kommt der Balken in Kürze hier vorbei?
			var soon: Vector2 = p + Vector2(r.vel.x, r.vel.z) * 0.2
			var a: float = b.a + b.w * 0.2
			var dir := Vector2(cos(a), sin(a))
			if absf(soon.cross(dir)) < 0.75:
				if not r.brain.has("miss") or r.brain.miss < t:
					if rng.randf() < 0.55 + r.skill * 0.4:
						r.cmd.jump = true
					else:
						r.brain.miss = t + 0.8
