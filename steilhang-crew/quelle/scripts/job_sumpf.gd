extends Einsatz
## Sumpfbergung: versunkene Urholzstämme orten, abtauchen, anketten, mit der Winde heben.

var boot := Vector2(0, 14)
var boot_w := 0.0
var boot_v := 0.0
var phase := "boot"        # boot, tauchen, winde
var taucher := Vector3(0, -0.5, 0)
var luft := 1.0
var ziel := -1             # angeketteter Stamm
var hub := 0.0             # 0..1
var sog := 1.0             # Schlamm hält fest
var last := 0.0            # Windenzug 0..1
var staemme: Array = []    # {p: Vector3, masse, netz, weg}
var geborgen := 0
var kroko := Vector2(34, -30)
var kroko_t := 0.0
var bootn: Node3D
var taucher_n: Node3D
var kroko_n: Node3D
var kette: MeshInstance3D
var wasser_stoff: ShaderMaterial
var ringe: Array = []

func baue() -> void:
	rest = 170.0
	licht(Color(0.55, 0.62, 0.52), 40.0, 220.0)
	var hoehe := func(x: float, z: float) -> float:
		var d := Vector2(x, z).length()
		return -7.0 + smoothstep(34.0, 52.0, d) * 8.6 + sin(x * 0.2) * cos(z * 0.17) * 0.6
	gelaende(hoehe, -80, 80, -80, 70, 2.5).set_shader_parameter("schlamm", 1.0)
	fernberge(Vector3.ZERO, 420.0, 40.0)
	var orte := []
	for i in 700:
		var w := zufall.randf() * TAU
		var r := zufall.randf_range(46, 75)
		orte.append(Vector3(cos(w) * r, float(hoehe.call(cos(w) * r, sin(w) * r)) - 0.2, sin(w) * r))
	Bau.wald(self, orte, 31, 0.8, 1.4, func(o: Vector3): return Vector2(o.x, o.z).length() < 58.0)
	# Schilf am Ufer und im flachen Wasser, Seerosen
	var schilf := []
	var rosen := []
	for i in 900:
		var w := zufall.randf() * TAU
		var r := zufall.randf_range(36, 50)
		schilf.append(Vector3(cos(w) * r, maxf(-0.15, float(hoehe.call(cos(w) * r, sin(w) * r))), sin(w) * r))
	for i in 160:
		var w := zufall.randf() * TAU
		var r := zufall.randf_range(24, 37)
		rosen.append(Vector3(cos(w) * r, 0.03, sin(w) * r))
	Bau.pflanzen(self, "buschel", schilf, 1.3, 2.1, 8)
	var blatt := Bau.muster(Color(0.35, 0.55, 0.22), "schuppen", 1.2, 0.5)
	for o in rosen:
		Bau.teil(self, Bau.zylinder(zufall.randf_range(0.25, 0.6), 0.02, 10), blatt, o)
	for p in [[-24, -6], [16, -26], [27, 16]]:
		var t := Bau.stamm(self, 7.0, 0.4, Vector3(p[0], 0.05, p[1]))
		t.rotation = Vector3(0, zufall.randf() * PI, 0.06)
	# tote Zypressen im Wasser
	var holzgrau := Bau.rinde(0.5, 7.0, Color(0.85, 0.82, 0.78))
	for i in 34:
		var w := zufall.randf() * TAU
		var r := zufall.randf_range(29, 42)
		var p := Vector3(cos(w) * r, -3.0, sin(w) * r)
		var h := zufall.randf_range(5.0, 10.0)
		Bau.teil(self, Bau.zylinder(0.8, h, 8, 0.2), holzgrau, p + Vector3(0, h / 2.0, 0))
		for k in 3:
			var a := zufall.randf() * TAU
			var y := h * (0.6 + k * 0.13)
			Bau.rohr(self, p + Vector3(0, y, 0), p + Vector3(cos(a) * 2.0, y + 1.0, sin(a) * 2.0), 0.09, holzgrau, 5)
	var q := PlaneMesh.new()
	q.size = Vector2(200, 200)
	wasser_stoff = ShaderMaterial.new()
	wasser_stoff.shader = preload("res://shader/sumpf.gdshader")
	wasser_stoff.set_shader_parameter("wellen", Bau.rausch(0.025, true, 33))
	Bau.teil(self, q, wasser_stoff, Vector3.ZERO)
	for p in [[-14, -4, 1.0], [10, -12, 1.4], [18, 6, 1.0], [-20, 12, 1.8], [-4, -22, 1.6], [6, 20, 1.2]]:
		var netz := Bau.stamm(self, 6.0, 0.45 + p[2] * 0.12)
		var ort := Vector3(p[0] + zufall.randf_range(-2, 2), -6.2, p[1] + zufall.randf_range(-2, 2))
		netz.position = ort
		netz.rotation.y = zufall.randf() * PI
		staemme.append({"p": ort, "masse": float(p[2]), "netz": netz, "weg": false})
		# Blasen verraten die Stelle auf dem Echolot
		var ring := TorusMesh.new()
		ring.inner_radius = 0.9
		ring.outer_radius = 1.05
		var r := Bau.teil(self, ring, Bau.stoff(Color(0.6, 0.95, 0.7), 0.3), Vector3(ort.x, 0.06, ort.z))
		ringe.append(r)
	# Bergungsboot mit A-Bock und Winde
	bootn = Bau.knoten(self)
	var rumpf := Bau.lack(Color(0.18, 0.3, 0.34))
	Bau.kiste(bootn, Vector3(3.2, 0.7, 6.4), rumpf, Vector3(0, 0.25, 0.3), Vector3.ZERO, 0.25)
	Bau.kiste(bootn, Vector3(2.4, 0.6, 1.4), rumpf, Vector3(0, 0.3, -3.3), Vector3.ZERO, 0.28)
	Bau.kiste(bootn, Vector3(2.7, 0.12, 5.4), Bau.muster(Color.WHITE, "bretter", 1.6, 0.85), Vector3(0, 0.62, 0.3))
	for i in 8:
		Bau.kiste(bootn, Vector3(2.6, 0.04, 0.02), Bau.dunkel(), Vector3(0, 0.69, -2.0 + i * 0.66), Vector3.ZERO, 0.005)
	for s in [-1.0, 1.0]:
		for z in [-2.0, 0.0, 2.0]:
			var reifen := TorusMesh.new()
			reifen.inner_radius = 0.18
			reifen.outer_radius = 0.34
			Bau.teil(bootn, reifen, Bau.dunkel(), Vector3(s * 1.68, 0.3, z), Vector3(0, 0, PI / 2))
			Bau.rohr(bootn, Vector3(s * 1.5, 0.6, z), Vector3(s * 1.5, 1.3, z), 0.03, Bau.stahl(), 6)
		Bau.rohr(bootn, Vector3(s * 1.5, 1.3, -2.0), Vector3(s * 1.5, 1.3, 2.0), 0.03, Bau.stahl(), 6)
	for s in [-1.0, 1.0]:
		Bau.rohr(bootn, Vector3(s * 1.4, 0.6, -1.4), Vector3(0, 3.6, -3.4), 0.12, Bau.lack(Color(0.9, 0.55, 0.03)))
	Bau.teil(bootn, Bau.zylinder(0.45, 1.3, 14), Bau.stahl(), Vector3(0, 1.0, -0.8), Vector3(0, 0, PI / 2))
	Bau.kiste(bootn, Vector3(0.8, 0.8, 1.0), Bau.dunkel(), Vector3(0, 0.9, 2.9), Vector3.ZERO, 0.2)
	Bau.arbeiter(bootn, Vector3(0.7, 0.68, 1.6), Color(0.9, 0.3, 0.05), Color(0.9, 0.9, 0.9))
	kette = Bau.seil(self, 0.08)
	taucher_n = Bau.knoten(self)
	var t := Bau.arbeiter(taucher_n, Vector3(0, -0.9, 0), Color(0.05, 0.05, 0.06), Color(0.9, 0.8, 0.1))
	t.name = "koerper"
	Bau.teil(taucher_n, Bau.zylinder(0.18, 0.7, 12), Bau.stoff(Color(0.95, 0.85, 0.1), 0.4, 0.5), Vector3(0, 0.3, 0.28))
	var lampe := OmniLight3D.new()
	lampe.light_color = Color(1.0, 0.95, 0.75)
	lampe.light_energy = 2.5
	lampe.omni_range = 9.0
	lampe.position = Vector3(0, 0.5, -1.0)
	taucher_n.add_child(lampe)
	# Alligator
	kroko_n = Bau.knoten(self)
	var gruen := Bau.muster(Color.WHITE, "schuppen", 0.9, 0.45)
	var bauch := Bau.muster(Color(1.6, 1.5, 0.9), "schuppen", 0.7, 0.6)
	Bau.kapsel(kroko_n, Vector3(0, 0, -0.7), Vector3(0, 0, 0.8), 0.45, gruen).scale.z = 0.7
	Bau.kapsel(kroko_n, Vector3(0, -0.12, -0.6), Vector3(0, -0.12, 0.7), 0.34, bauch)
	Bau.ball(kroko_n, 0.34, gruen, Vector3(0, 0.02, -1.25), Vector3(1.0, 0.65, 1.1))
	Bau.kapsel(kroko_n, Vector3(0, 0.02, -1.45), Vector3(0, -0.02, -2.25), 0.17, gruen)
	Bau.kapsel(kroko_n, Vector3(0, -0.13, -1.4), Vector3(0, -0.15, -2.15), 0.12, bauch)
	for k in 5:
		var z0 := 1.0 + k * 0.5
		Bau.kapsel(kroko_n, Vector3(sin(k * 0.9) * 0.18, 0, z0), Vector3(sin((k + 1) * 0.9) * 0.18, 0, z0 + 0.5), 0.28 - k * 0.048, gruen)
	for s in [-1.0, 1.0]:
		Bau.ball(kroko_n, 0.13, gruen, Vector3(s * 0.2, 0.22, -1.3))
		Bau.ball(kroko_n, 0.075, Bau.stoff(Color(0.95, 0.75, 0.05), 0.2, 0.3), Vector3(s * 0.22, 0.29, -1.37))
		Bau.ball(kroko_n, 0.045, gruen, Vector3(s * 0.08, 0.11, -2.3))
		for i in 7:
			Bau.teil(kroko_n, Bau.zylinder(0.025, 0.08, 5, 0.002), Bau.muster(Color(0.95, 0.92, 0.8), "stoff", 1.0, 0.4), Vector3(s * 0.14, -0.1, -1.6 - i * 0.1), Vector3(PI, 0, 0))
		for z in [-0.65, 0.75]:
			Bau.kapsel(kroko_n, Vector3(s * 0.35, -0.05, z), Vector3(s * 0.75, -0.25, z - 0.1), 0.13, gruen)
			Bau.ball(kroko_n, 0.14, gruen, Vector3(s * 0.8, -0.28, z - 0.2), Vector3(1, 0.4, 1.4))
	for i in 12:
		for s in [-1.0, 1.0]:
			Bau.teil(kroko_n, Bau.zylinder(0.07, 0.14, 4, 0.004), gruen, Vector3(s * 0.11, 0.42 - absf(i - 5) * 0.018, -0.9 + i * 0.22))
	Bau.verschmelze(kroko_n)

func _bug() -> Vector3:
	return Vector3(boot.x - sin(boot_w) * 3.4, 3.4, boot.y - cos(boot_w) * 3.4)

func schritt(dt: float, e: Eingabe) -> void:
	kroko_t += dt
	match phase:
		"boot":
			boot_w -= e.stick.x * 1.2 * dt * clampf(absf(boot_v) / 2.0 + 0.3, 0.0, 1.0)
			boot_v = move_toward(boot_v, e.stick.y * (8.0 + stufe), 4.0 * dt)
			boot += Vector2(-sin(boot_w), -cos(boot_w)) * boot_v * dt
			if boot.length() > 30.0:
				boot = boot.normalized() * 30.0
				boot_v *= 0.5
			if e.a_neu:
				phase = "tauchen"
				taucher = Vector3(boot.x, -0.6, boot.y)
				boot_v = 0.0
				ton("platsch")
		"tauchen":
			var tauch := (1.0 if e.c else 0.0) - (1.0 if e.b else 0.0)
			taucher += Vector3(e.stick.x, -tauch * 0.9, -e.stick.y) * 3.8 * dt
			taucher.y = clampf(taucher.y, -5.8, -0.6)
			var weg := Vector2(taucher.x - boot.x, taucher.z - boot.y)
			if weg.length() > 14.0:
				weg = weg.normalized() * 14.0
				taucher.x = boot.x + weg.x
				taucher.z = boot.y + weg.y
			var tief := clampf(-taucher.y / 6.0, 0.0, 1.0)
			luft = clampf(luft - dt * (0.02 + tief * 0.022) / (1.0 + stufe * 0.3), 0.0, 1.0)
			# Der Alligator kommt näher, solange jemand im Wasser ist
			var zu := Vector2(taucher.x, taucher.z) - kroko
			kroko += zu.normalized() * minf(zu.length(), (1.5 + kroko_t * 0.02) * dt)
			if zu.length() < 1.6:
				schaden_nehmen(0.2)
				luft *= 0.6
				melde("Alligator! Raus aus dem Wasser!", 1.8)
				ton("krach", -8.0)
				_auftauchen()
				kroko = Vector2(34, -30)
			if luft <= 0.0:
				schaden_nehmen(0.3)
				melde("Keine Luft mehr – Notaufstieg!", 2.0)
				_auftauchen()
			if e.a_neu:
				var i := _naechster()
				if i >= 0:
					ziel = i
					ton("klack")
					_auftauchen()
					phase = "winde"
					hub = 0.0
					sog = 1.0
					last = 0.0
					boot = Vector2(staemme[i].p.x, staemme[i].p.z + 3.4)
					boot_w = 0.0
					melde("Kette sitzt! Jetzt mit Gefühl winden", 2.0)
				elif taucher.y > -1.0:
					_auftauchen()
		"winde":
			var s: Dictionary = staemme[ziel]
			var soll: float = 0.0
			if e.a:
				soll = s.masse * 0.3 + sog * 0.62 + 0.1
			last = move_toward(last, soll, (0.55 if soll > last else 1.6) * dt)
			if e.a and last < 0.92:
				sog = maxf(0.0, sog - dt * 0.55)
				hub = minf(1.0, hub + dt * (0.16 + stufe * 0.02) / s.masse * (1.0 - sog * 0.9))
			var grenze := 1.0 + stufe * 0.12
			if last > grenze:
				schaden_nehmen(0.2)
				melde("Kette gerissen!", 2.0)
				ton("krach")
				ziel = -1
				phase = "boot"
				return
			s.p.y = lerpf(-6.2, -0.1, hub)
			if hub >= 1.0:
				s.weg = true
				geborgen += 1
				holz += s.masse * 4.5
				melde("Urholz geborgen: +%.1f fm" % (s.masse * 4.5))
				ton("platsch")
				ziel = -1
				phase = "boot"
				if geborgen >= 4:
					ende("Schleppzug voll!")
	if phase != "tauchen":
		luft = minf(1.0, luft + dt * 0.15)
		kroko = kroko.move_toward(Vector2(34, -30).rotated(kroko_t * 0.05), 2.0 * dt)

func _auftauchen() -> void:
	phase = "boot"
	ton("platsch", -6.0)

func _naechster() -> int:
	for i in staemme.size():
		var s: Dictionary = staemme[i]
		if not s.weg and taucher.distance_to(s.p) < 2.6:
			return i
	return -1

func sterne() -> int:
	return clampi((1 if geborgen >= 1 else 0) + (1 if geborgen >= 3 else 0) + (1 if geborgen >= 4 and schaden < 0.01 else 0), 0, 3)

func aktualisiere(dt: float) -> void:
	var wackel := sin(zeit * 1.7) * 0.05
	var kipp := -last * 0.12 if phase == "winde" else 0.0
	bootn.transform = Transform3D(Basis(Vector3.UP, boot_w) * Basis(Vector3.RIGHT, kipp + wackel * 0.3), Vector3(boot.x, wackel, boot.y))
	taucher_n.visible = phase == "tauchen"
	taucher_n.position = taucher
	taucher_n.rotation = Vector3(-1.2, 0, 0)
	for i in staemme.size():
		var s: Dictionary = staemme[i]
		s.netz.position = s.p
		ringe[i].visible = not s.weg and phase == "boot"
		ringe[i].scale = Vector3.ONE * (0.6 + fmod(zeit * 0.6 + i * 0.3, 1.0))
		if s.weg:
			# im Schlepp hinter dem Boot
			var nr := 0
			for k in i:
				nr += 1 if staemme[k].weg else 0
			s.netz.position = Vector3(boot.x + sin(boot_w) * (5.0 + nr * 1.3), -0.15, boot.y + cos(boot_w) * (5.0 + nr * 1.3))
			s.netz.rotation.y = boot_w
	kette.visible = phase == "winde"
	if phase == "winde":
		Bau.spanne(kette, _bug(), staemme[ziel].p)
	kroko_n.position = Vector3(kroko.x, -0.05 if phase != "tauchen" else maxf(taucher.y, -3.0), kroko.y)
	var blickr := Vector2(taucher.x, taucher.z) - kroko if phase == "tauchen" else Vector2(1, 0).rotated(kroko_t * 0.05 + 1.6)
	kroko_n.rotation.y = atan2(-blickr.x, -blickr.y)
	wasser_stoff.set_shader_parameter("klar", 1.0 if phase == "tauchen" else (0.45 if phase == "winde" else 0.12))
	if phase == "tauchen":
		var k := Vector3(taucher.x, 0, taucher.z)
		folge(k + Vector3(0, 11, 9), taucher, dt)
		hinweis = "Stick: schwimmen · RUNTER/HOCH · KETTE am Stamm (oben: zurück ins Boot)"
	else:
		var h := Vector3(sin(boot_w), 0, cos(boot_w))
		var b := Vector3(boot.x, 0, boot.y)
		if phase == "winde":
			folge(b + Vector3(12, 9, 6), b + Vector3(0, -1.5, -3.0), dt)
			hinweis = "WINDE halten, bei roter Anzeige kurz loslassen: der Schlamm saugt fest"
		else:
			folge(b + h * 13.0 + Vector3(0, 9, 0), b - h * 5.0, dt, 3.0)
			hinweis = "Stick: Boot fahren · Zu den grünen Echolot-Ringen, dann TAUCHEN"

func anzeige() -> Dictionary:
	var t := ["TAUCHEN", "", ""]
	var balken := [["Luft", luft, Color(0.4, 0.75, 1.0) if luft > 0.3 else Color(0.95, 0.3, 0.2)]]
	if phase == "tauchen":
		t = ["KETTE", "HOCH", "RUNTER"]
		balken.append(["Alligator", clampf(1.0 - (Vector2(taucher.x, taucher.z).distance_to(kroko) - 2.0) / 30.0, 0, 1), Color(0.9, 0.5, 0.2)])
	elif phase == "winde":
		t = ["WINDE", "", ""]
		balken = [["Kettenzug", clampf(last, 0, 1), Color(0.35, 0.85, 0.4) if last < 0.85 else Color(0.95, 0.3, 0.2)], ["Gehoben", hub, Color(0.95, 0.7, 0.2)]]
	return {"tasten": t, "balken": balken, "ziel": "Geborgen %d/4" % geborgen}

func auto() -> Eingabe:
	var e := Eingabe.new()
	var z := -1
	for i in staemme.size():
		if not staemme[i].weg:
			z = i
			break
	if phase == "boot":
		var p := Vector2(staemme[z].p.x, staemme[z].p.z)
		var d := p - boot
		var w := atan2(-d.x, -d.y)
		var dw := wrapf(w - boot_w, -PI, PI)
		if d.length() > 6.0:
			e.stick.x = clampf(-dw * 2.0, -1, 1)
			e.stick.y = 0.8 if absf(dw) < 0.7 else 0.25
		else:
			e.a_neu = luft > 0.95
	elif phase == "tauchen":
		var d: Vector3 = staemme[z].p - taucher
		var f := Vector2(d.x, -d.z) * 0.5
		e.stick = f.limit_length(1.0)
		e.c = d.y < -0.5
		e.a_neu = _naechster() >= 0
	else:
		e.a = last < 0.86 or (hub > 0.0 and sog <= 0.05)
		if last > 0.9:
			e.a = false
	return e
