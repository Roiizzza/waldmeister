class_name Film
extends RefCounted
## Zeichnet den Flug auf und spielt ihn mit wechselnden Kameras ab, bei knappen Stellen in Zeitlupe.
## Aufgezeichnet wird höchstens bis zum letzten Weltwechsel und höchstens LANG Sekunden.

const LANG := 50.0
const TAKT := 1.0 / 24.0
enum { T, S, X, H, DREH, KURVE, ZUG, TEMPO, SCHUB, PZEIT, VORSPRUNG, NAH }
var spiel
var bilder := []          ## je Bild ein Feld nach dem Muster oben
var dinge := []           ## [neue Art?, Beschreibung] in der Reihenfolge des Erscheinens
var zeit := 0.0; var lupe := false; var laeuft := false
var _seit := 0.0; var _uhr := 0.0; var _i := 0; var _di := 0
var _kam := 0; var _kam_zeit := 0.0; var _kam_ort := Vector3.ZERO; var _kam_seite := 1.0; var _folge := 0; var _blick := Vector3.ZERO; var _weich := Vector3.ZERO; var _lupe_zeit := 0.0

func leere() -> void: bilder.clear(); dinge.clear(); laeuft = false; _uhr = 0.0; _seit = 1.0
func da() -> bool: return bilder.size() > 20 and bilder[-1][T] - bilder[0][T] > 2.5

func nimm(dt: float) -> void:
	_uhr += dt; _seit += dt
	if _seit < TAKT: return
	_seit = 0.0; var f: Flieger = spiel.flieger
	bilder.append([_uhr, spiel._s, spiel._x, spiel._h, f.rotation, spiel._ein.x, spiel._ein.y, spiel.tempo, f.schub, spiel.pzeit + spiel._phase, spiel.vorsprung, spiel.naehe if spiel._schutz <= 0 else 9.0])
	if bilder.size() % 48 == 0:
		while bilder[-1][T] - bilder[0][T] > LANG: bilder = bilder.slice(48)
		while not dinge.is_empty() and dinge[0][1].s < bilder[0][S] - 60.0: dinge.pop_front()
func nimm_ding(neu: bool, d: Dictionary) -> void:
	if laeuft: return
	var k := d.duplicate(); for w in ["knoten", "ring", "arm", "fl", "funken", "ruf", "voll", "an", "auf", "w"]: k.erase(w)
	dinge.append([neu, k])
## Nach einem Unfall im Parkour: alles ab dem Kontrollpunkt vergessen, übrig bleibt ein sauberer Flug
func schneide(s: float) -> void:
	while not bilder.is_empty() and bilder[-1][S] >= s: bilder.pop_back()
	if not bilder.is_empty(): _uhr = bilder[-1][T]

func start() -> void:
	laeuft = true; zeit = bilder[0][T]; _i = 0; _di = 0; _folge = 0; _kam_zeit = 99.0; _lupe_zeit = 0.0; lupe = false; dinge.sort_custom(func(a, b): return a[1].s < b[1].s)
func ende() -> void: laeuft = false
func anteil() -> float: return clampf((zeit - bilder[0][T]) / maxf(bilder[-1][T] - bilder[0][T], 0.1), 0.0, 1.0)

## Spielt ein Stück ab; liefert false, wenn der Film zu Ende ist
func spiele(dt: float) -> bool:
	var nah := 9.0
	for k in range(maxi(_i - 7, 0), mini(_i + 12, bilder.size())): nah = minf(nah, bilder[k][NAH])
	_lupe_zeit = _lupe_zeit - dt if not lupe else _lupe_zeit + dt   # höchstens 1,6 s am Stück, dann 3 s Pause
	if lupe and (_lupe_zeit > 1.6 or nah >= 2.8): lupe = false; _lupe_zeit = 3.0
	elif not lupe and _lupe_zeit <= 0.0 and nah < 2.0: lupe = true; _lupe_zeit = 0.0
	spiel.film_tempo = lerpf(spiel.film_tempo, 0.34 if lupe else 1.0, 1.0 - exp(-dt * 7.0)); var d: float = dt * spiel.film_tempo; zeit += d
	while _i < bilder.size() - 2 and bilder[_i + 1][T] <= zeit: _i += 1
	if zeit >= bilder[-1][T]: return false
	var a: Array = bilder[_i]; var b: Array = bilder[_i + 1]; var t := clampf((zeit - a[T]) / maxf(b[T] - a[T], 0.001), 0.0, 1.0); var sprung: bool = absf(b[S] - a[S]) > 12.0 or absf(b[X] - a[X]) > 2.5 or absf(b[H] - a[H]) > 2.5
	if sprung: t = 0.0; _kam_zeit = 99.0; spiel.flieger._punkte.clear()
	spiel._s = lerpf(a[S], b[S], t); spiel._x = lerpf(a[X], b[X], t); spiel._h = lerpf(a[H], b[H], t); spiel._ein = Vector2(lerpf(a[KURVE], b[KURVE], t), lerpf(a[ZUG], b[ZUG], t)); spiel.tempo = lerpf(a[TEMPO], b[TEMPO], t); spiel.pzeit = lerpf(a[PZEIT], b[PZEIT], t) - spiel._phase; spiel.vorsprung = lerpf(a[VORSPRUNG], b[VORSPRUNG], t)
	var f: Flieger = spiel.flieger; f.position = spiel._ort(spiel._s, spiel._x, spiel._h); f.quaternion = Quaternion.from_euler(a[DREH]).slerp(Quaternion.from_euler(b[DREH]), t); f.visible = true; f.schub = a[SCHUB]; f.animiere(d, spiel.tempo, spiel._ein.x, spiel._ein.y); f.force_update_transform(); f.spur(d, spiel._spurfarbe)
	while _di < dinge.size() and dinge[_di][1].s < spiel._s + 340.0:
		var q: Dictionary = dinge[_di][1]; if q.s > spiel._s - 60.0: spiel._stelle_auf(dinge[_di][0], q)
		_di += 1
	for q in spiel._dinge:
		if spiel.NEU.has(q.art): spiel._bewege(q)
		elif q.art == "kondor": spiel._kondor(q, d)
		if q.s < spiel._s and not q.has("knall") and q.art in ["pring", "ring", "bodenring", "muenze", "stein", "kasten", "kontrolle", "ziel"]:
			q.knall = true
			if Vector2(q.x - spiel._x, q.h - spiel._h).length() < (q.r + 0.6 if q.art in ["pring", "kontrolle", "ziel"] else 3.9 if q.art in ["ring", "bodenring"] else 3.0):
				q.knoten.visible = false
				if not (q.art in ["muenze", "stein", "kasten"]): spiel._ring_knall({pring = spiel._karte, ring = spiel._karte, bodenring = "boden"}.get(q.art, q.art), q.r)
	while not spiel._dinge.is_empty() and spiel._dinge[0].s < spiel._s - 70.0: spiel._dinge.pop_front().knoten.queue_free()
	_kamera(dt); return true

func _klemme(p: Vector3) -> Vector3:
	var s := -p.z; var h := p.y - Fluss.glatt(s); var m := Fluss.mitte(s); var c: Canyon = spiel.canyon
	if c.karte.art != "himmel": p.x = clampf(p.x, m - spiel._grenze(s, h, -1.0) + 1.6, m + spiel._grenze(s, h, 1.0) - 1.6)
	p.y = maxf(p.y, Fluss.glatt(s) + c.boden(s, p.x - m) + 1.4)
	if c.karte.art == "hoehle": p.y = minf(p.y, Fluss.glatt(s) + c.decke(s) - 2.5)
	return p

func _kamera(dt: float) -> void:
	var f: Vector3 = spiel.flieger.position; var s: float = spiel._s; var jagd: bool = spiel.modus == spiel.JAGD; _kam_zeit += dt; var gi := -atan(Fluss.steigung(s)); var vor := Vector3(-sin(gi), 0, -cos(gi)); var rechts := Vector3(cos(gi), 0, -sin(gi))
	var neu := false
	if _kam_zeit > 4.2 or (_kam in [1, 3] and -_kam_ort.z < s - 24.0):   # Schnitt
		_kam = ([0, 1, 0, 2, 3] if jagd else [1, 0, 3, 2, 4, 1, 5])[_folge % (5 if jagd else 7)]; _folge += 1; _kam_zeit = 0.0; _kam_seite = -_kam_seite; neu = true
		if _kam in [1, 3]:
			var ks: float = s + clampf(spiel.tempo * 1.5, 45.0, 95.0); var ix := mini(_i + int(1.5 / TAKT), bilder.size() - 1); var ziel: Array = bilder[ix]; ks = minf(ks, ziel[S] + 6.0) if ziel[S] > s else ks
			_kam_ort = _klemme(spiel._ort(ks, ziel[X] + _kam_seite * (6.5 if _kam == 1 else 3.5), ziel[H] + (2.6 if _kam == 1 else -6.5)))
	var ort: Vector3; var ziel := f; var sicht := 52.0
	match _kam:
		0: ort = f + vor * 7.4 + Vector3(0, 1.5 if jagd else 1.0, 0) + rechts * _kam_seite * (0.9 + 0.3 * sin(_kam_zeit)); ziel = f + Vector3(0, 1.3 if jagd else 0.2, 0); sicht = 64.0
		1, 3: ort = _kam_ort; sicht = clampf(900.0 / maxf(ort.distance_to(f), 8.0), 24.0, 66.0)
		2: ort = f + rechts * _kam_seite * 7.6 + Vector3(0, 1.4, 0) - vor * (1.2 - _kam_zeit * 0.7); sicht = 50.0
		4: ort = f - vor * 8.5 + Vector3(0, 4.2, 0) + rechts * _kam_seite * 1.5; ziel = f + vor * 6.0; sicht = 58.0
		5: ort = f + vor * 7.5 * cos(_kam_zeit * 0.8) + rechts * _kam_seite * 7.5 * sin(_kam_zeit * 0.8) + Vector3(0, 2.2, 0)
	if not (_kam in [1, 3]): ort = _klemme(ort)
	# relativ zum Piloten glätten, sonst hinkt die Kamera hinterher
	_weich = ort - f if neu else _weich.lerp(ort - f, 1.0 - exp(-dt * 6.0)); _blick = ziel - f if neu else _blick.lerp(ziel - f, 1.0 - exp(-dt * 8.0))
	var k: Camera3D = spiel.kamera; k.position = _klemme(f + _weich) if not (_kam in [1, 3]) else ort
	if k.position.distance_to(f + _blick) > 0.5: k.look_at(f + _blick, Vector3.UP)
	k.fov = sicht if neu else lerpf(k.fov, sicht, 1.0 - exp(-dt * 6.0)); spiel._kam_gier = k.rotation.y
