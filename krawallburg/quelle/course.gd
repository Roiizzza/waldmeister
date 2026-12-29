# Basis aller Parcours: eigene, einfache Kollision (Kisten + Rampen), damit später
# ein Server dieselbe Simulation rechnen kann. Laufrichtung ist -Z.
class_name Course
extends Node3D

const WATER_Y := -1.4

var title := ""
var hint := ""
var quota := 1
var length := 50.0       # Ziel liegt bei z = -length
var goal_y := 0.0
var half_width := 7.0
var time_limit := 75.0
var t := 0.0
var rng := RandomNumberGenerator.new()
var boxes: Array = []    # {a: Vector3, b: Vector3, solid: bool, node, ...}
var ramps: Array = []    # {x0, x1, z0, z1, y0, y1}; z0 > z1
var checkpoints: Array = []
var effects: Array = []  # [name, position] für Partikel und Ton

func build() -> void:
	pass

func update(_dt: float) -> void:
	pass

func interact(_r: Runner) -> void:
	pass

func bot(r: Runner, _dt: float) -> void:
	r.cmd.move = Vector2(0, -1)

func start_position(i: int) -> Vector3:
	return Vector3(-4.5 + (i % 6) * 1.8, 0.0, 0.5 + (i / 6) * 1.6)

func progress(r: Runner) -> float:
	return -r.position.z

func has_finished(r: Runner) -> bool:
	return r.position.z < -length and r.on_ground and r.position.y > goal_y - 0.5

func add_box(center: Vector3, size: Vector3, mat: Material, visible_ := true) -> Dictionary:
	var b := {"a": center - size * 0.5, "b": center + size * 0.5, "solid": true, "node": null}
	if visible_:
		b.node = mesh_box(center, size, mat)
	boxes.append(b)
	return b

func mesh_box(center: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = center
	add_child(mi)
	return mi

func mesh(m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

# Plattform, deren Oberseite auf "top" liegt und bis unter das Wasser reicht.
func platform(x: float, z_near: float, z_far: float, width: float, top := 0.0, mat: Material = null) -> Dictionary:
	var h := top + 4.0
	var b := add_box(Vector3(x, top - h * 0.5, (z_near + z_far) * 0.5), Vector3(width, h, z_near - z_far), Art.stone())
	mesh_box(Vector3(x, top + 0.011, (z_near + z_far) * 0.5), Vector3(width - 0.3, 0.02, z_near - z_far - 0.3), mat if mat else Art.sand())
	return b

func collide_walls(r: Runner) -> void:
	var p := r.position
	for b in boxes:
		if not b.solid:
			continue
		if p.y >= b.b.y - 0.35 or p.y + 1.6 <= b.a.y:
			continue
		var cx := clampf(p.x, b.a.x, b.b.x)
		var cz := clampf(p.z, b.a.z, b.b.z)
		var d := Vector2(p.x - cx, p.z - cz)
		var l := d.length()
		if l >= Runner.RADIUS:
			continue
		if l > 0.0001:
			d = d / l * (Runner.RADIUS - l)
			p.x += d.x
			p.z += d.y
		else:
			p.z = b.b.z + Runner.RADIUS
		touched(r, b)
	p.x = clampf(p.x, -half_width, half_width)
	r.position = p

func touched(_r: Runner, _b: Dictionary) -> void:
	pass

func ground_height(p: Vector3, prev_y: float, r) -> float:
	var g := -100.0
	var m := Runner.RADIUS * 0.6
	for b in boxes:
		if not b.solid:
			continue
		if p.x > b.a.x - m and p.x < b.b.x + m and p.z > b.a.z - m and p.z < b.b.z + m:
			if b.b.y <= prev_y + 0.36 and b.b.y > g:
				g = b.b.y
				if r != null and r.position.y <= g + 0.05:
					stepped(r, b)
	for s in ramps:
		if p.x >= s.x0 and p.x <= s.x1 and p.z <= s.z0 and p.z >= s.z1:
			var y: float = lerp(s.y0, s.y1, (s.z0 - p.z) / (s.z0 - s.z1))
			if y <= prev_y + 0.6 and y > g:
				g = y
	return g

func stepped(_r: Runner, _b: Dictionary) -> void:
	pass

# Bots: springen, wenn direkt voraus eine Lücke ist.
func gap_ahead(r: Runner) -> bool:
	var fwd := Vector3(r.cmd.move.x, 0, r.cmd.move.y) * 0.6
	return r.on_ground and ground_height(r.position + fwd, r.position.y, null) < r.position.y - 1.5

func update_checkpoint(r: Runner) -> void:
	for c in checkpoints:
		if r.on_ground and -r.position.z >= -c.z and c.z < r.checkpoint.z and r.position.y > c.y - 0.3:
			r.checkpoint = c

func finish_arch(y := 0.0, width := 10.0) -> void:
	var z := -length
	for s in [-1.0, 1.0]:
		mesh_box(Vector3(s * width * 0.5, y + 2.0, z), Vector3(0.5, 4.0, 0.5), Art.wood())
		mesh_box(Vector3(s * width * 0.5, y + 4.4, z), Vector3(0.3, 0.8, 0.3), Art.flat(Color(1, 0.75, 0.2), 0.3, 1.4))
	for i in int(width / 0.6):
		for j in 2:
			var c := Color(0.95, 0.93, 0.88) if (i + j) % 2 == 0 else Color(0.12, 0.08, 0.15)
			mesh_box(Vector3(-width * 0.5 + 0.55 + i * 0.6, y + 3.3 + j * 0.45, z), Vector3(0.6, 0.45, 0.15), Art.flat(c))
