extends Node3D

enum S {MENU, INTRO, COUNT, PLAY, RESULT}

const BOT_NAMES := ["Berta", "Kalle", "Mimi", "Ole", "Pia", "Rudi", "Suse", "Toni", "Uwe", "Fritzi", "Jupp"]
const SHIRTS := [Color(0.9, 0.22, 0.2), Color(0.12, 0.55, 0.85), Color(0.2, 0.68, 0.3), Color(0.98, 0.72, 0.1), Color(0.6, 0.3, 0.8), Color(0.95, 0.45, 0.65)]
const PANTS := [Color(0.15, 0.18, 0.4), Color(0.25, 0.22, 0.22), Color(0.85, 0.82, 0.72), Color(0.55, 0.12, 0.2)]
const SKINS := [Color(1.0, 0.82, 0.68), Color(0.9, 0.66, 0.46), Color(0.66, 0.44, 0.28), Color(0.42, 0.27, 0.18)]
const HATS := ["Haare", "Helm", "Partyhut", "Stirnband", "Ohren"]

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
var look := {"shirt": 0, "pants": 0, "skin": 0, "hat": 1}
var clock := 0.0
var state_t := 0.0
var shake := 0.0
var jump_buffer := 0.0
var high := true
var last_count := 0
var intro_points: Array = []
var autotest := false
var shots := false
var shot_rounds := Courses.COUNT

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
	cam.far = 260.0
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
func _player_look(l: Dictionary) -> Dictionary:
	return {"shirt": SHIRTS[l.shirt], "pants": PANTS[l.pants], "skin": SKINS[l.skin], "hat": l.hat, "hat_color": SHIRTS[(l.shirt + 3) % SHIRTS.size()]}

func new_show() -> void:
	field = [{"name": "Du", "look": _player_look(look), "skill": 0.85, "player": true}]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for n in BOT_NAMES:
		var l := {"shirt": rng.randi() % SHIRTS.size(), "pants": rng.randi() % PANTS.size(), "skin": rng.randi() % SKINS.size(), "hat": rng.randi() % HATS.size()}
		field.append({"name": n, "look": _player_look(l), "skill": rng.randf_range(0.45, 0.95), "player": false})
	round_i = 0

func load_round() -> void:
	if course:
		for n in [course, scenery]:
			remove_child(n)
			n.queue_free()
	course = Courses.create(round_i)
	course.rng.randomize()
	add_child(course)
	course.build()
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
		r.delay = 0.0 if f.player else randf_range(0.2, 0.6) + (1.0 - f.skill) * 2.0
		runners.append(r)
		if f.player:
			player = r
			var tag := Label3D.new()
			tag.text = "DU"
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.font_size = 64
			tag.outline_size = 16
			tag.pixel_size = 0.006
			tag.modulate = Color(1.0, 0.85, 0.3)
			tag.position.y = 2.6
			r.add_child(tag)
		i += 1
	clock = 0.0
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
		fx.muted = not fx.muted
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
	hud.title("Stürm die Burg. Bleib trocken.", 26, Color.WHITE)
	var items := [["Trikot", "shirt", SHIRTS.size()], ["Hose", "pants", PANTS.size()], ["Haut", "skin", SKINS.size()], ["Kopf", "hat", HATS.size()]]
	var h: HBoxContainer
	for i in items.size():
		if i % 2 == 0:
			h = hud.row()
		var it: Array = items[i]
		var label: String = it[0]
		if it[1] == "hat":
			label = HATS[look.hat]
		var col := Color(0.32, 0.25, 0.45)
		var b := hud.button(label, _cycle.bind(it[1], it[2]), 30, col)
		b.custom_minimum_size = Vector2(230, 70)
		h.add_child(b)
		if it[1] != "hat":
			var sw := ColorRect.new()
			sw.color = [SHIRTS, PANTS, SKINS][i][look[it[1]]]
			sw.custom_minimum_size = Vector2(46, 8)
			sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sw.position = Vector2(12, 56)
			sw.size = Vector2(46, 8)
			b.add_child(sw)
	var go := hud.button("LOS GEHT'S", start_show, 46)
	go.custom_minimum_size = Vector2(470, 100)
	hud.box.add_child(go)
	hud.title("Handy: links wischen zum Laufen, rechts Sprung und Hecht\nPC: WASD, Leertaste, Shift", 20, Color(0.85, 0.8, 0.95))
	hud.panel.show()

func _cycle(key: String, n: int) -> void:
	look[key] = (look[key] + 1) % n
	field[0].look = _player_look(look)
	player.setup(field[0].look)
	_save_look()
	_menu_panel()

func _save_look() -> void:
	var f := FileAccess.open("user://krawallburg-figur.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(look))

func _load_look() -> void:
	if not FileAccess.file_exists("user://krawallburg-figur.json"):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string("user://krawallburg-figur.json"))
	if d is Dictionary:
		var sizes := {"shirt": SHIRTS.size(), "pants": PANTS.size(), "skin": SKINS.size(), "hat": HATS.size()}
		for k in sizes:
			look[k] = clampi(int(d.get(k, look[k])), 0, sizes[k] - 1)

# ---------- Ablauf ----------
func start_show() -> void:
	field[0].look = _player_look(look)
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
	intro_points = [Vector3(4, 16, -l - 6), Vector3(-7, course.goal_y + 9, -l * 0.7), Vector3(7, 9, -l * 0.3), s + Vector3(0, 5.5, 8.5)]
	hud.top.text = "Runde %d von %d\n%s\n%s\n%d von %d kommen weiter" % [round_i + 1, Courses.COUNT, course.title, course.hint, course.quota, field.size()]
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
	if ok and round_i == Courses.COUNT - 1:
		hud.title("BURGKÖNIG!", 72)
		hud.title("Du hast die Krone erobert.", 30, Color.WHITE)
		hud.box.add_child(hud.button("Neue Show", show_menu, 40))
		fx.play("win")
		fx.confetti(player.position + Vector3(0, 2, 0))
	elif ok:
		hud.title("WEITER!", 72, Color(0.5, 1.0, 0.5))
		hud.title("Platz %d in %.1f Sekunden" % [place, clock], 30, Color.WHITE)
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
	for r in runners:
		if not r.is_player or autotest or shots:
			if r.finished:
				r.cmd.move = Vector2.ZERO
			elif r.drown <= 0.0 and r.stun <= 0.0 and clock >= r.delay:
				course.bot(r, dt)
		r.step(dt, course)
		if r.drown <= 0.0:
			course.interact(r)
			course.update_checkpoint(r)
			if not r.finished and course.has_finished(r):
				r.finished = true
				ranking.append(r)
	# Figuren schieben sich gegenseitig weg.
	for i in runners.size():
		var a: Runner = runners[i]
		for j in range(i + 1, runners.size()):
			var b: Runner = runners[j]
			var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var l := d.length()
			if l < 0.7 and l > 0.001 and absf(a.position.y - b.position.y) < 1.2 and a.drown <= 0.0 and b.drown <= 0.0:
				var push := d / l * (0.7 - l) * 0.3
				a.position.x -= push.x
				a.position.z -= push.y
				b.position.x += push.x
				b.position.z += push.y

func _events() -> void:
	for r in runners:
		for e in r.events:
			var mine: bool = r.is_player
			var p: Vector3 = r.position
			match e:
				"jump":
					fx.burst(p + Vector3(0, 0.1, 0), Color(0.85, 0.7, 0.5), 6, 2.0, 0.1, 0.4)
				"land":
					fx.burst(p + Vector3(0, 0.1, 0), Color(0.85, 0.7, 0.5), 10, 3.0, 0.14, 0.5)
				"hit":
					fx.burst(p + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.3), 14, 6.0, 0.12, 0.6, 2.5)
					if mine:
						shake = 0.45
				"splash":
					fx.burst(Vector3(p.x, Course.WATER_Y, p.z), Color(0.75, 0.95, 1.0), 40, 9.0, 0.2, 0.9, 0.3)
					if mine:
						shake = 0.25
			if mine:
				fx.play(e)
		r.events.clear()
	for e in course.effects:
		var near: float = e[1].distance_to(player.position)
		if e[0] == "break":
			fx.burst(e[1], Color(0.95, 0.85, 0.65), 36, 7.0, 0.3, 1.0)
		elif e[0] == "dust":
			fx.burst(e[1], Color(0.8, 0.65, 0.45), 10, 3.0, 0.18, 0.6)
		if near < 9.0 and e[0] != "dust":
			fx.play(e[0])
			if e[0] == "break":
				shake = maxf(shake, 0.15)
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
			if state_t > 3.6 or (state_t > 0.5 and (hud.jump_pressed or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))):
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
			var m := hud.move_input()
			if hud.jump_pressed:
				jump_buffer = 0.15
				hud.jump_pressed = false
			jump_buffer -= dt
			if not shots:
				player.cmd.move = m
				player.cmd.jump = jump_buffer > 0.0
				player.cmd.dive = hud.dive_pressed
			hud.dive_pressed = false
			sim(dt)
			var left := course.time_limit - clock
			hud.top.text = "%s\nIm Ziel: %d/%d    Zeit: %d" % [course.title, ranking.size(), course.quota, maxi(0, int(ceil(left)))]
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
	var base_fov := 55.0 if portrait else 62.0
	var p := player.position
	var speed := 0.0
	if state == S.MENU:
		var off := Vector3(0, 3.0, 9.0) if portrait else Vector3(0, 2.4, 5.5)
		cam.position = p + off
		# Figur über bzw. neben dem Menü zeigen.
		cam.look_at(p + (Vector3(0, -5.8, 0) if portrait else Vector3(-3.9, 0.9, 0)))
		cam.fov = base_fov
	elif state == S.INTRO:
		var k := smoothstep(0.0, 1.0, state_t / 3.6)
		cam.position = _catmull(intro_points, k)
		var look_from := Vector3(0, course.goal_y + 2, -course.length - 8)
		cam.look_at(look_from.lerp(p + Vector3(0, 1, -5), k * k))
		cam.fov = base_fov
	else:
		var h := maxf(p.y, -0.5)
		var goal := Vector3(p.x * 0.7, h + (7.2 if portrait else 5.2), p.z + (10.0 if portrait else 8.2))
		cam.position = cam.position.lerp(goal, 1.0 - exp(-6.0 * dt))
		cam.look_at(Vector3(lerpf(cam.position.x, p.x, 0.5), h + 0.8, p.z - 4.5))
		speed = clampf((Vector2(player.vel.x, player.vel.z).length() - 4.0) / 5.5, 0.0, 1.0)
		cam.fov = lerpf(cam.fov, base_fov + speed * 9.0, 1.0 - exp(-5.0 * dt))
	shake = maxf(0.0, shake - dt)
	cam.h_offset = randf_range(-1, 1) * shake * 0.5
	cam.v_offset = randf_range(-1, 1) * shake * 0.5
	if scenery:
		scenery.update_mirror(cam)
	hud.post_mat.set_shader_parameter("speed", maxf(0.0, speed - 0.5) * 2.0)
	hud.post_mat.set_shader_parameter("aspect", vs.x / vs.y)

# ---------- Tests ----------
func _run_autotest() -> void:
	new_show()
	var fails := 0
	for trial in 4:
		for i in Courses.COUNT:
			round_i = i
			load_round()
			var first := -1.0
			var player_t := -1.0
			while clock < 150.0 and ranking.size() < runners.size():
				sim(1.0 / 60.0)
				if first < 0.0 and ranking.size() > 0:
					first = clock
				if player_t < 0.0 and player.finished:
					player_t = clock
				for r in runners:
					r.events.clear()
				course.effects.clear()
			var quota_t := clock
			print("lauf %d  %-18s im Ziel %2d/12  erster %.1fs  testfigur %.1fs  ende %.1fs" % [trial, course.title, ranking.size(), first, player_t, quota_t])
			if ranking.size() < 9:
				fails += 1
				for r in runners:
					if not r.finished:
						print("   haengt: ", r.position, " skill ", snappedf(r.skill, 0.01))
	print("AUTOTEST fertig, problematische Runden: ", fails)
	get_tree().quit()

func _run_shots() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_absolute(dir)
	show_menu()
	await _wait(1.0)
	_save(dir + "/0_menu.png")
	for i in shot_rounds:
		round_i = i
		start_round()
		if i == 0:
			await _wait(1.6)
			_save(dir + "/intro.png")
		state = S.COUNT
		state_t = 2.0
		await _wait([3.2, 2.6, 3.0, 2.6, 3.0][i])
		_save(dir + "/%d_runde.png" % (i + 1))
		await _wait(2.5)
		_save(dir + "/%d_spaeter.png" % (i + 1))
	get_tree().quit()

func _wait(s: float) -> void:
	var start := state_t
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += 1.0 / 60.0

func _save(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("bild ", ProjectSettings.globalize_path(path))
