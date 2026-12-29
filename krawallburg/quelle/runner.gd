# Eine Spielfigur (Mensch oder Bot). Gesteuert nur über "cmd" -> später auch per Netzwerk.
class_name Runner
extends Node3D

const SPEED := 7.4
const RISE := 27.0
const FALL := 40.0
const JUMP := 10.4
const RADIUS := 0.45

var cmd := {"move": Vector2.ZERO, "jump": false, "hold": false, "dive": false}
var vel := Vector3.ZERO
var on_ground := true
var tumble := 0.0      # umgeworfen
var dive_t := 0.0      # Hechtsprung / Bauchrutschen
var drown := 0.0
var coyote := 0.0
var buffer := 0.0
var boost := 0.0
var jumping := false
var finished := false
var out := false
var checkpoint := Vector3.ZERO
var is_player := false
var display_name := ""
var skill := 0.8
var delay := 0.0
var lane := 0.0
var brain := {}
var events: Array = []
var support := {}
var spin := Vector3.ZERO
var bump_cd := 0.0
var best_z := 0.0
var stuck := 0.0
var fails := 0
var emote := 0.0

var visual: Node3D
var body: Node3D
var skel: Skeleton3D
var mi: MeshInstance3D
var shadow: MeshInstance3D
var phase := 0.0
var squash := 0.0
var squash_v := 0.0
var sway := Vector2.ZERO
var sway_v := Vector2.ZERO
var last_vel := Vector3.ZERO
var blink := 2.0

static var _shadow_mesh: CylinderMesh
static var _shadow_mat: StandardMaterial3D

func setup(look: Dictionary) -> void:
	if visual:
		visual.queue_free()
		shadow.queue_free()
	visual = Node3D.new()
	add_child(visual)
	body = Node3D.new()
	body.position.y = 0.6
	visual.add_child(body)
	skel = Skeleton3D.new()
	skel.position.y = -0.6
	body.add_child(skel)
	for i in Ruebling.BONES.size():
		skel.add_bone(Ruebling.BONES[i])
		if Ruebling.PARENT[i] >= 0:
			skel.set_bone_parent(i, Ruebling.PARENT[i])
		var p: Vector3 = Ruebling.REST[i]
		if Ruebling.PARENT[i] >= 0:
			p -= Ruebling.REST[Ruebling.PARENT[i]]
		skel.set_bone_rest(i, Transform3D(Basis(), p))
	skel.reset_bone_poses()
	mi = MeshInstance3D.new()
	mi.mesh = Ruebling.mesh(look.kind, look.color, look.hat)
	skel.add_child(mi)
	mi.skin = skel.create_skin_from_rest_transforms()
	mi.skeleton = NodePath("..")
	mi.material_override = Art.shader(Art.CHARACTER)
	if _shadow_mesh == null:
		_shadow_mesh = CylinderMesh.new()
		_shadow_mesh.top_radius = 0.5
		_shadow_mesh.bottom_radius = 0.5
		_shadow_mesh.height = 0.01
		_shadow_mesh.radial_segments = 10
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_color = Color(0.08, 0.02, 0.15, 0.42)
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow = MeshInstance3D.new()
	shadow.mesh = _shadow_mesh
	shadow.material_override = _shadow_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func place(p: Vector3) -> void:
	position = p
	checkpoint = p
	reset_state()
	finished = false
	visible = true
	best_z = p.z
	fails = 0
	visual.rotation = Vector3.ZERO

func reset_state() -> void:
	vel = Vector3.ZERO
	tumble = 0.0
	dive_t = 0.0
	drown = 0.0
	boost = 0.0
	on_ground = true
	jumping = false
	support = {}
	brain = {}
	stuck = 0.0

func knock(push: Vector3, time := 0.8) -> void:
	if tumble > 0.2 or finished:
		return
	vel = push
	tumble = time
	dive_t = 0.0
	on_ground = false
	support = {}
	squash_v = -5.0
	spin = Vector3(push.z, 0, -push.x).normalized() * randf_range(9.0, 13.0)
	events.append("hit")

func launch(up: float, event := "boing") -> void:
	vel.y = up
	on_ground = false
	support = {}
	jumping = false
	squash_v = 6.0
	events.append(event)

func step(dt: float, course) -> void:
	if drown > 0.0:
		drown -= dt
		visible = false
		if drown <= 0.0:
			position = checkpoint + Vector3(randf_range(-2.5, 2.5), 2.5, 0)
			reset_state()
			on_ground = false
			visible = true
			events.append("respawn")
		return
	tumble = maxf(0.0, tumble - dt)
	bump_cd = maxf(0.0, bump_cd - dt)
	boost = maxf(0.0, boost - dt)
	coyote = 0.11 if on_ground else maxf(0.0, coyote - dt)
	buffer = 0.14 if cmd.jump else maxf(0.0, buffer - dt)
	var move: Vector2 = cmd.move.limit_length(1.0)
	if finished:
		move = Vector2.ZERO
		emote += dt
	var surf: String = support.get("surf", "")
	var h := Vector2(vel.x, vel.z)
	if dive_t > 0.0:
		# Bauchrutschen; Sprung bringt einen schnell wieder auf die Füße.
		if on_ground:
			dive_t -= dt
			h = h.move_toward(Vector2.ZERO, (3.0 if surf == "ice" else 13.0) * dt)
			if buffer > 0.0 and dive_t < 0.45:
				dive_t = 0.0
				vel.y = 5.5
				on_ground = false
				support = {}
				buffer = 0.0
	elif tumble > 0.0:
		if on_ground:
			h = h.move_toward(Vector2.ZERO, 12.0 * dt)
	else:
		var top := SPEED * (1.0 if is_player or brain.has("air") else 0.76 + skill * 0.2)
		if boost > 0.0:
			top *= 1.55
		var accel := 60.0 if on_ground else 24.0
		if surf == "ice":
			accel = 9.0
		var target := move * top
		if move.length() < 0.05 and not on_ground:
			accel = 6.0
		# Schwung behalten, wenn man schneller ist als Lauftempo (Rutsche, Turbo).
		if h.length() > top and target.dot(h) > 0.0:
			h = h.move_toward(target.normalized() * h.length(), accel * dt)
			h = h.move_toward(h.normalized() * top, (2.0 if surf == "ice" else 9.0) * dt)
		else:
			h = h.move_toward(target, accel * dt)
		if buffer > 0.0 and coyote > 0.0:
			vel.y = JUMP
			on_ground = false
			jumping = true
			coyote = 0.0
			buffer = 0.0
			support = {}
			squash_v = 4.5
			events.append("jump")
		elif cmd.dive:
			var d := move.normalized() if move.length() > 0.2 else Vector2(-sin(visual.rotation.y), -cos(visual.rotation.y))
			h = d * maxf(SPEED * 1.45, h.length() + 2.0)
			vel.y = maxf(vel.y, 0.0) * 0.3 + 5.2
			dive_t = 0.6
			on_ground = false
			jumping = false
			support = {}
			events.append("dive")
	vel.x = h.x
	vel.z = h.y
	cmd.jump = false
	cmd.dive = false

	# Mitfahren auf beweglichem Untergrund
	if on_ground and support.has("carry"):
		position += support.carry
		if support.has("turn"):
			visual.rotation.y += support.turn

	position.x += vel.x * dt
	position.z += vel.z * dt
	course.collide_walls(self)
	var prev_y := position.y
	vel.y -= (RISE if vel.y > 0.0 else FALL) * dt
	if jumping and not cmd.hold and vel.y > 3.0:
		vel.y -= 34.0 * dt   # kurz drücken = kleiner Sprung
	vel.y = maxf(vel.y, -30.0)
	position.y += vel.y * dt
	var s: Dictionary = course.support_at(position, prev_y, on_ground)
	var g: float = s.get("y", -100.0)
	var snap := on_ground and vel.y <= 0.0 and position.y - g < 0.45
	if (vel.y <= 0.0 and position.y <= g + 0.001) or snap:
		var impact := vel.y
		position.y = g
		support = s
		vel.y = 0.0
		if not on_ground:
			jumping = false
			on_ground = true
			if impact < -7.0:
				squash_v = -clampf(-impact * 0.28, 2.0, 6.0)
				events.append("land")
			if tumble > 0.0 and impact < -9.0:
				vel.y = -impact * 0.3
				on_ground = false
		course.stand(self, s, dt)
	else:
		on_ground = false
		support = {}
	if position.y < course.WATER_Y - 0.5:
		drown = 0.9
		events.append("splash")

func animate(dt: float, course) -> void:
	if not visible:
		return
	var h := Vector2(vel.x, vel.z)
	var run := clampf(h.length() / SPEED, 0.0, 1.3)
	phase += dt * (4.0 + run * 12.0)
	if h.length() > 0.6 and tumble <= 0.0 and not finished:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-vel.x, -vel.z), 1.0 - exp(-13.0 * dt))
	# Federn für Squash & Stretch und wackelnde Blätter
	squash_v += (-squash * 190.0 - squash_v * 13.0) * dt
	squash = clampf(squash + squash_v * dt, -0.4, 0.4)
	var acc := (vel - last_vel) / maxf(dt, 0.001)
	last_vel = vel
	var local := Basis(Vector3.UP, visual.rotation.y).inverse() * Vector3(acc.x, acc.y, acc.z)
	var goal := Vector2(clampf(local.z * 0.01 - run * 0.5, -1.0, 1.0), clampf(local.x * 0.01, -1.0, 1.0))
	sway_v += ((goal - sway) * 120.0 - sway_v * 7.0) * dt
	sway = (sway + sway_v * dt).limit_length(1.4)
	body.scale = Vector3(1.0 - squash * 0.6, 1.0 + squash, 1.0 - squash * 0.6)
	var sw := sin(phase)
	var bob := absf(cos(phase)) * 0.11 * minf(run, 1.0) if on_ground else 0.0
	body.position.y = 0.6 + bob + squash * 0.4
	var lean := Vector3(-run * 0.2, 0, sw * 0.12 * run)
	var foot := [Vector3(0, maxf(0.0, sw) * 0.22 * run, -cos(phase) * 0.3 * run), Vector3(0, maxf(0.0, -sw) * 0.22 * run, cos(phase) * 0.3 * run)]
	var hand := [Vector3(0, sin(phase * 0.5) * 0.02, cos(phase) * 0.34 * run), Vector3(0, -sin(phase * 0.5) * 0.02, -cos(phase) * 0.34 * run)]
	var eye := 1.0
	if not on_ground:
		hand = [Vector3(-0.08, 0.38, 0), Vector3(0.08, 0.38, 0)]
		foot = [Vector3(0, 0.08, 0.14), Vector3(0, 0.02, -0.12)]
	if dive_t > 0.0:
		hand = [Vector3(0.28, 0.55, -0.15), Vector3(-0.28, 0.55, -0.15)]
		foot = [Vector3(0, 0.05, 0.1), Vector3(0, 0.05, 0.1)]
		body.rotation.x = lerp_angle(body.rotation.x, -1.35, 1.0 - exp(-16.0 * dt))
		body.rotation.z = 0.0
		body.position.y = 0.45
		visual.rotation.x = 0.0
	elif tumble > 0.0:
		body.rotation += spin * dt
		spin *= exp(-1.6 * dt)
		hand = [Vector3(-0.15, 0.3 * sin(phase * 2.0), 0.2), Vector3(0.15, 0.3 * cos(phase * 2.0), -0.2)]
		eye = 0.35
	else:
		body.rotation.x = lerp_angle(body.rotation.x, lean.x, 1.0 - exp(-12.0 * dt))
		body.rotation.z = lerp_angle(body.rotation.z, lean.z, 1.0 - exp(-12.0 * dt))
		body.rotation.y = lerp_angle(body.rotation.y, 0.0, 1.0 - exp(-10.0 * dt))
	if finished:
		# Siegestanz
		visual.rotation.y += dt * 5.0
		body.position.y = 0.6 + absf(sin(emote * 7.0)) * 0.35
		hand = [Vector3(-0.1, 0.55 + sin(emote * 14.0) * 0.1, 0), Vector3(0.1, 0.55 - sin(emote * 14.0) * 0.1, 0)]
	blink -= dt
	if blink < 0.0:
		eye = 0.12
		if blink < -0.12:
			blink = randf_range(1.5, 4.0)
	for i in 2:
		skel.set_bone_pose_scale(2 + i, Vector3(1, eye, 1))
		skel.set_bone_pose_position(4 + i, Ruebling.REST[4 + i] + hand[i])
		skel.set_bone_pose_position(6 + i, Ruebling.REST[6 + i] + foot[i])
	for i in 3:
		var wob := sin(phase * 0.6 + i * 2.0) * 0.08
		skel.set_bone_pose_rotation(8 + i, Quaternion.from_euler(Vector3(-sway.x * 0.9 + wob, 0, sway.y * 0.8 + wob * 0.5)))
	var s: Dictionary = course.support_at(position, position.y, false)
	var g: float = s.get("y", -100.0)
	shadow.visible = g > course.WATER_Y
	if shadow.visible:
		shadow.global_position = Vector3(position.x, g + 0.03, position.z)
		shadow.scale = Vector3.ONE * clampf(1.0 - (position.y - g) * 0.08, 0.45, 1.0)
