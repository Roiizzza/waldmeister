class_name Fahrer
extends RefCounted
## Fahrphysik und Trickwertung. Keine Knoten – läuft auch ohne Bild.

const G := 13.0
const LEBEN := 3

var p: Piste
var x := 0.0
var s := 2.0
var y := 0.0
var vx := 0.0
var vs := 4.0
var vy := 0.0
var kurs := 0.0        # Fahrtrichtung zur Falllinie, + = rechts
var luft := false
var luftzeit := 0.0
var dreh := 0.0        # Drehung um die Hochachse in der Luft (rad)
var dreh_v := 0.0
var salto := 0.0
var salto_v := 0.0
var grab_zeit := 0.0
var grab := false
var rail := {}         # aktuelle Stange
var balance := 0.0
var balance_v := 0.0
var rail_zeit := 0.0
var laden := 0.0       # Sprungkraft
var boost := 0.3
var boostet := false
var sturz := 0.0       # > 0: liegt im Schnee
var leben := LEBEN
var punkte := 0
var kombo := 0         # offene Kombo-Punkte
var mult := 1
var mult_t := 0.0
var gesammelt := 0
var zeit := 0.0
var rest := 30.0
var lawine := -90.0    # S der Lawinenfront
var tor_nr := 0
var fertig := false
var erfolg := false
var grund_ := ""
var ereignisse: Array = []   # für Ton, Effekte, Anzeige: [art, text]
var kante := 0.0       # wie stark die Kante gerade arbeitet (0..1)
var unverwundbar := 0.0

func _init(piste: Piste) -> void:
	p = piste
	rest = p.d.zeit
	y = p.boden(x, s)

func tempo() -> float:
	return Vector2(vx, vs).length()

func melde(art: String, text := "") -> void:
	ereignisse.append([art, text])

func schritt(dt: float, e: Eingabe) -> void:
	if fertig:
		# ausrollen
		vs = move_toward(vs, 0.0, 9.0 * dt)
		vx = move_toward(vx, 0.0, 9.0 * dt)
		s += vs * dt
		x += vx * dt
		y = p.boden(x, s)
		return
	zeit += dt
	rest -= dt
	mult_t -= dt
	unverwundbar -= dt
	if mult_t <= 0.0 and rail.is_empty() and not luft:
		_kombo_sichern()
	if p.d.id == "lawine":
		var v_lawine := 13.0 + minf(9.0, zeit * 0.14)
		if s - lawine > 90.0:
			v_lawine += 8.0
		lawine += v_lawine * dt if zeit > 3.0 else 0.0
		if lawine > s - 2.0:
			_ende(false, "Von der Lawine verschluckt!")
			return
	if rest <= 0.0:
		_ende(false, "Zeit abgelaufen!")
		return
	if sturz > 0.0:
		_liegen(dt)
	elif not rail.is_empty():
		_grind(dt, e)
	elif luft:
		_flug(dt, e)
	else:
		_fahren(dt, e)
	_umgebung()

func _fahren(dt: float, e: Eingabe) -> void:
	var v := tempo()
	var eisig := p.auf_eis(x, s)
	var brems := maxf(0.0, -e.stick.y)
	var hocke := maxf(0.0, e.stick.y)
	# Lenken: bei hohem Tempo träger
	var rate := 2.5 / (1.0 + v * 0.022) * (0.45 if eisig else 1.0)
	kurs = clampf(kurs + e.stick.x * rate * dt, -1.45, 1.45)
	var richt := Vector2(sin(kurs), cos(kurs))
	var h := 0.6
	var gx := (p.boden(x + h, s) - p.boden(x - h, s)) / (2.0 * h)
	var gs := (p.boden(x, s + h) - p.boden(x, s - h)) / (2.0 * h)
	gx = clampf(gx, -1.4, 1.4)
	gs = clampf(gs, -1.4, 1.4)
	var vel := Vector2(vx, vs)
	vel += Vector2(-gx, -gs) * G * dt
	# Kante greift: Quergeschwindigkeit zum Brett wird abgebaut
	var laengs := vel.dot(richt)
	var quer := vel - richt * laengs
	var griff := (5.0 if eisig else 26.0) * dt
	kante = clampf(quer.length() / 6.0 + absf(e.stick.x) * v / 40.0, 0.0, 1.0)
	if quer.length() <= griff:
		quer = Vector2.ZERO
	else:
		quer -= quer.normalized() * griff
	# Reibung, Luftwiderstand, Bremse
	var reib := 0.28 + brems * (2.5 if eisig else 11.0) + absf(e.stick.x) * 0.5
	var cw := 0.0042 - hocke * 0.0014
	if absf(x) > p.breite:
		reib += 6.0
	laengs -= (reib + cw * laengs * absf(laengs)) * dt * signf(laengs) if absf(laengs) > 0.05 else 0.0
	boostet = e.c and boost > 0.0
	if boostet:
		laengs += 11.0 * dt
		boost = maxf(0.0, boost - dt * 0.4)
	if v < 3.0 and brems < 0.1:
		laengs += 4.0 * dt     # anschieben
	vel = richt * clampf(laengs, -4.0, 38.0) + quer
	vx = vel.x
	vs = vel.y
	var alt := y
	x += vx * dt
	s += vs * dt
	var neu := p.boden(x, s)
	# Abheben, wenn der Boden schneller wegfällt als man fallen kann
	var flug := y + (vy - G * dt) * dt
	if flug > neu + 0.012:
		_abheben()
		y = flug
		vy -= G * dt
	else:
		if neu - alt > 1.2 and vs > 2.0:
			_crash("Gegen die Wand!")
			return
		vy = clampf((neu - alt) / dt, -30.0, 16.0)
		y = neu
	# Sprung: halten lädt, loslassen springt
	if e.a:
		laden = minf(1.0, laden + dt * 2.2)
	elif laden > 0.0 and not luft:
		_absprung()

func _absprung() -> void:
	vy = maxf(vy, 0.0) + 3.6 + laden * 3.0
	laden = 0.0
	y += 0.05
	_abheben()
	melde("sprung")

func _abheben() -> void:
	luft = true
	luftzeit = 0.0
	dreh = 0.0
	dreh_v = 0.0
	salto = 0.0
	salto_v = 0.0
	grab_zeit = 0.0
	if p.in_pipe(s) and absf(x) > 8.0:
		# Halfpipe: fast senkrecht hoch und zurück in die Wand
		vy = maxf(vy, 5.0 + absf(vx) * 0.45)
		vx = -signf(x) * 2.6

func _flug(dt: float, e: Eingabe) -> void:
	luftzeit += dt
	vy -= G * dt
	x += vx * dt
	s += vs * dt
	y += vy * dt
	# Drehungen aufbauen; ohne Stick klingen sie schnell ab
	var frei := luftzeit > 0.08
	dreh_v = move_toward(dreh_v, e.stick.x * 7.5 if frei else 0.0, 26.0 * dt)
	salto_v = move_toward(salto_v, e.stick.y * 6.5 if frei and absf(e.stick.y) > 0.35 else 0.0, 24.0 * dt)
	dreh += dreh_v * dt
	salto += salto_v * dt
	grab = e.b and luftzeit > 0.1
	if grab:
		grab_zeit += dt
	# kleine Landehilfe, wenn man loslässt
	if absf(e.stick.x) < 0.2:
		var ziel := roundf(dreh / PI) * PI
		if absf(dreh - ziel) < 0.6:
			dreh = move_toward(dreh, ziel, 2.4 * dt)
	if absf(e.stick.y) < 0.35:
		var ziel2 := roundf(salto / TAU) * TAU
		if absf(salto - ziel2) < 0.7:
			salto = move_toward(salto, ziel2, 3.0 * dt)
	# Stange treffen
	for r in p.rails:
		if s >= r.s and s <= r.s + r.l - 1.0 and absf(x - r.x) < (1.1 if r.art == "box" else 0.85):
			var rh: float = p.rail_hoehe(r, s)
			if vy <= 0.5 and y <= rh + 0.25 and y > rh - 0.6:
				if absf(wrapf(salto, -PI, PI)) > 0.8:
					_crash("Kopfüber auf die Stange!")
					return
				_werte_sprung()
				rail = r
				luft = false
				grab = false
				y = rh
				balance = clampf((x - r.x) * 0.5, -0.4, 0.4)
				balance_v = 0.0
				rail_zeit = 0.0
				melde("rail", "Grind!")
				return
	var b := p.boden(x, s)
	# wer in der Spalte unter die Kante sackt, ist drin
	if p.in_spalte(s) and y < p.grund(s) - 0.6:
		_crash("In die Spalte gestürzt!")
		return
	if y <= b:
		if p.in_spalte(s) or b - y > 2.5:
			_crash("In die Spalte gestürzt!" if not p.spalten.is_empty() else "Harter Aufprall!")
			return
		_landen(b)

func _landen(b: float) -> void:
	y = b
	var h := 0.6
	var gs := (p.boden(x, s + h) - p.boden(x, s - h)) / (2.0 * h)
	# Aufprall senkrecht zum Hang: auf Gefälle landet man weich
	var aufprall := -(vy - gs * vs)
	var schief := absf(wrapf(dreh, -PI / 2.0, PI / 2.0))   # Switch-Landung zählt
	var kopf := absf(wrapf(salto, -PI, PI))
	if kopf > 0.9:
		_crash("Salto nicht fertig!")
	elif schief > 0.72:
		_crash("Verkantet – Drehung nicht fertig!")
	elif aufprall > 21.0:
		_crash("Viel zu hart gelandet!")
	elif grab and luftzeit > 0.3:
		_crash("Grab zu spät losgelassen!")
	else:
		var sauber := schief < 0.25 and kopf < 0.3 and aufprall < 13.0
		_werte_sprung(sauber)
		luft = false
		grab = false
		vy = gs * vs
		if aufprall > 15.0:
			vs *= 0.85
		melde("landung", "")

func trick_name() -> String:
	var teile := []
	var salti := int(absf(salto) / TAU + 0.2)
	if salti > 0:
		var art := "Frontflip" if salto > 0.0 else "Backflip"
		teile.append(art if salti == 1 else "%dx %s" % [salti, art])
	var halbe := int(absf(dreh) / PI + 0.3)
	if halbe > 0:
		teile.append("%d°" % (halbe * 180))
	if grab_zeit > 0.25:
		teile.append("Method Grab" if grab_zeit > 0.7 else "Indy Grab")
	return " ".join(teile)

func _werte_sprung(sauber := false) -> void:
	var halbe := int(absf(dreh) / PI + 0.3)
	var salti := int(absf(salto) / TAU + 0.2)
	var wert := halbe * halbe * 150 + halbe * 200 + salti * 1100 + int(grab_zeit * 700)
	if luftzeit > 0.7:
		wert += int(luftzeit * 250)
	if wert <= 0:
		return
	var name_ := trick_name()
	if sauber and (halbe > 0 or salti > 0):
		wert = int(wert * 1.25)
		name_ += "  PERFEKT"
	if name_ == "":
		name_ = "Big Air"
	kombo += wert
	mult = mini(8, mult + 1) if mult_t > 0.0 else 1
	mult_t = 3.0
	boost = minf(1.0, boost + wert / 3000.0)
	melde("trick", "%s  +%d" % [name_, wert])

func _grind(dt: float, e: Eingabe) -> void:
	var r: Dictionary = rail
	rail_zeit += dt
	mult_t = 2.0
	var v := maxf(9.0, vs)
	vs = minf(30.0, v + 1.5 * dt)
	vx = 0.0
	s += vs * dt
	x = lerpf(x, r.x, 1.0 - exp(-10.0 * dt))
	y = p.rail_hoehe(r, s)
	# Balance: ein umgekehrtes Pendel, mit dem Stick gegenhalten
	var wackel := sin(zeit * 5.3) * 1.3 + sin(zeit * 2.1) * 0.9
	balance_v += (balance * 3.2 + wackel * (0.45 if r.art == "box" else 1.0) + e.stick.x * 7.0) * dt
	balance_v *= exp(-2.2 * dt)
	balance += balance_v * dt
	kombo += int(dt * 60.0) * 8
	boost = minf(1.0, boost + dt * 0.12)
	if absf(balance) > 1.0:
		rail = {}
		_crash("Von der Stange gekippt!")
		return
	if s > r.s + r.l or (not e.a and laden > 0.0):
		rail = {}
		vy = 2.5 + laden * 3.5
		laden = 0.0
		y += 0.05
		_abheben()
		melde("trick", "%s  %.1f s" % ["Box-Slide" if r.art == "box" else "Rail-Grind", rail_zeit])
		return
	if e.a:
		laden = minf(1.0, laden + dt * 2.6)

func _kombo_sichern() -> void:
	if kombo > 0:
		punkte += kombo * mult
		if mult > 1:
			melde("kombo", "Kombo x%d: %d" % [mult, kombo * mult])
		kombo = 0
	mult = 1

func _crash(text: String) -> void:
	if sturz > 0.0 or unverwundbar > 0.0:
		luft = false
		y = p.boden(x, s)
		vy = 0.0
		return
	sturz = 1.7
	leben -= 1
	kombo = 0
	mult = 1
	mult_t = 0.0
	laden = 0.0
	rail = {}
	luft = false
	grab = false
	vs *= 0.3
	vx *= 0.2
	melde("sturz", text)

func _liegen(dt: float) -> void:
	sturz -= dt
	vs = move_toward(vs, 0.0, 6.0 * dt)
	vx = move_toward(vx, 0.0, 6.0 * dt)
	s += vs * dt
	x += vx * dt
	# aus Spalten heraus: auf der anderen Seite weiter
	for c in p.spalten:
		if s > c.s - 3.0 and s < c.s + c.l + 2.0:
			s = c.s + c.l + 4.0
	y = p.boden(x, s)
	if sturz <= 0.0:
		if leben <= 0:
			_ende(false, "Alle Stürze verbraucht!")
			return
		x = clampf(x, -p.breite * 0.6, p.breite * 0.6)
		kurs = 0.0
		vs = 7.0
		vx = 0.0
		vy = 0.0
		y = p.boden(x, s)
		unverwundbar = 1.6

func _umgebung() -> void:
	# Hindernisse
	if sturz <= 0.0 and unverwundbar <= 0.0:
		for h in p.hinder:
			if absf(h.s - s) > 3.0:
				continue
			var dx: float = absf(h.x - x)
			var ds: float = absf(h.s - s)
			var trifft: bool = dx < h.r and ds < 0.6 if h.art == "stamm" else Vector2(dx, ds).length() < h.r + 0.35
			if trifft and y < p.grund(h.s) + h.h:
				_crash({"baum": "Baum getroffen!", "fels": "Felsen getroffen!", "stamm": "Über den Stamm springen!", "mast": "Gegen den Mast!"}[h.art])
				break
	if absf(x) > p.breite + 6.0:
		x = signf(x) * (p.breite + 6.0)
		if vs > 8.0:
			_crash("Von der Piste abgekommen!")
		vx = 0.0
		kurs *= 0.3
	for m in p.muenzen:
		if not m.weg and absf(m.s - s) < 1.6 and absf(m.x - x) < 1.5 and absf(p.grund(m.s) + m.y - (y + 0.9)) < 1.9:
			m.weg = true
			gesammelt += 1
			punkte += 100
			boost = minf(1.0, boost + 0.05)
			melde("muenze")
	if tor_nr < p.tore.size() and s >= p.tore[tor_nr]:
		tor_nr += 1
		var plus := 11.0 if p.d.id != "lawine" else 10.0
		rest += plus
		melde("tor", "Checkpoint  +%d s" % int(plus))
	if s >= p.laenge:
		_kombo_sichern()
		var bonus := int(rest * 100) + leben * 1000
		punkte += bonus
		_ende(true, "Im Ziel!  Bonus +%d" % bonus)

func _ende(ok: bool, text: String) -> void:
	_kombo_sichern()
	fertig = true
	erfolg = ok
	grund_ = text
	luft = false
	rail = {}
	sturz = 0.0
	melde("ende", text)

func medaille() -> int:
	if not erfolg:
		return 0
	var m := 0
	for ziel in p.d.punkte:
		if punkte >= ziel:
			m += 1
	return m

## Autopilot für Tests: weicht aus, hält Balance, springt an Stämmen und Spalten
func auto() -> Eingabe:
	var e := Eingabe.new()
	var ziel := 0.0
	var v := maxf(tempo(), 8.0)
	for m in p.muenzen:
		if not m.weg and m.s > s + 3.0 and m.s < s + 25.0:
			ziel = m.x
			break
	for k in p.kicker:
		if k.s + k.l > s and k.s < s + 25.0:
			ziel = k.x if k.w < p.breite else x
	for r in p.rails:
		if r.s + r.l > s and r.s < s + 18.0:
			ziel = r.x + (2.5 if rail.is_empty() else 0.0)
	# Hindernisse: freie Spur suchen
	var beste := ziel
	var beste_wert := 1e9
	for i in range(-10, 11):
		var tx := i * p.breite / 11.0
		var wert := absf(tx - ziel) * 0.35 + absf(tx - x) * 0.25
		for h in p.hinder:
			var vor: float = h.s - s
			if h.art != "stamm" and vor > -0.5 and vor < 12.0 + v:
				var bahn: float = lerpf(x, tx, clampf(vor / (v * 0.55), 0.0, 1.0))
				if absf(h.x - bahn) < h.r + 1.3:
					wert += 100.0 - vor
		if wert < beste_wert:
			beste_wert = wert
			beste = tx
	var soll := clampf((beste - x) * 0.14, -0.9, 0.9)
	e.stick.x = clampf((soll - kurs) * 5.0, -1.0, 1.0)
	var grenze := 17.0 if p.d.id == "wald" else (30.0 if p.d.id == "eis" else 24.0)
	if p.d.id == "lawine":
		grenze = 27.0
		e.c = tempo() < 25.0
	if tempo() > grenze:
		e.stick.y = -0.35
	for h in p.hinder:
		if h.art == "stamm" and absf(h.x - x) < h.r + 0.3 and h.s - s > 0.0 and h.s - s < v * 0.32:
			e.a = h.s - s > v * 0.16
	# Spalten: laden und an der Kante abspringen
	for c in p.spalten:
		var bis: float = c.s - s
		if bis > 0.0 and bis < v * 0.45:
			e.a = bis > v * 0.07
			e.stick.y = 0.0
	if p.in_pipe(s):
		e.stick.x = clampf((0.35 * sin(s * 0.1) - kurs) * 4.0, -1.0, 1.0)
	if not rail.is_empty():
		e.stick.x = clampf(-balance * 2.5 - balance_v * 1.2, -1.0, 1.0)
		e.stick.y = 0.0
	if luft:
		e.stick = Vector2.ZERO
		e.a = false
	return e
