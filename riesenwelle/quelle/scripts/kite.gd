class_name Kite
extends RefCounted
## Kitesurf-Physik: Kurs zum Wind, Gleiten, Sprünge, Loops, Ringe.

const G := 11.0
const GRENZE := 420.0

var m: FreiMeer
var x := 0.0
var z := 0.0
var y := 0.0
var psi := 0.0          # Brettrichtung, 0 = +x (halber Wind)
var v := 7.0
var luft := false
var vy := 0.0
var flug := 0.0         # Flugrichtung in der Luft
var laden := 0.0
var lade_vorher := false
var loop_t := 0.0
var loop_war := false
var grab := false
var grab_zeit := 0.0
var drehung := 0.0
var luft_zeit := 0.0
var hoehe_sprung := 0.0
var steigen := 0.0      # Steigrate der Wasseroberfläche
var sturz := 0.0
var zeit := 0.0
var punkte := 0
var mult := 1
var mult_t := 0.0
var am_wind := false
var ringe: Array = []
var perlen: Array = []
var bojen: Array = []
var ereignisse: Array = []
var st := {"spruenge": 0, "ringe": 0, "perlen": 0, "max_hoehe": 0.0, "max_luft": 0.0, "loops": 0}

func _init(meer: FreiMeer) -> void:
	m = meer
	var z_ := RandomNumberGenerator.new()
	z_.seed = 4211
	# die ersten Ringe liegen direkt voraus
	for i in 3:
		ringe.append({"x": 45.0 + i * 55.0, "z": i * 6.0, "h": 4.0 + i, "weg": 0.0})
	while ringe.size() < 18:
		var p := Vector2(z_.randf_range(-320, 320), z_.randf_range(-320, 320))
		if _frei(p, 14.0):
			ringe.append({"x": p.x, "z": p.y, "h": z_.randf_range(3.5, 9.0), "weg": 0.0})
	while perlen.size() < 90:
		var p := Vector2(z_.randf_range(-300, 300), z_.randf_range(-300, 300))
		var r := z_.randf() * TAU
		if _frei(p, 30.0):
			for i in 5:
				perlen.append({"x": p.x + cos(r) * i * 4.0, "z": p.y + sin(r) * i * 4.0, "weg": 0.0})
	while bojen.size() < 22:
		var p := Vector2(z_.randf_range(-350, 350), z_.randf_range(-350, 350))
		if _frei(p, 20.0) and p.length() > 60.0:
			bojen.append(Vector2(p))
	y = m.hoehe(x, z)

func _frei(p: Vector2, abstand: float) -> bool:
	for i in FreiMeer.INSELN:
		if p.distance_to(Vector2(i.x, i.y)) < i.z + abstand:
			return false
	return true

func richtung() -> Vector3:
	return Vector3(cos(psi), 0, sin(psi))

## Vortrieb je nach Kurs: gegen den Wind geht nichts, quer zum Wind am meisten
func kurs_kraft(winkel: float) -> float:
	var a := acos(clampf(-sin(winkel), -1.0, 1.0))
	return smoothstep(0.6, 1.5, a) * (1.0 - 0.3 * smoothstep(2.2, PI, a))

func melde(art: String, t := "") -> void:
	ereignisse.append([art, t])

func schritt(dt: float, e: Eingabe) -> void:
	zeit += dt
	m.t += dt
	mult_t = maxf(0.0, mult_t - dt)
	if mult_t <= 0.0 and not luft:
		mult = 1
	for o in ringe:
		o.weg = maxf(0.0, o.weg - dt)
	for o in perlen:
		o.weg = maxf(0.0, o.weg - dt)
	if sturz > 0.0:
		sturz -= dt
		v = maxf(0.0, v - 14.0 * dt)
		y = m.hoehe(x, z)
		x += cos(psi) * v * dt
		z += sin(psi) * v * dt
		if sturz <= 0.0:
			luft = false
			v = 6.0
			psi = 0.0 if cos(psi) >= 0.0 else PI
		return
	if luft:
		_fliegen(dt, e)
	else:
		_gleiten(dt, e)
	# Rand der Karte: zurücklenken
	if Vector2(x, z).length() > GRENZE and not luft:
		var zur_mitte := atan2(-z, -x)
		psi = rotate_toward(psi, zur_mitte, 2.0 * dt)
		melde("rand", "Hier endet die Karte – es geht zurück")
	_sammeln()

func _gleiten(dt: float, e: Eingabe) -> void:
	psi = wrapf(psi + e.stick.x * 1.8 * dt, -PI, PI)
	var k := kurs_kraft(psi)
	am_wind = k < 0.15
	var g := m.gefaelle(x, z)
	var hang := g.x * cos(psi) + g.y * sin(psi)
	var zug: float = m.d.zug * k * m.boe(x, z) * (1.0 + maxf(0.0, e.stick.y) * 0.25)
	var widerstand := 0.6 + 0.026 * v * v + absf(e.stick.x) * 0.9 + maxf(0.0, -e.stick.y) * 6.0
	if e.a:
		widerstand += 1.0
	v = maxf(1.5, v + (zug - widerstand - 7.0 * hang) * dt)
	x += cos(psi) * v * dt
	z += (sin(psi) * v + 0.5) * dt
	var neu := m.hoehe(x, z)
	var rate := (neu - y) / dt
	# von der Wellenkante abheben
	if v > 9.0 and steigen > 3.0 and steigen - rate > G * dt * 1.5:
		_abheben(steigen * 1.05)
		return
	steigen = rate
	y = neu
	if e.a:
		laden = minf(1.0, laden + dt / 0.6)
	elif lade_vorher and v > 4.0 and not am_wind:
		_abheben((3.5 + v * 0.32 + laden * 3.5) * m.boe(x, z) + clampf(rate, 0.0, 6.0) * 0.7)
	if not e.a:
		laden = 0.0
	lade_vorher = e.a

func _abheben(tempo_hoch: float) -> void:
	luft = true
	vy = minf(tempo_hoch, 14.5)
	flug = psi
	luft_zeit = 0.0
	hoehe_sprung = 0.0
	drehung = 0.0
	grab_zeit = 0.0
	loop_t = 0.0
	loop_war = false
	laden = 0.0
	lade_vorher = false
	steigen = 0.0
	y += 0.15
	melde("sprung")

func _fliegen(dt: float, e: Eingabe) -> void:
	luft_zeit += dt
	# der Kite trägt: man fällt langsamer, mit gezogener Bar noch langsamer
	var g := 7.0 if vy > 0.0 else (4.2 if e.stick.y < -0.3 else 5.6)
	vy = maxf(vy - g * dt, -9.0)
	if e.c and not loop_war and luft_zeit > 0.25:
		loop_war = true
		loop_t = 1.1
		v += 4.0
		vy -= 2.5
		melde("loop", "KITELOOP!")
	loop_t = maxf(0.0, loop_t - dt)
	grab = e.b
	if grab:
		grab_zeit += dt
	if absf(e.stick.x) > 0.2:
		var d := e.stick.x * 5.0 * dt
		psi = wrapf(psi + d, -PI, PI)
		drehung += d
	else:
		# loslassen: Brett richtet sich selbst zur Landung aus, wenn die Zeit reicht
		var ziel := flug if cos(psi - flug) >= 0.0 else wrapf(flug + PI, -PI, PI)
		if drehung != 0.0 and absf(angle_difference(psi, ziel)) < flugzeit() * 4.0:
			var neu := rotate_toward(psi, ziel, 4.0 * dt)
			drehung += angle_difference(psi, neu)
			psi = neu
	x += cos(flug) * v * dt
	z += (sin(flug) * v + 1.2) * dt
	y += vy * dt
	var wasser := m.hoehe(x, z)
	hoehe_sprung = maxf(hoehe_sprung, y - wasser)
	if y <= wasser and vy < 0.0:
		y = wasser
		_landen()

func flugzeit() -> float:
	var h := maxf(0.0, y - m.hoehe(x, z))
	return (vy + sqrt(vy * vy + 2.0 * 5.6 * h)) / 5.6

func _landen() -> void:
	luft = false
	grab = false
	steigen = 0.0
	var schief := absf(sin(psi - flug))
	if loop_t > 0.15:
		_crash("Loop zu spät – der Kite hat dich reingezogen!")
		return
	if schief > 0.8:
		_crash("Quer gelandet!")
		return
	# mit dem Brett andersherum gelandet ist beim Twintip erlaubt
	psi = flug if cos(psi - flug) >= 0.0 else wrapf(flug + PI, -PI, PI)
	if psi != flug:
		psi = flug
	v = maxf(5.0, v * (1.0 - schief * 0.4))
	melde("landung")
	if luft_zeit < 0.5:
		return
	var halbe := int(roundf(absf(drehung) / PI))
	var p := int(luft_zeit * 100.0 + hoehe_sprung * 40.0) + halbe * 300
	var teile := ["%.1f m" % hoehe_sprung]
	if halbe > 0:
		teile.append("%d°" % (halbe * 180))
	if grab_zeit > 0.3:
		p += int(grab_zeit * 200.0)
		teile.append("Grab")
	if loop_war:
		p += 400 + int(hoehe_sprung * 30.0)
		st.loops += 1
		teile.append("Loop")
	punkte += p * mult
	st.spruenge += 1
	st.max_hoehe = maxf(st.max_hoehe, hoehe_sprung)
	st.max_luft = maxf(st.max_luft, luft_zeit)
	melde("trick", "%s  +%d%s" % [" · ".join(teile), p, "  x%d" % mult if mult > 1 else ""])
	mult = mini(5, mult + 1)
	mult_t = 7.0

func _crash(t: String) -> void:
	sturz = 2.2
	luft = false
	grab = false
	mult = 1
	mult_t = 0.0
	laden = 0.0
	lade_vorher = false
	steigen = 0.0
	melde("sturz", t)

func _sammeln() -> void:
	var p := Vector2(x, z)
	for o in ringe:
		if o.weg <= 0.0 and p.distance_to(Vector2(o.x, o.z)) < 3.5 and absf(y + 0.9 - o.h) < 3.0:
			o.weg = 45.0
			st.ringe += 1
			punkte += 800 * mult
			melde("ring", "RING!  +%d" % (800 * mult))
	if not luft:
		for o in perlen:
			if o.weg <= 0.0 and p.distance_to(Vector2(o.x, o.z)) < 2.4:
				o.weg = 60.0
				st.perlen += 1
				punkte += 100
				melde("muschel")
	if sturz > 0.0:
		return
	var tief := y - m.hoehe(x, z)
	for b in bojen:
		if tief < 1.6 and p.distance_to(b) < 1.3:
			_crash("In die Boje gekracht!")
			psi = wrapf(psi + PI, -PI, PI)
			x += cos(psi) * 2.0
			z += sin(psi) * 2.0
			return
	for i in FreiMeer.INSELN:
		var mitte := Vector2(i.x, i.y)
		if y < 3.0 and p.distance_to(mitte) < i.z:
			_crash("Auf den Strand gesetzt!")
			var weg := (p - mitte).normalized()
			x = mitte.x + weg.x * (i.z + 4.0)
			z = mitte.y + weg.y * (i.z + 4.0)
			psi = atan2(weg.y, weg.x)
			luft = false
			v = 0.0
			return

## Autopilot für Test und Menühintergrund: halber Wind, hin und her, regelmäßig springen
func auto() -> Eingabe:
	var e := Eingabe.new()
	var ziel := 0.0 if fmod(zeit, 40.0) < 20.0 else PI
	if Vector2(x, z).length() > 220.0:
		# zurück zur Mitte, aber nie höher am Wind als möglich
		var rtg := Vector2(-x, -z).normalized()
		rtg.y = maxf(rtg.y, -0.35)
		ziel = atan2(rtg.y, rtg.x)
	if not luft:
		e.stick.x = clampf(angle_difference(psi, ziel) * 2.0, -1.0, 1.0)
		e.a = fmod(zeit, 5.0) < 0.8
	else:
		e.b = luft_zeit > 0.3 and flugzeit() > 0.5
	return e
