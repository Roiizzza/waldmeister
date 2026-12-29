# Parcours = Kette von Abschnitten. Eigene Kollision (Kisten, Rampen, Drehscheiben),
# damit später ein Server dieselbe Simulation rechnen kann. Laufrichtung ist -Z.
class_name Course
extends Node3D

const WATER_Y := -2.0
const BUCKET := 8.0
const THEMES := [
	{"top": Color(0.45, 0.78, 0.24), "side": Color(0.62, 0.42, 0.28), "trim": Color(1.0, 0.45, 0.55)},
	{"top": Color(0.98, 0.72, 0.3), "side": Color(0.36, 0.45, 0.72), "trim": Color(0.3, 0.85, 0.8)},
	{"top": Color(0.62, 0.82, 0.98), "side": Color(0.55, 0.38, 0.7), "trim": Color(1.0, 0.82, 0.25)},
	{"top": Color(0.98, 0.5, 0.45), "side": Color(0.3, 0.24, 0.45), "trim": Color(1.0, 0.8, 0.2)}]

var title := ""
var hint := ""
var quota := 1
var length := 100.0
var goal_y := 0.0
var time_limit := 150.0
var theme: Dictionary = THEMES[0]
var t := 0.0
var rng := RandomNumberGenerator.new()
var segs: Array = []
var buckets := {}
var discs: Array = []
var ramps: Array = []
var bumpers: Array = []
var berries: Array = []
var effects: Array = []

class Solid:
	var a: Vector3
	var b: Vector3
	var solid := true
	var node: Node3D
	var carry := Vector3.ZERO
	var surf := ""
	var belt := Vector3.ZERO
	var owner = null
	var data := {}
	func center_to(c: Vector3) -> void:
		var old := (a + b) * 0.5
		var d := c - old
		a += d
		b += d
		carry = d
		if node:
			node.position += d

func _key(z: float) -> int:
	return int(floor(z / BUCKET))

func solid(center: Vector3, size: Vector3, mat: Material = null, owner = null) -> Solid:
	var s := Solid.new()
	s.a = center - size * 0.5
	s.b = center + size * 0.5
	s.owner = owner
	if mat:
		s.node = box_mesh(center, size, mat)
		s.node.set_meta("dyn", true)
	for k in range(_key(s.a.z - 1.0), _key(s.b.z + 1.0) + 1):
		if not buckets.has(k):
			buckets[k] = []
		buckets[k].append(s)
	return s

# ---------- Darstellung ----------
func mesh(m: Mesh, pos: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = 150.0
	(parent if parent else self).add_child(mi)
	return mi

func box_mesh(center: Vector3, size: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(m, center, mat, parent)

func cyl(r_top: float, r_bottom: float, h: float, pos: Vector3, mat: Material, seg := 10, parent: Node = null) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return mesh(m, pos, mat, parent)

func ball_mesh(r: float, pos: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var l := LowPoly.new()
	l.ball(Vector3.ZERO, r, Color.WHITE, 0, Vector3.ONE, 10)
	return mesh(l.mesh(false), pos, mat, parent)

func candy(c: Color) -> Material:
	return Art.flat(c, 0.45)

func top_mat() -> Material:
	return Art.pbr("top%s" % theme.top.to_html(), theme.top.darkened(0.14), theme.top.lightened(0.08), 0.02, 0.9, 2.0, 0.16)

# Insel / Laufsteg: Oberseite bei "top", reicht bis unter das Wasser.
func platform(x: float, z0: float, z1: float, width: float, top := 0.0, surf := "") -> Solid:
	var h := top - WATER_Y + 1.5
	var d := z0 - z1
	var s := solid(Vector3(x, top - h * 0.5, (z0 + z1) * 0.5), Vector3(width, h, d))
	s.surf = surf
	box_mesh(Vector3(x, top - 0.4 - (h - 0.4) * 0.5, (z0 + z1) * 0.5), Vector3(width - 0.4, h - 0.4, d - 0.2), candy(theme.side))
	box_mesh(Vector3(x, top - 0.2, (z0 + z1) * 0.5), Vector3(width, 0.4, d), top_mat())
	for k in [-1.0, 1.0]:
		box_mesh(Vector3(x + k * (width * 0.5 - 0.12), top - 0.03, (z0 + z1) * 0.5), Vector3(0.3, 0.14, d), candy(theme.trim))
	return s

func berry(p: Vector3) -> void:
	var l := LowPoly.new()
	l.lathe(Vector3.ZERO, [[-0.32, 0.001], [-0.05, 0.26], [0.18, 0.2], [0.3, 0.001]], 6, Color.WHITE, 0)
	var n := mesh(l.mesh(false), p, Art.flat(Color(1.0, 0.78, 0.1), 0.25, 1.1))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("dyn", true)
	berries.append({"node": n, "p": p, "taken": false})

# Kamera nicht hinter Wänden: wie weit (0..1) ist die Sicht von "from" nach "to" frei?
func view_free(from: Vector3, to: Vector3) -> float:
	var best_k := 1.0
	for key in range(_key(minf(from.z, to.z)), _key(maxf(from.z, to.z)) + 1):
		for s in buckets.get(key, []):
			if not s.solid or s.b.y - s.a.y < 0.3:
				continue
			var hit = AABB(s.a, s.b - s.a).intersects_segment(from, to)
			if hit != null:
				best_k = minf(best_k, from.distance_to(hit) / from.distance_to(to))
	return best_k

# ---------- Kollision ----------
func collide_walls(r: Runner) -> void:
	var p := r.position
	for s in buckets.get(_key(p.z), []):
		if not s.solid or p.y >= s.b.y - 0.4 or p.y + 1.3 <= s.a.y:
			continue
		var d := Vector2(p.x - clampf(p.x, s.a.x, s.b.x), p.z - clampf(p.z, s.a.z, s.b.z))
		var l := d.length()
		if l >= Runner.RADIUS:
			continue
		var nrm: Vector2
		if l > 0.0001:
			nrm = d / l
			p.x += nrm.x * (Runner.RADIUS - l)
			p.z += nrm.y * (Runner.RADIUS - l)
		else:
			nrm = Vector2(0, 1)
			p.z = s.b.z + Runner.RADIUS
		var into := Vector2(r.vel.x, r.vel.z).dot(nrm)
		if into < 0.0:
			r.vel.x -= nrm.x * into
			r.vel.z -= nrm.y * into
		r.position = p
		if s.owner:
			s.owner.touched(r, s)
		p = r.position
	for bu in bumpers:
		var d := Vector2(p.x - bu.p.x, p.z - bu.p.z)
		var l := d.length()
		var reach: float = bu.r + Runner.RADIUS
		if l < reach and l > 0.001 and p.y < bu.p.y + 2.0 and p.y > bu.p.y - 0.5:
			var nrm := d / l
			p.x = bu.p.x + nrm.x * reach
			p.z = bu.p.z + nrm.y * reach
			r.vel = Vector3(nrm.x * 13.0, 6.0, nrm.y * 13.0)
			r.on_ground = false
			r.support = {}
			r.squash_v = -5.0
			bu.hit = 0.25
			r.events.append("boing")
	# Geländer an Rampen
	for s in ramps:
		if p.z <= s.z0 and p.z >= s.z1 and p.y > -1.0:
			p.x = clampf(p.x, -5.9, 5.9)
	r.position = p

func support_at(p: Vector3, prev_y: float, grounded: bool) -> Dictionary:
	var g := -100.0
	var out := {}
	var best: Solid = null
	var m := Runner.RADIUS * 0.55
	var step_up := 0.42 if grounded else 0.3
	for s in buckets.get(_key(p.z), []):
		if s.solid and p.x > s.a.x - m and p.x < s.b.x + m and p.z > s.a.z - m and p.z < s.b.z + m:
			if s.b.y <= prev_y + step_up and s.b.y > g:
				g = s.b.y
				best = s
	if best:
		out = {"y": g, "solid": best, "surf": best.surf}
		var c := best.carry + best.belt * (1.0 / 60.0)
		if c != Vector3.ZERO:
			out["carry"] = c
	for d in discs:
		var q := Vector2(p.x - d.c.x, p.z - d.c.z)
		if q.length() < d.r + m and d.c.y <= prev_y + step_up and d.c.y > g:
			g = d.c.y
			var rot := q.rotated(d.w / 60.0)
			out = {"y": g, "surf": "", "carry": Vector3(rot.x - q.x, 0, rot.y - q.y), "turn": -d.w / 60.0}
	for s in ramps:
		if p.x >= s.x0 and p.x <= s.x1 and p.z <= s.z0 and p.z >= s.z1:
			var y: float = lerp(s.y0, s.y1, (s.z0 - p.z) / (s.z0 - s.z1))
			if y <= prev_y + 0.7 and y >= g:
				g = y
				out = {"y": g, "surf": s.surf, "slope": (s.y1 - s.y0) / (s.z0 - s.z1)}
	return out

# Wirkung des Untergrunds, solange man darauf steht.
func stand(r: Runner, s: Dictionary, dt: float) -> void:
	if s.has("slope"):
		if s.surf == "ice":
			# Bergab beschleunigt man kräftig.
			r.vel.z += s.slope * 34.0 * dt
			r.vel.z = clampf(r.vel.z, -19.0, 19.0)
	if not s.has("solid"):
		return
	var so: Solid = s.solid
	if so.surf == "bounce":
		r.launch(16.5)
		so.data.hit = 0.25
	elif so.surf == "boost":
		if r.boost <= 0.2:
			r.events.append("boost")
		r.boost = 1.1
		r.vel.z = minf(r.vel.z, -12.0)
	if so.owner:
		so.owner.stepped(r, so)

# ---------- Ablauf ----------
func update(dt: float) -> void:
	t += dt
	for seg in segs:
		seg.update(dt)
	for bu in bumpers:
		bu.hit = maxf(0.0, bu.hit - dt)
		bu.node.scale = Vector3.ONE * (1.0 + bu.hit * 1.2)
	for b in berries:
		if not b.taken:
			b.node.rotation.y = t * 3.0 + b.p.z
			b.node.position.y = b.p.y + sin(t * 3.0 + b.p.x) * 0.15

func seg_at(z: float):
	for seg in segs:
		if z <= seg.z0 and z > seg.z1:
			return seg
	return null

func interact(r: Runner) -> void:
	var seg = seg_at(r.position.z)
	if seg:
		seg.interact(r)
		# Jeder Abschnitt beginnt mit einem Rettungspunkt.
		if r.on_ground and seg.z0 - 1.0 < r.checkpoint.z and r.position.y > -0.3 and r.position.z < seg.z0 - 1.0:
			r.checkpoint = Vector3(0, seg.cp_y, seg.z0 - 1.8)
			if r.is_player and seg.index > 0:
				r.events.append("check")
	if r.is_player:
		for b in berries:
			if not b.taken and b.p.distance_squared_to(r.position + Vector3(0, 0.7, 0)) < 1.6:
				b.taken = true
				b.node.visible = false
				effects.append(["berry", b.p])

func bot(r: Runner, dt: float) -> void:
	var seg = seg_at(r.position.z)
	if seg:
		seg.bot(r, dt)
	else:
		r.cmd.move = Vector2(0, -1)
	r.cmd.hold = true

# Springen, wenn direkt voraus kein Boden ist.
func gap_ahead(r: Runner, dist := 0.7) -> bool:
	if not r.on_ground:
		return false
	var fwd := Vector3(r.cmd.move.x, 0, r.cmd.move.y).normalized() * dist
	var s := support_at(r.position + fwd, r.position.y, true)
	return s.get("y", -100.0) < r.position.y - 1.0

func start_position(i: int) -> Vector3:
	return Vector3(-5.4 + (i % 5) * 2.7 + (i / 5 % 2) * 0.6, 0.0, 1.0 + (i / 5) * 1.6)

func progress(r: Runner) -> float:
	return -r.position.z

func has_finished(r: Runner) -> bool:
	return r.position.z < -length and r.position.y > goal_y - 0.6 and r.drown <= 0.0

func finish_arch(y: float) -> void:
	var z := -length
	for s in [-1.0, 1.0]:
		cyl(0.45, 0.6, 5.0, Vector3(s * 6.2, y + 2.5, z), candy(theme.trim))
		ball_mesh(0.7, Vector3(s * 6.2, y + 5.4, z), Art.flat(Color(1, 0.8, 0.15), 0.3, 1.2))
	for i in 20:
		for j in 2:
			var c := Color(0.97, 0.95, 0.9) if (i + j) % 2 == 0 else Color(0.16, 0.1, 0.22)
			box_mesh(Vector3(-5.7 + i * 0.6, y + 3.8 + j * 0.55, z), Vector3(0.6, 0.55, 0.2), candy(c))

# ---------- Zusammenbau ----------
static func create(i: int, seed_: int) -> Course:
	var c := Course.new()
	c.rng.seed = seed_
	c.theme = THEMES[i]
	return c

func build(i: int) -> void:
	var plan: Array
	match i:
		0:
			title = "Wiesenhatz"
			hint = "Papiertüren, Drehbalken und Trampoline. Sammle Goldbeeren!"
			quota = 14
			plan = [Segments.Doors, Segments.Sweepers, Segments.Bounce, Segments.Bumpers, Segments.Hammers, Segments.Tiles]
		1:
			title = "Mühlenwerk"
			hint = "Alles dreht und schiebt sich. Bleib in Bewegung!"
			quota = 9
			plan = [Segments.Belts, Segments.Discs, Segments.Pistons, Segments.Wind, Segments.Movers, Segments.Sweepers]
		2:
			title = "Himmelsrutsche"
			hint = "Fässer rauf, Eisbahn runter. Turbofelder nutzen!"
			quota = 5
			plan = [Segments.Tiles, Segments.HillSlide, Segments.Movers, Segments.Bounce, Segments.HillSlide, Segments.Bumpers]
		_:
			title = "Kronensturm"
			hint = "Das Finale: Wer zuerst die Krone packt, gewinnt."
			quota = 1
			time_limit = 220.0
			plan = [Segments.Discs, Segments.Hammers, Segments.Pistons, Segments.HillSlide, Segments.Bounce, Segments.Wind, Segments.CrownClimb]
	platform(0, 9, -4, 16.0)
	var z := -4.0
	for k in plan.size():
		var seg = plan[k].new()
		seg.c = self
		seg.index = k
		seg.z0 = z
		# Rastinsel mit Rettungspunkt
		platform(0, z, z - 4.0, 14.0)
		seg.z1 = seg.build(z - 4.0)
		segs.append(seg)
		z = seg.z1
	if i == 3:
		length = -z - 7.0
		goal_y = Segments.CrownClimb.TOP
	else:
		platform(0, z, z - 16.0, 16.0)
		length = -z + 5.0
		finish_arch(0.0)
	Art.merge_static(self)
