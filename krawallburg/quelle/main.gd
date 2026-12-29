extends Node3D

enum S {MENU, INTRO, COUNT, PLAY, RESULT}

const BOT_NAMES := ["Berta", "Kalle", "Mimi", "Ole", "Pia", "Rudi", "Suse", "Toni", "Uwe", "Fritzi", "Jupp", "Lotte", "Bodo", "Nele", "Enno", "Gustl", "Frieda", "Hugo", "Wanda"]
const SAVE := "user://krawallburg-figur.json"
const ROUNDS := 4

var state := S.MENU
var round_i := 0
var course: Course
var scenery: Scenery
var fx: Fx
var hud: Hud
var cam: Camera3D
var runners: Array = []
var player: Runner
var field: Array = []       # Teilnehmer, die noch im Spiel sind: {name, look, skill, player}
var next_field: Array = []
var ranking: Array = []
var look := {"kind": 0, "color": 0, "hat": 0}
var bank := 0               # alle gesammelten Goldbeeren
var best := {}              # Bestzeiten je Runde
var round_berries := 0
var cam_yaw := 0.0
var cam_free := 1.0
var cam_pitch := 0.48
var look_idle := 9.0
var cam_focus := Vector3.ZERO
var clock := 0.0
var state_t := 0.0
var shake := 0.0
var high := true
var last_count := 0
var intro_points: Array = []
var autotest := false
var shots := false
var shot_rounds := ROUNDS

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	autotest = "--autotest" in args
	shots = "--shots" in args or "--portrait" in args
	if "--portrait" in args:
		shot_rounds = 1
	_load_look()
	fx = Fx.new()
	add_child(fx)
	hud = Hud.new()
	add_child(hud)
	hud.action.connect(_on_action)
	cam = Camera3D.new()
	cam.far = 210.0
	add_child(cam)
	cam.current = true
	get_viewport().size_changed.connect(_apply_quality)
	if autotest:
		_run_autotest()
	elif shots:
		_run_shots()
	else:
		show_menu()

# ---------- Aufbau ----------
func new_show() -> void:
	field = [{"name": "Du", "look": look.duplicate(), "skill": 0.85, "player": true}]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for n in BOT_NAMES:
		var l := {"kind": rng.randi() % Ruebling.KINDS.size(), "color": rng.randi() % Ruebling.COLORS.size(), "hat": rng.randi() % Ruebling.HATS.size()}
		field.append({"name": n, "look": l, "skill": rng.randf_range(0.4, 0.95), "player": false})
	round_i = 0

func load_round() -> void:
	if course:
		for n in [course, scenery]:
			remove_child(n)
			n.queue_free()
	course = Course.create(round_i, randi())
	add_child(course)
	course.build(round_i)
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(course.length)
	runners = []
	ranking = []
	player = null
	var order := field.duplicate()
	order.shuffle()
	var i := 0
	for f in order:
		var r := Runner.new()
		course.add_child(r)
		r.setup(f.look)
		r.is_player = f.player
		r.display_name = f.name
		r.skill = f.skill
		r.set_meta("entry", f)
		r.place(course.start_position(i))
		r.delay = 0.0 if f.player else randf_range(0.15, 0.5) + (1.0 - f.skill) * 1.2
		r.lane = randf_range(-4.5, 4.5)
		runners.append(r)
		if f.player:
			player = r
			var tag := Label3D.new()
			tag.text = "DU"
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.font_size = 56
			tag.outline_size = 16
			tag.pixel_size = 0.006
			tag.modulate = Color(1.0, 0.9, 0.35)
			tag.position.y = 2.4
			tag.no_depth_test = true
			r.add_child(tag)
		i += 1
	clock = 0.0
	round_berries = 0
	cam_yaw = 0.0
	cam_pitch = 0.48
	_apply_quality()

func _apply_quality() -> void:
	var vp := get_viewport()
	var win := vp.get_visible_rect().size
	var px := vp.get_texture().get_size()
	var side := maxf(maxf(px.x, px.y), maxf(win.x, win.y))
	vp.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	vp.scaling_3d_scale = clampf((1500.0 if high else 900.0) / side, 0.4, 1.0)
	if scenery:
		scenery.set_quality(high)
	if hud and hud.post:
		hud.post.visible = high
		hud.quality_btn.text = "Grafik: Hoch" if high else "Grafik: Schnell"

func _on_action(a: String) -> void:
	if a == "quality":
		high = not high
		_apply_quality()
	elif a == "sound":
		fx.set_muted(not fx.muted)
		hud.sound_btn.text = "Ton: Aus" if fx.muted else "Ton: An"

# ---------- Menü ----------
func show_menu() -> void:
	state = S.MENU
	state_t = 0.0
	hud.playing = false
	new_show()
	load_round()
	for r in runners:
		r.visible = r.is_player
		r.shadow.visible = r.is_player
	player.position = Vector3(0, 0, 0)
	_menu_panel()

func _menu_panel() -> void:
	hud.clear_panel()
	hud.top.text = ""
	hud.big.text = ""
	hud.title("KRAWALLBURG", 62)
	hud.title("Die große Rüblings-Show", 26, Color.WHITE)
	var items := [["kind", Ruebling.KINDS[look.kind]], ["color", "Farbe"], ["hat", Ruebling.HATS[look.hat][0]]]
	var h := hud.row()
	for it in items:
		var b := hud.button(it[1], _cycle.bind(it[0]), 28, Ruebling.COLORS[look.color].darkened(0.45) if it[0] == "color" else Color(0.32, 0.25, 0.45))
		b.custom_minimum_size = Vector2(170, 74)
		h.add_child(b)
	var go := hud.button("LOS GEHT'S", start_show, 46)
	go.custom_minimum_size = Vector2(530, 100)
	hud.box.add_child(go)
	var next := ""
	for hat in Ruebling.HATS:
		if hat[1] > bank:
			next = "\nNächster Hut: %s bei %d" % [hat[0], hat[1]]
			break
	hud.title("Goldbeeren: %d%s" % [bank, next], 24, Color(1.0, 0.85, 0.35))
	hud.title("Handy: links laufen, rechts wischen = Kamera\nPC: WASD, Leertaste, Shift, Maus ziehen", 20, Color(0.85, 0.8, 0.95))
	hud.panel.show()

func _cycle(key: String) -> void:
	match key:
		"kind":
			look.kind = (look.kind + 1) % Ruebling.KINDS.size()
		"color":
			look.color = (look.color + 1) % Ruebling.COLORS.size()
		"hat":
			for k in Ruebling.HATS.size():
				look.hat = (look.hat + 1) % Ruebling.HATS.size()
				if Ruebling.HATS[look.hat][1] <= bank:
					break
	field[0].look = look.duplicate()
	player.setup(look)
	player.squash_v = 4.0
	fx.play("boing")
	_save_look()
	_menu_panel()

func _save_look() -> void:
	if autotest or shots:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"look": look, "bank": bank, "best": best}))

func _load_look() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary and d.get("look") is Dictionary:
		var sizes := {"kind": Ruebling.KINDS.size(), "color": Ruebling.COLORS.size(), "hat": Ruebling.HATS.size()}
		for k in sizes:
			look[k] = clampi(int(d.look.get(k, 0)), 0, sizes[k] - 1)
		bank = int(d.get("bank", 0))
		if d.get("best") is Dictionary:
			best = d.best

# ---------- Ablauf ----------
func start_show() -> void:
	field[0].look = look.duplicate()
	round_i = 0
	start_round()

func start_round() -> void:
	load_round()
	state = S.INTRO
	state_t = 0.0
	hud.panel.hide()
	hud.reset_touch()
	var l := course.length
	var s: Vector3 = player.position
	intro_points = [Vector3(6, 24, -l - 6), Vector3(-14, 17, -l * 0.72), Vector3(14, 15, -l * 0.45), Vector3(-9, 12, -l * 0.18), s + Vector3(0, 5.0, 9.0)]
	hud.top.text = "Runde %d von %d\n%s\n%s\n%d von %d kommen weiter" % [round_i + 1, ROUNDS, course.title, course.hint, course.quota, field.size()]
	hud.top.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.big.text = ""

func _catmull(points: Array, k: float) -> Vector3:
	var n := points.size() - 1
	var f := clampf(k, 0.0, 0.9999) * n
	var i := int(f)
	return points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, n)], f - i)

func end_round(timeout := false) -> void:
	state = S.RESULT
	state_t = 0.0
	hud.playing = false
	bank += round_berries
	var new_best := false
	if player.finished and (not best.has(str(round_i)) or clock < best[str(round_i)]):
		best[str(round_i)] = clock
		new_best = true
	_save_look()
	# Freie Plätze gehen an die, die am weitesten sind.
	var rest := runners.filter(func(r): return not r in ranking)
	rest.sort_custom(func(a, b): return course.progress(a) > course.progress(b))
	var through := ranking.duplicate()
	if player.finished or timeout:
		through.append_array(rest)
	through = through.slice(0, course.quota)
	var ok := player in through
	next_field = through.map(func(r): return r.get_meta("entry"))
	var place := through.find(player) + 1
	hud.clear_panel()
	hud.top.text = ""
	hud.big.text = ""
	if ok and round_i == ROUNDS - 1:
		hud.title("BURGKÖNIG!", 72)
		hud.title("Du hast die Krone erobert.", 30, Color.WHITE)
		hud.box.add_child(hud.button("Neue Show", show_menu, 40))
		fx.play("win")
		fx.confetti(player.position + Vector3(0, 2, 0))
	elif ok:
		hud.title("WEITER!", 72, Color(0.5, 1.0, 0.5))
		hud.title("Platz %d in %.1f s%s" % [place, clock, "  Bestzeit!" if new_best else ""], 30, Color.WHITE)
		hud.title("+%d Goldbeeren" % round_berries, 26, Color(1.0, 0.85, 0.35))
		hud.box.add_child(hud.button("Nächste Runde", _next_round, 40))
		fx.play("win")
		fx.confetti(player.position + Vector3(0, 2, 0))
	else:
		hud.title("RAUS!", 72, Color(1.0, 0.4, 0.35))
		var names: Array = through.map(func(r): return r.display_name)
		hud.title("Weiter: " + ", ".join(names.slice(0, 4)) + (" …" if names.size() > 4 else ""), 24, Color.WHITE)
		hud.box.add_child(hud.button("Runde wiederholen", start_round, 40))
		hud.box.add_child(hud.button("Zurück zum Start", show_menu, 30, Color(0.32, 0.25, 0.45)))
		fx.play("lose")
	hud.panel.show()

func _next_round() -> void:
	field = next_field
	round_i += 1
	start_round()

# Ein Simulationsschritt; auch vom Autotest benutzt.
func sim(dt: float) -> void:
	clock += dt
	course.update(dt)
	var bot_all := autotest or shots
	for r in runners:
		if not r.is_player or bot_all:
			if r.finished:
				r.cmd.move = Vector2.ZERO
			elif r.drown <= 0.0 and r.tumble <= 0.0 and clock >= r.delay:
				course.bot(r, dt)
				_unstick(r, dt)
		r.step(dt, course)
		if r.drown <= 0.0:
			course.interact(r)
			if not r.finished and course.has_finished(r):
				r.finished = true
				ranking.append(r)
				r.events.append("finish")
	# Rempeln: Figuren stoßen sich ab, ein Hechtsprung wirft um.
	for i in runners.size():
		var a: Runner = runners[i]
		if a.drown > 0.0:
			continue
		for j in range(i + 1, runners.size()):
			var b: Runner = runners[j]
			var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var l := d.length()
			if l < 0.9 and l > 0.001 and b.drown <= 0.0 and absf(a.position.y - b.position.y) < 1.1:
				var nrm := d / l
				var push := nrm * (0.9 - l) * 0.45
				a.position.x -= push.x
				a.position.z -= push.y
				b.position.x += push.x
				b.position.z += push.y
				for pair in [[a, b, nrm], [b, a, -nrm]]:
					var me: Runner = pair[0]
					var other: Runner = pair[1]
					if me.dive_t > 0.2 and me.bump_cd <= 0.0 and Vector2(me.vel.x, me.vel.z).length() > 5.0:
						var n: Vector2 = pair[2]
						other.knock(Vector3(n.x * 8.0, 6.0, n.y * 8.0), 0.6)
						me.bump_cd = 0.8

# Bots, die sich festfahren, werden an den Rettungspunkt (oder weiter) gesetzt.
func _unstick(r: Runner, dt: float) -> void:
	if r.position.z < r.best_z - 1.0:
		r.best_z = r.position.z
		r.stuck = 0.0
		return
	r.stuck += dt
	if r.stuck > 9.0:
		r.stuck = 0.0
		r.fails += 1
		if r.fails >= 2:
			var seg = course.seg_at(r.checkpoint.z - 0.5)
			var z: float = (seg.z1 - 1.8) if seg else -course.length + 1.0
			r.checkpoint = Vector3(0, course.goal_y if not seg else 0.0, z)
			r.best_z = z
			r.fails = 0
		r.position = r.checkpoint + Vector3(r.lane * 0.4, 1.5, 0)
		r.vel = Vector3.ZERO
		r.brain = {}

func _events() -> void:
	for r in runners:
		for e in r.events:
			var mine: bool = r.is_player
			var p: Vector3 = r.position
			var near: bool = mine or p.distance_squared_to(player.position) < 400.0
			if near:
				match e:
					"jump":
						fx.burst(p + Vector3(0, 0.1, 0), Color(1.0, 0.92, 0.75), 6, 2.0, 0.12, 0.4)
					"land":
						fx.burst(p + Vector3(0, 0.1, 0), Color(1.0, 0.92, 0.75), 10, 3.5, 0.16, 0.5)
					"dive", "boost":
						fx.burst(p + Vector3(0, 0.5, 0), Color(1.0, 0.7, 0.2) if e == "boost" else Color.WHITE, 12, 4.0, 0.14, 0.5, 0.8)
					"hit":
						fx.burst(p + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.3), 14, 6.0, 0.14, 0.6, 2.5)
					"splash":
						fx.burst(Vector3(p.x, Course.WATER_Y, p.z), Color(0.75, 0.95, 1.0), 34, 10.0, 0.22, 0.9, 0.3)
					"respawn":
						fx.burst(p, Color(0.6, 1.0, 0.8), 18, 4.0, 0.16, 0.7, 1.5)
					"finish":
						fx.confetti(p + Vector3(0, 2, 0))
			if mine:
				if e == "hit":
					shake = 0.4
				elif e == "splash":
					shake = 0.2
				elif e == "land" and r.squash_v < -3.5:
					shake = maxf(shake, 0.15)
				if fx.sounds.has(e):
					fx.play(e)
				elif e == "finish":
					fx.play("win")
		r.events.clear()
	for e in course.effects:
		var d: float = e[1].distance_to(player.position)
		if e[0] == "break":
			fx.burst(e[1], Color(1.0, 0.92, 0.7), 34, 8.0, 0.34, 1.0)
		elif e[0] == "dust" and d < 40.0:
			fx.burst(e[1], Color(0.95, 0.8, 0.55), 10, 3.0, 0.2, 0.6)
		elif e[0] == "berry":
			round_berries += 1
			fx.burst(e[1], Color(1.0, 0.82, 0.15), 14, 5.0, 0.12, 0.5, 2.0)
		if d < 9.0 and fx.sounds.has(e[0]):
			fx.play(e[0])
	course.effects.clear()

func _physics_process(dt: float) -> void:
	if autotest or course == null:
		return
	state_t += dt
	match state:
		S.MENU:
			course.update(dt)
			player.visual.rotation.y = PI + sin(state_t * 0.6) * 0.9
		S.INTRO:
			course.update(dt)
			if state_t > 5.5 or (state_t > 0.5 and (hud.jump_pressed or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))):
				state = S.COUNT
				state_t = 0.0
				last_count = 0
				# Joystick schon beim Countdown annehmen.
				hud.reset_touch()
				hud.playing = true
		S.COUNT:
			course.update(dt)
			var n := 3 - int(state_t / 0.7)
			if n > 0:
				hud.big.text = str(n)
				if n != last_count:
					last_count = n
					fx.play("beep")
			else:
				state = S.PLAY
				state_t = 0.0
				hud.jump_pressed = false
				hud.dive_pressed = false
				fx.play("go")
		S.PLAY:
			hud.big.text = "LOS!" if state_t < 0.8 else ""
			if not shots:
				var m := hud.move_input()
				# Laufrichtung bezieht sich auf die Kamera.
				player.cmd.move = Vector2(cos(cam_yaw) * m.x + sin(cam_yaw) * m.y, -sin(cam_yaw) * m.x + cos(cam_yaw) * m.y)
				player.cmd.jump = hud.jump_pressed
				player.cmd.hold = hud.jump_held
				player.cmd.dive = hud.dive_pressed
			hud.jump_pressed = false
			hud.dive_pressed = false
			sim(dt)
			var left := course.time_limit - clock
			hud.top.text = "%s\nIm Ziel: %d/%d    Zeit: %d" % [course.title, ranking.size(), course.quota, maxi(0, int(ceil(left)))]
			hud.dots = []
			for r in runners:
				if not r.is_player:
					hud.dots.append([clampf(-r.position.z / course.length, 0, 1), Ruebling.COLORS[r.get_meta("entry").look.color], false])
			hud.dots.append([clampf(-player.position.z / course.length, 0, 1), Ruebling.COLORS[look.color], true])
			hud.berries = bank + round_berries
			if player.finished or ranking.size() >= course.quota:
				end_round()
			elif left <= 0.0:
				end_round(true)
		S.RESULT:
			if state_t < 2.5:
				sim(dt)
	_events()
	for r in runners:
		r.animate(dt, course)

func _process(dt: float) -> void:
	if course == null or autotest:
		return
	var vs := get_viewport().get_visible_rect().size
	var portrait := vs.y > vs.x
	cam.keep_aspect = Camera3D.KEEP_WIDTH if portrait else Camera3D.KEEP_HEIGHT
	var base_fov := 58.0 if portrait else 66.0
	var p := player.position
	var speed := 0.0
	scenery.animate(course.t)
	if state == S.MENU:
		var off := Vector3(0, 2.6, 6.5) if portrait else Vector3(0, 2.0, 4.6)
		cam.position = p + off
		cam.look_at(p + (Vector3(0, -3.9, 0) if portrait else Vector3(-2.9, 0.8, 0)))
		cam.fov = base_fov
		cam_focus = p
	elif state == S.INTRO:
		var k := smoothstep(0.0, 1.0, state_t / 5.5)
		cam.position = _catmull(intro_points, k)
		var ahead := Vector3(0, course.goal_y + 2, minf(cam.position.z - 30.0, -20.0))
		cam.look_at(ahead.lerp(p + Vector3(0, 1, -5), k * k * k))
		cam.fov = base_fov
		cam_focus = p
	else:
		var l := hud.take_look()
		if l.length() > 0.5:
			look_idle = 0.0
			cam_yaw = wrapf(cam_yaw - l.x * 0.0065, -PI, PI)
			cam_pitch = clampf(cam_pitch + l.y * 0.004, 0.1, 1.15)
		else:
			look_idle += dt
		if Input.is_physical_key_pressed(KEY_Q):
			cam_yaw += 2.2 * dt
			look_idle = 0.0
		if Input.is_physical_key_pressed(KEY_R):
			cam_yaw -= 2.2 * dt
			look_idle = 0.0
		var hv := Vector2(player.vel.x, player.vel.z)
		# Nach kurzer Ruhe dreht die Kamera sanft in Laufrichtung zurück.
		if look_idle > 1.8 and hv.y < -1.5:
			cam_yaw = lerp_angle(cam_yaw, clampf(-hv.x * 0.03, -0.3, 0.3), 1.0 - exp(-1.6 * dt))
			cam_pitch = lerpf(cam_pitch, 0.48, 1.0 - exp(-0.8 * dt))
		# Vorausschauen, in der Höhe träger folgen als seitlich.
		var goal := p + Vector3(player.vel.x, 0, player.vel.z) * 0.16
		goal.y = maxf(p.y, -0.6)
		cam_focus.x = lerpf(cam_focus.x, goal.x, 1.0 - exp(-9.0 * dt))
		cam_focus.z = lerpf(cam_focus.z, goal.z, 1.0 - exp(-11.0 * dt))
		cam_focus.y = lerpf(cam_focus.y, goal.y, 1.0 - exp(-(3.5 if goal.y > cam_focus.y else 7.0) * dt))
		speed = clampf((hv.length() - 5.0) / 10.0, 0.0, 1.0)
		var dist := (11.5 if portrait else 8.8) + speed * 2.5 + clampf(p.y - cam_focus.y, 0.0, 4.0) * 0.5
		var flat := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
		var target := cam_focus + Vector3(0, 1.0, 0)
		var want := target + flat * cos(cam_pitch) * dist + Vector3(0, sin(cam_pitch) * dist, 0)
		var free := course.view_free(target, want)
		# Schnell heranrücken, wenn etwas im Weg ist, langsam wieder heraus.
		cam_free = lerpf(cam_free, free, 1.0 - exp(-(14.0 if free < cam_free else 3.0) * dt))
		cam.position = target.lerp(want, maxf(0.3, cam_free - 0.03))
		cam.look_at(target - flat * 2.5)
		cam.fov = lerpf(cam.fov, base_fov + speed * 16.0, 1.0 - exp(-5.0 * dt))
	shake = maxf(0.0, shake - dt)
	cam.h_offset = randf_range(-1, 1) * shake * 0.45
	cam.v_offset = randf_range(-1, 1) * shake * 0.45
	scenery.update_mirror(cam)
	hud.post_mat.set_shader_parameter("speed", speed)
	hud.post_mat.set_shader_parameter("aspect", vs.x / vs.y)

# ---------- Tests ----------
func _run_autotest() -> void:
	var fails := 0
	for trial in 3:
		new_show()
		for i in ROUNDS:
			round_i = i
			load_round()
			var first := -1.0
			var player_t := -1.0
			var rescued := 0
			var falls := 0
			while clock < course.time_limit and ranking.size() < runners.size():
				sim(1.0 / 60.0)
				if first < 0.0 and ranking.size() > 0:
					first = clock
				if player_t < 0.0 and player.finished:
					player_t = clock
				for r in runners:
					falls += r.events.count("splash")
					rescued += 1 if (r.stuck == 0.0 and r.fails == 1 and int(clock * 60) % 60 == 0) else 0
					r.events.clear()
				course.effects.clear()
			print("lauf %d %-16s %4dm  Ziel %2d/20 (quote %d)  erster %.0fs  testfigur %.0fs  ende %.0fs  stürze %d" % [trial, course.title, int(course.length), ranking.size(), course.quota, first, player_t, clock, falls])
			if ranking.size() < course.quota:
				fails += 1
			var hang := {}
			for r in runners:
				if not r.finished:
					var seg = course.seg_at(r.position.z)
					var k: String = seg.get_script().resource_path + str(seg.index) if seg else "?"
					hang[seg.index if seg else -1] = hang.get(seg.index if seg else -1, 0) + 1
			if not hang.is_empty():
				print("   unterwegs je Abschnitt: ", hang)
	print("AUTOTEST fertig, problematische Runden: ", fails)
	get_tree().quit()

func _run_shots() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_absolute(dir)
	show_menu()
	await _wait(1.0)
	_save(dir + "/0_menu.png")
	var from := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = int(a.substr(7))
	for i in range(from, shot_rounds):
		round_i = i
		start_round()
		if i == 0:
			await _wait(2.0)
			_save(dir + "/intro.png")
		state = S.COUNT
		state_t = 2.0
		hud.playing = true
		var k := 0
		for wait in [3.0, 4.0, 5.0, 6.0]:
			await _wait(wait)
			_save(dir + "/%d_%d.png" % [i + 1, k])
			k += 1
			if state != S.PLAY:
				break
	get_tree().quit()

func _wait(s: float) -> void:
	# Nur die letzten Bilder zeichnen (braucht --fixed-fps).
	var t := 0.0
	while t < s:
		RenderingServer.render_loop_enabled = t > s - 0.1
		await get_tree().physics_frame
		t += 1.0 / 60.0
	await get_tree().process_frame
	await get_tree().process_frame

func _save(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("draws ", path.get_file(), " ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prim ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
