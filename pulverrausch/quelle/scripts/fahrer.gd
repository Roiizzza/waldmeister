class_name Fahrer
extends RefCounted
## Fahrphysik und Trickwertung. Keine Knoten – läuft auch ohne Bild.
## Kurven entstehen wie beim echten Carven: Der Stick stellt das Brett auf die Kante,
## die Neigung bestimmt den Radius (a = g · tan φ). Wird die Kraft zu groß, rutscht man.

const G := 13.0
const LEBEN := 3
const KANTE_MAX := 1.12     # rad
const GRABS := ["Indy", "Nose Grab", "Tail Grab", "Method"]

var p: Piste
var x := 0.0
var s := 2.0
var y := 0.0
var vx := 0.0
var vs := 4.0
var vy := 0.0
var kurs := 0.0        # Brettrichtung zur Falllinie, + = rechts
var neigung := 0.0     # Kantenwinkel (rad)
var rutscht := 0.0     # 0..1, Brett quer zum Bremsen
var switch_ := false   # rückwärts gelandet
var luft := false
var luftzeit := 0.0
var durch_sprung := false
var dreh := 0.0
var dreh_v := 0.0
var salto := 0.0
var salto_v := 0.0
var grab_zeit := 0.0
var grab := false
var grabs: Array = []
var ziel_dreh := NAN     # Stellung, in die sich der Fahrer selbst dreht
var ziel_salto := NAN
var pipe_kurs := 0.0
var pipe_flug := false
var rail := {}
var rail_quer := false
var balance := 0.0
var balance_v := 0.0
var rail_zeit := 0.0
var laden := 0.0
var _a_war := false
var boost := 0.3
var boostet := false
var sturz := 0.0
var leben := LEBEN
var punkte := 0
var kombo := 0
var mult := 1
var mult_t := 0.0
var verlauf := {}      # wie oft welcher Trick schon gezeigt wurde
var gesammelt := 0
var zeit := 0.0
var rest := 30.0
var lawine := -90.0
var tor_nr := 0
var fertig := false
var erfolg := false
var grund_ := ""
var ereignisse: Array = []
var kante := 0.0       # wie stark die Kante arbeitet (0..1)
var unverwundbar := 0.0
var stauchung := 0.0   # Federn nach der Landung
var platz := 1
var endzeit := 0.0
var knapp_liste := {}
# Leistungen für die Aufträge
var st := {"backflips": 0, "max_dreh": 0, "rail_zeit": 0.0, "knapp": 0, "stuerze": 0, "spalten": 0, "max_kombo": 0, "boost_zeit": 0.0}
# Einstellungen
var landehilfe := true
var gegner := false     # Gegner haben unbegrenzt Zeit und Leben
var mut := 1.0          # Tempo des Autopiloten

func _init(piste: Piste) -> void:
	p = piste
	rest = p.d.zeit
	y = p.boden(x, s)

func tempo() -> float:
	return Vector2(vx, vs).length()

func melde(art: String, text := "") -> void:
	ereignisse.append([art, text])

func schritt(dt: float, e: Eingabe) -> void:
	stauchung = move_toward(stauchung, 0.0, dt * 3.0)
	if fertig:
		vs = move_toward(vs, 0.0, 9.0 * dt)
		vx = move_toward(vx, 0.0, 9.0 * dt)
		s += vs * dt
		x += vx * dt
		y = p.boden(x, s)
		neigung = move_toward(neigung, 0.0, dt * 3.0)
		return
	zeit += dt
	if not gegner:
		rest -= dt
	mult_t -= dt
	unverwundbar -= dt
	if mult_t <= 0.0 and rail.is_empty() and not luft:
		_kombo_sichern()
	if p.d.id == "lawine" and not gegner:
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
	_a_war = e.a
	_umgebung()

func _steigung() -> Vector2:
	var h := 0.6
	return Vector2(
		clampf((p.boden(x + h, s) - p.boden(x - h, s)) / (2.0 * h), -1.4, 1.4),
		clampf((p.boden(x, s + h) - p.boden(x, s - h)) / (2.0 * h), -1.4, 1.4))

func _fahren(dt: float, e: Eingabe) -> void:
	var v := tempo()
	var eisig := p.auf_eis(x, s)
	var brems := maxf(0.0, -e.stick.y - 0.2) / 0.8
	var hocke := maxf(0.0, e.stick.y)
	rutscht = move_toward(rutscht, brems, dt * 5.0)
	# Umkanten braucht Zeit
	var ziel := e.stick.x * KANTE_MAX
	neigung = move_toward(neigung, ziel, dt * (5.5 if signf(ziel) != signf(neigung) else 4.0))
	var carve := clampf(G * tan(neigung) / maxf(v, 4.0), -2.4, 2.4)
	var omega := lerpf(e.stick.x * 2.4, carve, smoothstep(2.0, 8.0, v))
	if eisig:
		omega *= 0.6
	kurs = clampf(kurs + omega * dt, -1.45, 1.45)
	var richt := Vector2(sin(kurs), cos(kurs))
	var grad := _steigung()
	var vel := Vector2(vx, vs) - grad * G * dt
	# Kante: Querbewegung wird zur Fahrtrichtung umgelenkt, solange der Schnee hält
	var laengs := vel.dot(richt)
	var seite := Vector2(richt.y, -richt.x)
	var quer := vel.dot(seite)
	var mu := 0.3 if eisig else 1.25
	var griff := mu * G * (1.0 + absf(tan(neigung)) * 0.9) * dt
	var weg := minf(absf(quer), griff)
	var rest_quer := signf(quer) * (absf(quer) - weg)
	var behalten := 0.92 if absf(rest_quer) < 0.01 else 0.45
	var gewinn := (2.0 * absf(quer) * weg - weg * weg) * behalten * (1.0 - rutscht)
	laengs = signf(laengs if laengs != 0.0 else 1.0) * sqrt(laengs * laengs + maxf(0.0, gewinn))
	kante = clampf(absf(neigung) * v / 22.0 + absf(rest_quer) / 4.0 + rutscht * v / 20.0, 0.0, 1.0)
	# Reibung, Luftwiderstand, Bremse
	var reib := 0.25 + rutscht * (3.0 if eisig else 12.0) + absf(rest_quer) * 0.25
	var cw := 0.0042 - hocke * 0.0016
	if absf(x) > p.breite:
		reib += 6.0      # Tiefschnee
	if absf(laengs) > 0.05:
		laengs -= signf(laengs) * (reib + cw * laengs * laengs) * dt
	boostet = e.c and boost > 0.0
	if boostet:
		laengs += 11.0 * dt
		boost = maxf(0.0, boost - dt * 0.4)
		st.boost_zeit += dt
	if v < 3.0 and brems < 0.1:
		laengs += 4.0 * dt     # anschieben
	vel = richt * clampf(laengs, -4.0, 38.0) + seite * rest_quer
	vx = vel.x
	vs = vel.y
	var alt := y
	x += vx * dt
	s += vs * dt
	# Halfpipe: an der Kante geht es senkrecht hoch und zurück in die Wand
	if p.in_pipe(s) and absf(x) > 9.2 and signf(vx) == signf(x) and absf(vx) > 1.0:
		y = p.boden(x, s)
		vy = 4.0 + v * 0.26 + laden * 3.0
		var gut := laden > 0.5
		laden = 0.0
		_abheben(false)
		pipe_flug = true
		pipe_kurs = -kurs
		vx = -signf(x) * 2.4
		y += 0.05
		melde("sprung", "Pipe")
		if gut:
			boost = minf(1.0, boost + 0.08)
		return
	var neu := p.boden(x, s)
	var flug := y + (vy - G * dt) * dt
	if flug > neu + 0.012:
		_abheben(false)
		y = flug
		vy -= G * dt
	else:
		if neu - alt > 1.2 and v > 2.0:
			_crash("Gegen die Kante!")
			return
		vy = clampf((neu - alt) / dt, -30.0, 16.0)
		y = neu
	# Sprung: halten lädt, loslassen springt
	if e.a:
		laden = minf(1.0, laden + dt * 2.2)
	elif laden > 0.0 and not luft:
		_absprung(e)

## Wie weit ist die nächste Absprungkante vor uns (oder -1)?
func kante_voraus() -> float:
	for k in p.kicker:
		var bis: float = k.s + k.l - s
		if bis > -2.0 and bis < 14.0 and absf(x - k.x) < k.w / 2.0 + 1.0:
			return bis
	return -1.0

func _absprung(e: Eingabe) -> void:
	var bis := kante_voraus()
	var perfekt := bis >= -1.0 and bis < 2.6 and laden > 0.4
	vy = maxf(vy, 0.0) + 3.4 + laden * 2.8 + (1.4 if perfekt else 0.0)
	laden = 0.0
	y += 0.05
	_abheben(true)
	# Anlauf für die Drehung: wer beim Absprung lenkt, dreht sich sofort
	dreh_v = e.stick.x * 3.2 if absf(e.stick.x) > 0.5 else 0.0
	melde("sprung")
	if perfekt:
		boost = minf(1.0, boost + 0.15)
		melde("pop", "PERFEKTER ABSPRUNG")

func _abheben(gesprungen: bool) -> void:
	luft = true
	durch_sprung = gesprungen
	pipe_flug = false
	luftzeit = 0.0
	dreh = 0.0
	dreh_v = 0.0
	salto = 0.0
	salto_v = 0.0
	ziel_dreh = NAN
	ziel_salto = NAN
	grab_zeit = 0.0
	grabs = []
	grab = false
	rutscht = 0.0

func _flug(dt: float, e: Eingabe) -> void:
	luftzeit += dt
	# Spät losgelassen, kurz nach der Kante: zählt noch (Kulanz)
	if not durch_sprung and laden > 0.0 and not e.a and luftzeit < 0.2:
		vy += 3.0 + laden * 2.4
		laden = 0.0
		durch_sprung = true
		boost = minf(1.0, boost + 0.1)
		melde("pop", "Guter Absprung")
	if luftzeit >= 0.2 and not e.a:
		laden = 0.0
	vy -= G * dt
	x += vx * dt
	s += vs * dt
	y += vy * dt
	neigung = move_toward(neigung, 0.0, dt * 4.0)
	if pipe_flug:
		kurs = move_toward(kurs, pipe_kurs, 2.6 * dt)
	var frei := luftzeit > 0.1
	var sx := e.stick.x if absf(e.stick.x) > 0.25 else 0.0
	var sy := e.stick.y if absf(e.stick.y) > 0.55 else 0.0
	dreh_v = move_toward(dreh_v, sx * 8.0 if frei else dreh_v, 26.0 * dt)
	salto_v = move_toward(salto_v, sy * 6.8 if frei else 0.0, 24.0 * dt)
	dreh += dreh_v * dt
	salto += salto_v * dt
	var war := grab
	grab = e.b and luftzeit > 0.1
	if grab and not war:
		grabs.append(GRABS[grabs.size() % GRABS.size()])
	if grab:
		grab_zeit += dt
	# Stick losgelassen: der Fahrer dreht sich selbst in die Landestellung – wenn die Zeit reicht
	var t := flugzeit() - 0.06 if sx == 0.0 or sy == 0.0 else 0.0
	if sx != 0.0:
		ziel_dreh = NAN
	else:
		if is_nan(ziel_dreh):
			ziel_dreh = _landestellung(dreh, dreh_v, PI, 9.0, 0.3, t)
		if not is_nan(ziel_dreh):
			dreh = _hindrehen(dreh, ziel_dreh, dreh_v, 9.0, t, dt)
			dreh_v = 0.0
	if sy != 0.0:
		ziel_salto = NAN
	else:
		if is_nan(ziel_salto):
			ziel_salto = _landestellung(salto, salto_v, TAU, 8.5, 0.25, t)
		if not is_nan(ziel_salto):
			salto = _hindrehen(salto, ziel_salto, salto_v, 8.5, t, dt)
			salto_v = 0.0
	for r in p.rails:
		if s >= r.s - 0.8 and s <= r.s + r.l - 1.0 and absf(x - r.x) < (1.2 if r.art == "box" else 0.95):
			var rh: float = p.rail_hoehe(r, s)
			if vy <= 1.0 and y <= rh + 0.3 and y > rh - 0.65:
				if absf(wrapf(salto, -PI, PI)) > 0.8:
					_crash("Kopfüber auf die Stange!")
					return
				_werte_sprung()
				rail = r
				luft = false
				grab = false
				y = rh
				vy = 0.0
				balance = clampf((x - r.x) * 0.35, -0.35, 0.35)
				balance_v = 0.0
				rail_zeit = 0.0
				kurs = 0.0
				melde("rail", "Grind!")
				return
	var b := p.boden(x, s)
	if p.in_spalte(s) and y < p.grund(s) - 0.6:
		_crash("In die Spalte gestürzt!")
		return
	if y <= b:
		if p.in_spalte(s) or b - y > 2.5:
			_crash("In die Spalte gestürzt!" if not p.spalten.is_empty() else "Gegen die Kante!")
			return
		_landen(b)

## Sekunden bis zum Aufkommen (Flugbahn vorausgerechnet)
func flugzeit() -> float:
	var t := 0.0
	var h := y
	var v := vy
	while t < 4.0:
		t += 0.03
		v -= G * 0.03
		h += v * 0.03
		if v < 0.0 and h <= p.boden(x + vx * t, s + vs * t):
			break
	return t

## Welche saubere Stellung (Vielfaches von "schritt_w") ist noch zu schaffen?
## Wer schon weit genug gedreht hat, dreht zu Ende, sonst geht es zurück. NAN = keine.
func _landestellung(winkel: float, schwung: float, schritt_w: float, max_tempo: float, weiter_ab: float, t: float) -> float:
	var naechste := roundf(winkel / schritt_w) * schritt_w
	var richtung := signf(schwung) if absf(schwung) > 0.5 else signf(winkel - naechste)
	if richtung == 0.0:
		return naechste
	var k := winkel / schritt_w
	var zurueck := (floorf(k) if richtung > 0.0 else ceilf(k)) * schritt_w
	var vor := zurueck + richtung * schritt_w
	var ziele := [vor, zurueck] if absf(winkel - zurueck) > schritt_w * weiter_ab else [zurueck, vor]
	if not landehilfe:
		# ohne Landehilfe nur noch das letzte Stück
		ziele = [naechste] if absf(winkel - naechste) <= 0.3 else []
	for ziel in ziele:
		if absf(ziel - winkel) <= max_tempo * maxf(t, 0.0):
			return ziel
	return NAN

func _hindrehen(winkel: float, ziel: float, schwung: float, max_tempo: float, t: float, dt: float) -> float:
	var noetig := absf(ziel - winkel) / maxf(t, dt)
	return move_toward(winkel, ziel, clampf(maxf(noetig * 1.25, absf(schwung)), 5.0, max_tempo) * dt)

## Wie schief stünde man, wenn man jetzt landet? 0 = perfekt, ab 1 = Sturz
func landung_fehler() -> float:
	var schief := absf(wrapf(dreh, -PI / 2.0, PI / 2.0))
	var kopf := absf(wrapf(salto, -PI, PI))
	return maxf(schief / (0.85 if landehilfe else 0.62), kopf / (1.0 if landehilfe else 0.8))

func _landen(b: float) -> void:
	y = b
	var grad := _steigung()
	# Aufprall senkrecht zum Hang: im Landehang landet man weich, flach hart
	var aufprall := -(vy - grad.y * vs - grad.x * vx)
	var fehler := landung_fehler()
	if absf(wrapf(salto, -PI, PI)) > (1.0 if landehilfe else 0.8):
		_crash("Salto nicht fertig!")
	elif fehler >= 1.0:
		_crash("Verkantet – Drehung nicht fertig!")
	elif aufprall > 23.0:
		_crash("Flach gelandet – zu hart!")
	elif grab and grab_zeit > 0.25 and luftzeit > 0.45:
		_crash("Grab zu spät losgelassen!")
	else:
		var sauber := fehler < 0.35 and aufprall < 12.0
		var wacklig := fehler > 0.65 or aufprall > 17.0
		var war_trick := absf(dreh) > 2.0 or absf(salto) > 4.0 or grab_zeit > 0.25
		_werte_sprung(sauber and not wacklig)
		if int(absf(dreh) / PI + 0.3) % 2 == 1:
			switch_ = not switch_
		luft = false
		grab = false
		vy = grad.y * vs + grad.x * vx
		stauchung = clampf(aufprall / 16.0, 0.15, 1.0)
		if wacklig:
			vs *= 0.75
			vx *= 0.75
			melde("wackel", "Wacklige Landung")
		elif sauber and war_trick:
			boost = minf(1.0, boost + 0.1)
		if p.spalte_hinter(s):
			st.spalten += 1
		melde("landung", "")

func trick_name() -> String:
	var teile := []
	var salti := int(absf(salto) / TAU + 0.2)
	if salti > 0:
		var art := "Frontflip" if salto > 0.0 else "Backflip"
		teile.append(art if salti == 1 else "%dx %s" % [salti, art])
	var halbe := int(absf(dreh) / PI + 0.3)
	if halbe > 0:
		teile.append(("Switch " if switch_ else "") + "%d°" % (halbe * 180))
	if grab_zeit > 0.25 and not grabs.is_empty():
		teile.append(grabs[-1] if grabs.size() == 1 else "%dx Grab" % grabs.size())
	return " ".join(teile)

func _werte_sprung(sauber := false) -> void:
	var halbe := int(absf(dreh) / PI + 0.3)
	var salti := int(absf(salto) / TAU + 0.2)
	var wert := halbe * halbe * 120 + halbe * 220 + salti * 1100
	if grab_zeit > 0.25:
		wert += int(grab_zeit * 700) + (grabs.size() - 1) * 250
	if salti > 0 and halbe > 1:
		wert = int(wert * 1.3)
	if luftzeit > 0.8:
		wert += int(luftzeit * 250)
	if wert <= 0:
		return
	var name_ := trick_name()
	if salto < -4.0:
		st.backflips += 1
	st.max_dreh = maxi(st.max_dreh, halbe * 180)
	if name_ == "":
		name_ = "Big Air"
	# Wiederholungen bringen weniger
	var oft: int = verlauf.get(name_, 0)
	verlauf[name_] = oft + 1
	wert = int(wert * maxf(0.35, 1.0 - oft * 0.22))
	if sauber and (halbe > 0 or salti > 0):
		wert = int(wert * 1.25)
		name_ += "  PERFEKT"
	if not landehilfe:
		wert = int(wert * 1.3)
	_punkte_kombo(wert)
	melde("trick", "%s  +%d" % [name_, wert])

func _punkte_kombo(wert: int) -> void:
	kombo += wert
	mult = mini(8, mult + 1) if mult_t > 0.0 else 1
	st.max_kombo = maxi(st.max_kombo, mult)
	mult_t = 3.0
	boost = minf(1.0, boost + wert / 3000.0)

func _grind(dt: float, e: Eingabe) -> void:
	var r: Dictionary = rail
	rail_zeit += dt
	st.rail_zeit += dt
	mult_t = 2.0
	rail_quer = e.b
	var press := e.stick.y if absf(e.stick.y) > 0.5 else 0.0
	var v := maxf(9.0, vs)
	vs = minf(30.0, v + 1.5 * dt)
	vx = 0.0
	s += vs * dt
	x = lerpf(x, r.x, 1.0 - exp(-10.0 * dt))
	y = p.rail_hoehe(r, s)
	# Balance: umgekehrtes Pendel, mit dem Stick gegenhalten
	var wackel := sin(zeit * 5.3) * 0.9 + sin(zeit * 2.1) * 0.6
	var schwer := (0.45 if r.art == "box" else 1.0) * (1.5 if rail_quer else 1.0)
	var hilfe := balance * 1.6 if landehilfe else 0.0
	balance_v += (balance * 3.2 + wackel * schwer + e.stick.x * 7.5 - hilfe) * dt
	balance_v *= exp(-2.6 * dt)
	balance += balance_v * dt
	kombo += int(dt * 60.0) * (8 + (8 if rail_quer else 0) + (3 if press != 0.0 else 0))
	boost = minf(1.0, boost + dt * 0.12)
	if absf(balance) > 1.0:
		rail = {}
		_crash("Von der Stange gekippt!")
		return
	var ende: bool = s > r.s + r.l
	if ende or (not e.a and laden > 0.0):
		var name_ := "Box-Slide" if r.art == "box" else "Rail-Grind"
		if rail_quer:
			name_ = "Boardslide"
		elif press > 0.0:
			name_ = "Nosepress"
		elif press < 0.0:
			name_ = "Tailpress"
		rail = {}
		var pop := laden
		laden = 0.0
		vy = 2.4 + pop * 3.6
		y += 0.05
		_abheben(true)
		_punkte_kombo(int(rail_zeit * 200))
		melde("trick", "%s  %.1f s" % [name_, rail_zeit])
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
	sturz = 1.6
	if not gegner:
		leben -= 1
	st.stuerze += 1
	kombo = 0
	mult = 1
	mult_t = 0.0
	laden = 0.0
	neigung = 0.0
	rutscht = 0.0
	rail = {}
	luft = false
	grab = false
	vs *= 0.35
	vx *= 0.2
	melde("sturz", text)

func _liegen(dt: float) -> void:
	sturz -= dt
	vs = move_toward(vs, 0.0, 6.0 * dt)
	vx = move_toward(vx, 0.0, 6.0 * dt)
	s += vs * dt
	x += vx * dt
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
		vs = 8.0
		vx = 0.0
		vy = 0.0
		switch_ = false
		y = p.boden(x, s)
		unverwundbar = 1.8

func _umgebung() -> void:
	if sturz <= 0.0 and unverwundbar <= 0.0:
		var i := -1
		for h in p.hinder:
			i += 1
			if absf(h.s - s) > 3.0:
				continue
			var dx: float = absf(h.x - x)
			var ds: float = absf(h.s - s)
			var oben: float = p.grund(h.s) + h.h
			var trifft: bool = dx < h.r and ds < 0.6 if h.art == "stamm" else Vector2(dx, ds).length() < h.r + 0.35
			if trifft and y < oben:
				if tempo() < 7.0 and h.art != "stamm":
					# langsam: nur abprallen
					var weg: Vector2 = Vector2(x - h.x, s - h.s).normalized() * (h.r + 0.45)
					x = h.x + weg.x
					s = h.s + weg.y
					vs *= 0.5
					vx = -vx * 0.3
				else:
					_crash({"baum": "Baum getroffen!", "fels": "Felsen getroffen!", "stamm": "Über den Stamm springen!", "mast": "Gegen den Mast!"}[h.art])
				break
			# haarscharf vorbei
			if h.art != "stamm" and ds < 0.8 and dx < h.r + 1.5 and y < oben and tempo() > 14.0 and not knapp_liste.has(i):
				knapp_liste[i] = true
				st.knapp += 1
				boost = minf(1.0, boost + 0.08)
				_punkte_kombo(120)
				melde("knapp", "KNAPP!  +120")
	if absf(x) > p.breite + 6.0:
		x = signf(x) * (p.breite + 6.0)
		vx = 0.0
		kurs *= 0.5
	for m in p.muenzen:
		if not m.weg and absf(m.s - s) < 1.7 and absf(m.x - x) < 1.6 and absf(p.grund(m.s) + m.y - (y + 0.9)) < 2.0:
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
		var bonus := int(rest * 100) + leben * 1000 if not gegner else 0
		punkte += bonus
		_ende(true, "Im Ziel!  Bonus +%d" % bonus)

func _ende(ok: bool, text: String) -> void:
	_kombo_sichern()
	fertig = true
	erfolg = ok
	grund_ = text
	endzeit = zeit
	luft = false
	rail = {}
	sturz = 0.0
	boostet = false
	melde("ende", text)

func medaille() -> int:
	if not erfolg:
		return 0
	var m := 0
	for ziel in p.d.punkte:
		if punkte >= ziel:
			m += 1
	return m

## Autopilot (Gegner und Tests): weicht aus, hält Balance, springt an Stämmen und Spalten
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
			ziel = r.x + (2.8 if r.x < p.breite - 4.0 else -2.8) if rail.is_empty() else r.x
	var beste := ziel
	var beste_wert := 1e9
	for i in range(-10, 11):
		var tx := i * p.breite / 11.0
		var wert := absf(tx - ziel) * 0.35 + absf(tx - x) * 0.25
		for h in p.hinder:
			var vor: float = h.s - s
			if h.art != "stamm" and vor > -0.5 and vor < 14.0 + v:
				var bahn: float = lerpf(x, tx, clampf(vor / (v * 0.65), 0.0, 1.0))
				if absf(h.x - bahn) < h.r + 1.5:
					wert += 100.0 - vor
		if wert < beste_wert:
			beste_wert = wert
			beste = tx
	var soll := clampf((beste - x) * 0.13, -0.85, 0.85)
	e.stick.x = clampf((soll - kurs) * 3.2 - neigung * 0.55, -1.0, 1.0)
	var grenze := 18.0 if p.d.id == "wald" else (30.0 if p.d.id == "eis" else 25.0)
	if p.d.id == "lawine":
		grenze = 28.0
		e.c = tempo() < 26.0
	grenze *= mut
	if gegner and mut > 1.0:
		e.c = boost > 0.1
	if tempo() > grenze:
		e.stick.y = -0.45
	for h in p.hinder:
		if h.art == "stamm" and absf(h.x - x) < h.r + 0.3 and h.s - s > 0.0 and h.s - s < v * 0.32:
			e.a = h.s - s > v * 0.16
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
