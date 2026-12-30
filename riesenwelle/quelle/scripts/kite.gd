class_name Kite
extends RefCounted
## Kitesurf-Physik: Kurs zum Wind, Gleiten, Sprünge, Loops, Ringe.

const G := 11.0
const GRENZE := 420.0

var m: FreiMeer
var x := 0.0
var z := 0.0
var y := 0.0
var psi := PI           # Brettrichtung, PI = nach rechts (halber Wind)
var kw := 0.6           # Kite im Windfenster: 0 = senkrecht oben, +/-1.45 = tief rechts/links
var kw_tempo := 0.0     # so schnell fliegt der Kite gerade
var schwung := 0.0      # hochgezogener Kite: gibt Sprunghöhe
var kraft := 0.0        # aktueller Leinenzug 0..2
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
var st := {"spruenge": 0, "ringe": 0, "perlen": 0, "max_hoehe": 0.0, "max_luft": 0.0, "loops": 0,
	"grabs": 0, "drehungen": 0, "serie": 0, "lauf": 0}

func _init(meer: FreiMeer) -> void:
	m = meer
	var z_ := RandomNumberGenerator.new()
	z_.seed = 4211
	# die ersten Ringe liegen direkt voraus
	for i in 3:
		ringe.append({"x": -45.0 - i * 55.0, "z": i * 6.0, "h": 4.0 + i, "weg": 0.0})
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
	_kite(dt, e)
	if luft:
		_fliegen(dt, e)
	else:
		_gleiten(dt, e)
	# Rand der Karte
	var ab_mitte := Vector2(x, z)
	if ab_mitte.length() > GRENZE:
		ab_mitte = ab_mitte.normalized() * GRENZE
		x = ab_mitte.x
		z = ab_mitte.y
		melde("rand", "Hier endet die Karte – Kite auf die andere Seite!")
	_sammeln()

## Wind in Knoten, so wie er gerade am Fahrer ankommt
func knoten() -> float:
	return m.d.knoten * m.boe(x, z)

func _kite(dt: float, e: Eingabe) -> void:
	var ziel := clampf(e.kite, -1.0, 1.0) * 1.45
	if loop_t > 0.0:
		ziel = kw
	var vorher := kw
	# der Kite braucht Zeit; bei mehr Wind fliegt er schneller
	var tempo := 1.4 + knoten() * 0.045
	kw = move_toward(kw, ziel, minf(tempo, absf(ziel - kw) * 6.0 + 0.1) * dt)
	kw_tempo = (kw - vorher) / maxf(dt, 0.001)
	# von der Seite schnell nach oben gezogen = Schwung zum Springen
	var hoch_zieht := (absf(vorher) - absf(kw)) / maxf(dt, 0.001)
	schwung = maxf(schwung - dt * 2.2, minf(2.6, hoch_zieht) if absf(kw) < 0.9 else 0.0)
	# Zug: tief im Windfenster und in Bewegung kräftig, im Zenit schwach; Bar heranziehen = mehr
	var bar := 1.0 - e.stick.y * 0.3
	kraft = m.boe(x, z) * m.boe(x, z) * bar * (0.3 + 0.75 * absf(sin(kw)) + minf(absf(kw_tempo), 2.0) * 0.22)

func _gleiten(dt: float, e: Eingabe) -> void:
	# das Brett dreht dorthin, wo der Kite zieht; der Stick kantet höher oder tiefer am Wind
	if absf(kw) > 0.12:
		var soll := (PI if kw > 0.0 else 0.0) + e.stick.x * 0.95
		var d := angle_difference(psi, soll)
		# beim Wenden immer mit dem Wind herum, nie durch ihn hindurch
		if absf(d) > 2.0 and sin(psi) > -0.6:
			d = angle_difference(psi, PI / 2.0)
		psi = wrapf(psi + clampf(d, -2.6 * dt, 2.6 * dt), -PI, PI)
	var k := kurs_kraft(psi)
	am_wind = k < 0.15
	# zieht der Kite zur falschen Seite, bremst er
	var seite_passt := clampf(-cos(psi) * signf(kw) * 2.0 + 0.3, -0.5, 1.0)
	var g := m.gefaelle(x, z)
	var hang := g.x * cos(psi) + g.y * sin(psi)
	var zug: float = m.d.zug * k * kraft * seite_passt
	var widerstand := 0.5 + 0.026 * v * v + absf(e.stick.x) * 0.5
	if e.a:
		widerstand += 0.8
	v = maxf(1.0, v + (zug - widerstand - 7.0 * hang) * dt)
	x += cos(psi) * v * dt
	z += (sin(psi) * v + 0.5) * dt
	var neu := m.hoehe(x, z)
	var rate := (neu - y) / dt
	# gesprungen wird nur mit der Taste; Wellen hebeln nicht von selbst aus
	y = neu
	if e.a:
		laden = minf(1.0, laden + dt / 0.6)
	elif lade_vorher and v > 3.0:
		var wind_ := knoten() / 24.0
		var hub := schwung * 3.4 * wind_ + (1.0 - minf(1.0, absf(kw))) * 1.5
		_abheben(2.6 + v * 0.18 + laden * 2.0 + hub + clampf(rate, 0.0, 6.0) * 0.7)
		if hub > 5.0:
			melde("loop", "PERFEKT GESENDET!")
		schwung = 0.0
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
	y += 0.15
	melde("sprung")

func _fliegen(dt: float, e: Eingabe) -> void:
	luft_zeit += dt
	# der Kite trägt: man fällt langsamer, mit gezogener Bar noch langsamer
	var oben_ := 1.0 - minf(1.0, absf(kw))
	var g := 8.0 - oben_ * 1.4 if vy > 0.0 else 7.4 - oben_ * 2.4 * m.boe(x, z) - (1.0 if e.stick.y < -0.3 else 0.0)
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
	x += (cos(flug) * v - sin(kw) * 2.5) * dt
	z += (sin(flug) * v + 0.6 + knoten() * 0.025) * dt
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
	var schief := absf(sin(psi - flug))
	if hoehe_sprung > 7.0 and absf(kw) > 1.3:
		_crash("Kite zu tief – harte Landung!")
		return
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
	st.lauf += 1
	st.serie = maxi(st.serie, st.lauf)
	if grab_zeit > 0.3:
		st.grabs += 1
	if halbe >= 2:
		st.drehungen += 1
	st.max_hoehe = maxf(st.max_hoehe, hoehe_sprung)
	st.max_luft = maxf(st.max_luft, luft_zeit)
	melde("trick", "%s  +%d%s" % [" · ".join(teile), p, "  x%d" % mult if mult > 1 else ""])
	mult = mini(5, mult + 1)
	mult_t = 7.0

func _crash(t: String) -> void:
	sturz = 2.2
	st.lauf = 0
	luft = false
	grab = false
	mult = 1
	mult_t = 0.0
	laden = 0.0
	lade_vorher = false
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

## Autopilot für Test und Menühintergrund: hin und her, regelmäßig den Kite senden und springen
func auto() -> Eingabe:
	var e := Eingabe.new()
	var seite := 1.0 if fmod(zeit, 40.0) < 20.0 else -1.0
	if absf(x) > 220.0:
		seite = signf(x)
	e.kite = seite * 0.6
	# weit abgetrieben: etwas höher am Wind fahren
	if z > 150.0:
		e.stick.x = seite * 0.6
	var takt := fmod(zeit, 6.0)
	if not luft:
		e.a = takt < 0.65
		if takt > 0.3 and takt < 1.2:
			e.kite = 0.0
	else:
		e.stick.x = 0.0
		e.kite = 0.05 if vy > -2.0 else seite * 0.45
		e.b = luft_zeit > 0.3 and flugzeit() > 0.5
	return e
