# Eine Spielfigur (Mensch oder Bot). Gesteuert nur über "cmd" -> später auch per Netzwerk.
class_name Runner
extends Node3D

const SPEED := 6.6
const GRAVITY := 26.0
const JUMP := 9.2
const RADIUS := 0.4

var cmd := {"move": Vector2.ZERO, "jump": false, "dive": false}
var vel := Vector3.ZERO
var on_ground := true
var stun := 0.0
var dive_t := 0.0
var drown := 0.0
var finished := false
var out := false
var checkpoint := Vector3.ZERO
var is_player := false
var display_name := ""
var skill := 0.8
var delay := 0.0
var brain := {}
var events: Array = []

var visual: Node3D
var skel: Skeleton3D
var shadow: MeshInstance3D
var phase := 0.0
var squash := 0.0

enum B {HIPS, SPINE, HEAD, ARM_L, FORE_L, ARM_R, FORE_R, LEG_L, SHIN_L, LEG_R, SHIN_R}
const BONES := [
	["hips", -1, Vector3(0, 0.72, 0)], ["spine", 0, Vector3(0, 0.1, 0)], ["head", 1, Vector3(0, 0.55, 0)],
	["arm_l", 1, Vector3(-0.36, 0.42, 0)], ["fore_l", 3, Vector3(0, -0.28, 0)],
	["arm_r", 1, Vector3(0.36, 0.42, 0)], ["fore_r", 5, Vector3(0, -0.28, 0)],
	["leg_l", 0, Vector3(-0.15, -0.02, 0)], ["shin_l", 7, Vector3(0, -0.34, 0)],
	["leg_r", 0, Vector3(0.15, -0.02, 0)], ["shin_r", 9, Vector3(0, -0.34, 0)]]

func setup(look: Dictionary) -> void:
	for c in [visual, shadow]:
		if c:
			c.queue_free()
	visual = Node3D.new()
	add_child(visual)
	skel = Skeleton3D.new()
	visual.add_child(skel)
	for i in BONES.size():
		skel.add_bone(BONES[i][0])
		if BONES[i][1] >= 0:
			skel.set_bone_parent(i, BONES[i][1])
		skel.set_bone_rest(i, Transform3D(Basis(), BONES[i][2]))
	skel.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.mesh = _build_mesh(look)
	skel.add_child(mi)
	mi.skin = skel.create_skin_from_rest_transforms()
	mi.skeleton = NodePath("..")
	mi.material_override = Art.shader(Art.CHARACTER)
	shadow = MeshInstance3D.new()
	var q := CylinderMesh.new()
	q.top_radius = 0.42
	q.bottom_radius = 0.42
	q.height = 0.01
	q.radial_segments = 14
	shadow.mesh = q
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.05, 0.02, 0.1, 0.38)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

# Baut einen geskinnten Körper als ein einziges Mesh (1 Draw Call), mit eingebackenem AO.
func _build_mesh(look: Dictionary) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()
	var add := func(prim: PrimitiveMesh, pos: Vector3, scl: Vector3, bone: int, c: Color):
		var a := prim.get_mesh_arrays()
		var base := v.size()
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in pv.size():
			var nn := (pn[i] / scl).normalized()
			var p := pv[i] * scl + pos
			v.append(p)
			n.append(nn)
			var ao := 0.78 + 0.22 * clampf(nn.y * 0.5 + 0.5 + p.y * 0.15, 0.0, 1.0)
			col.append(Color(c.r * ao, c.g * ao, c.b * ao))
			bones.append_array([bone, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
		for i in a[Mesh.ARRAY_INDEX]:
			idx.append(base + i)
	var sph := func(r: float) -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 14
		s.rings = 7
		return s
	var cap := func(r: float, h: float) -> CapsuleMesh:
		var s := CapsuleMesh.new()
		s.radius = r
		s.height = h
		s.radial_segments = 10
		s.rings = 3
		return s
	var cone := func(rt: float, rb: float, h: float) -> CylinderMesh:
		var s := CylinderMesh.new()
		s.top_radius = rt
		s.bottom_radius = rb
		s.height = h
		s.radial_segments = 14
		s.rings = 1
		return s
	var shirt: Color = look.shirt
	var pants: Color = look.pants
	var skin: Color = look.skin
	add.call(sph.call(0.24), Vector3(0, 0.74, 0), Vector3(1.05, 0.75, 0.85), B.HIPS, pants)
	add.call(cap.call(0.27, 0.66), Vector3(0, 1.08, 0), Vector3(1.05, 1, 0.82), B.SPINE, shirt)
	add.call(cone.call(0.285, 0.285, 0.09), Vector3(0, 1.06, 0), Vector3(1.05, 1, 0.84), B.SPINE, Color(0.97, 0.95, 0.88))
	add.call(sph.call(0.29), Vector3(0, 1.6, 0), Vector3.ONE, B.HEAD, skin)
	for s in [-1.0, 1.0]:
		add.call(sph.call(0.05), Vector3(0.1 * s, 1.63, -0.262), Vector3(1, 1.3, 0.6), B.HEAD, Color(0.08, 0.05, 0.1))
		var arm := B.ARM_L if s < 0 else B.ARM_R
		var fore := B.FORE_L if s < 0 else B.FORE_R
		var leg := B.LEG_L if s < 0 else B.LEG_R
		var shin := B.SHIN_L if s < 0 else B.SHIN_R
		add.call(cap.call(0.1, 0.38), Vector3(0.36 * s, 1.1, 0), Vector3.ONE, arm, shirt)
		add.call(cap.call(0.08, 0.34), Vector3(0.36 * s, 0.86, 0), Vector3.ONE, fore, skin)
		add.call(sph.call(0.1), Vector3(0.36 * s, 0.71, 0), Vector3.ONE, fore, skin)
		add.call(cap.call(0.13, 0.44), Vector3(0.15 * s, 0.53, 0), Vector3.ONE, leg, pants)
		add.call(cap.call(0.1, 0.4), Vector3(0.15 * s, 0.22, 0), Vector3.ONE, shin, pants)
		add.call(sph.call(0.14), Vector3(0.15 * s, 0.07, -0.06), Vector3(0.9, 0.6, 1.35), shin, Color(0.2, 0.13, 0.12))
	var hat: Color = look.hat_color
	match int(look.hat):
		0: # Haare
			add.call(sph.call(0.3), Vector3(0, 1.68, 0.05), Vector3(1.02, 0.85, 1.0), B.HEAD, hat.darkened(0.45))
		1: # Helm
			add.call(sph.call(0.33), Vector3(0, 1.73, 0.02), Vector3(1, 0.7, 1), B.HEAD, hat)
			add.call(cone.call(0.36, 0.38, 0.05), Vector3(0, 1.73, 0.0), Vector3.ONE, B.HEAD, Color(0.95, 0.93, 0.85))
		2: # Partyhut
			add.call(cone.call(0.0, 0.2, 0.45), Vector3(0, 2.04, 0), Vector3.ONE, B.HEAD, hat)
			add.call(sph.call(0.07), Vector3(0, 2.28, 0), Vector3.ONE, B.HEAD, Color(1, 0.95, 0.5))
		3: # Stirnband
			add.call(sph.call(0.3), Vector3(0, 1.7, 0.05), Vector3(1.0, 0.8, 0.98), B.HEAD, Color(0.18, 0.1, 0.08))
			add.call(cone.call(0.29, 0.3, 0.08), Vector3(0, 1.73, 0.01), Vector3.ONE, B.HEAD, hat)
		4: # Hasenohren
			for s in [-1.0, 1.0]:
				add.call(cap.call(0.08, 0.5), Vector3(0.13 * s, 2.05, 0), Vector3(1, 1, 0.6), B.HEAD, hat)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

func place(p: Vector3) -> void:
	position = p
	checkpoint = p
	vel = Vector3.ZERO
	stun = 0.0
	dive_t = 0.0
	drown = 0.0
	finished = false
	on_ground = true
	visible = true
	brain = {}
	visual.rotation = Vector3.ZERO

func knock(push: Vector3, time := 0.7) -> void:
	if stun > 0.15:
		return
	vel = push
	stun = time
	on_ground = false
	squash = -0.5
	events.append("hit")

func step(dt: float, course) -> void:
	if drown > 0.0:
		drown -= dt
		visible = false
		if drown <= 0.0:
			position = checkpoint + Vector3(randf_range(-1, 1), 0.1, 0)
			vel = Vector3.ZERO
			stun = 0.0
			brain = {}
			visible = true
		return
	stun = maxf(0.0, stun - dt)
	dive_t = maxf(0.0, dive_t - dt)
	var move: Vector2 = cmd.move.limit_length(1.0)
	if finished:
		move = Vector2.ZERO
	if stun <= 0.0 and dive_t <= 0.0:
		var target := Vector2(move.x, move.y) * SPEED * (1.0 if is_player or brain.has("air") else 0.72 + skill * 0.22)
		var h := Vector2(vel.x, vel.z).move_toward(target, (45.0 if on_ground else 16.0) * dt)
		vel.x = h.x
		vel.z = h.y
		if cmd.jump and on_ground:
			vel.y = JUMP
			on_ground = false
			squash = 0.35
			events.append("jump")
		elif cmd.dive and move.length() > 0.2:
			var d := move.normalized()
			vel = Vector3(d.x * 9.5, 4.5, d.y * 9.5)
			dive_t = 0.65
			on_ground = false
			events.append("jump")
	elif on_ground:
		vel.x = move_toward(vel.x, 0.0, 18.0 * dt)
		vel.z = move_toward(vel.z, 0.0, 18.0 * dt)
	cmd.jump = false
	cmd.dive = false

	position.x += vel.x * dt
	position.z += vel.z * dt
	course.collide_walls(self)
	var prev_y := position.y
	vel.y -= GRAVITY * dt
	position.y += vel.y * dt
	var g: float = course.ground_height(position, prev_y, self)
	if vel.y <= 0.0 and position.y <= g + 0.001:
		if not on_ground and vel.y < -5.0:
			squash = -0.3
			events.append("land")
		position.y = g
		vel.y = 0.0
		on_ground = true
	elif on_ground and vel.y <= 0.0 and position.y - g < 0.4:
		position.y = g
		vel.y = 0.0
	else:
		on_ground = false
	if position.y < course.WATER_Y - 0.4:
		drown = 1.1
		events.append("splash")

func animate(dt: float, course) -> void:
	if not visible:
		shadow.visible = false
		return
	var h := Vector2(vel.x, vel.z)
	var run := clampf(h.length() / SPEED, 0.0, 1.2)
	phase += dt * (3.0 + run * 11.0)
	if h.length() > 0.5 and stun <= 0.0:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-vel.x, -vel.z), 1.0 - exp(-14.0 * dt))
	var sw := sin(phase) * run
	var arm_x := [sw * 1.1, -sw * 1.1]
	var leg_x := [-sw * 0.95, sw * 0.95]
	var knee := [maxf(0.0, cos(phase)) * run * 1.3, maxf(0.0, -cos(phase)) * run * 1.3]
	var arm_z := 0.18
	var lean := -run * 0.22
	if not on_ground:
		arm_x = [0.5, 0.5]
		arm_z = 1.9
		leg_x = [0.6, -0.3]
		knee = [1.0, 0.6]
	if finished:
		arm_z = 2.4 + sin(phase * 1.5) * 0.3
	var tilt := 0.0
	if dive_t > 0.0:
		tilt = -1.35
		arm_x = [2.8, 2.8]
	elif stun > 0.0:
		tilt = 1.1 * minf(1.0, stun * 3.0)
		arm_z = 1.6 + sin(phase * 2.0) * 0.6
	visual.rotation.x = lerp_angle(visual.rotation.x, tilt, 1.0 - exp(-14.0 * dt))
	_bone(B.SPINE, Vector3(lean, sw * 0.15, 0))
	_bone(B.HEAD, Vector3(-lean * 0.6, -sw * 0.1, 0))
	_bone(B.ARM_L, Vector3(arm_x[0], 0, -arm_z))
	_bone(B.ARM_R, Vector3(arm_x[1], 0, arm_z))
	_bone(B.FORE_L, Vector3(0.3 + run * 0.8, 0, 0))
	_bone(B.FORE_R, Vector3(0.3 + run * 0.8, 0, 0))
	_bone(B.LEG_L, Vector3(leg_x[0], 0, 0))
	_bone(B.LEG_R, Vector3(leg_x[1], 0, 0))
	_bone(B.SHIN_L, Vector3(-knee[0], 0, 0))
	_bone(B.SHIN_R, Vector3(-knee[1], 0, 0))
	skel.set_bone_pose_position(B.HIPS, Vector3(0, 0.72 + absf(sin(phase)) * 0.07 * run, 0))
	# Squash & Stretch
	squash = move_toward(squash, 0.0, dt * 1.8)
	visual.scale = Vector3(1.0 - squash * 0.45, 1.0 + squash * 0.6, 1.0 - squash * 0.45)
	var g: float = course.ground_height(position, position.y, null)
	shadow.visible = g > course.WATER_Y
	if shadow.visible:
		shadow.global_position = Vector3(position.x, g + 0.02, position.z)
		shadow.scale = Vector3.ONE * clampf(1.0 - (position.y - g) * 0.15, 0.4, 1.0)

func _bone(i: int, euler: Vector3) -> void:
	skel.set_bone_pose_rotation(i, Quaternion.from_euler(euler))
