class_name Physik
extends RefCounted
## Flyboard-Physik: Der Jetski pumpt Wasser durch den Schlauch, die Düsen unter dem
## Brett drücken entlang der Körperachse. Neigen lenkt den Schub, Höhe kostet Druck.

signal ereignis(art: String, wert: float)

const G := 9.81
const SCHUB_MAX := 2.25       # Vielfaches des Gewichts bei Vollgas auf Wasserhöhe
const DRUCKVERLUST := 0.022   # je Meter Höhe (Wassersäule im Schlauch)
const SCHLAUCH := 18.0

var pos := Vector3(0, 3.0, 0)
var vel := Vector3.ZERO
var gier := 0.0
var nick := 0.0               # + = nach vorn geneigt
var roll := 0.0               # + = nach rechts geneigt
var nick_v := 0.0
var roll_v := 0.0
var gas := 0.5                # tatsächliche Pumpleistung, hinkt dem Hebel nach
var jet_pos := Vector3(0, 0, 8)
var jet_vel := Vector3.ZERO
var jet_gier := 0.0
var spannung := 0.0           # Zug auf dem Schlauch 0..1
var im_wasser := false
var sturz := 0.0              # > 0: Zeit bis zum Wiedereinstieg
var schutz := 0.0             # kurz unverwundbar nach Wiedereinstieg
var boost := 0.0
var zeit := 0.0

# laufender Trick
var trick := ""
var trick_t := 0.0
var trick_winkel := 0.0
var schraube := 0.0
var nass_seit := -1.0       # Delfin: Zeitpunkt des Eintauchens

func aufrecht() -> Vector3:
	var b := Basis(Vector3.UP, gier) * Basis(Vector3.RIGHT, -nick) * Basis(Vector3.BACK, -roll)
	return b.y

func vorwaerts() -> Vector3:
	return Vector3(-sin(gier), 0, -cos(gier))

func starte_trick(name_: String) -> bool:
	if trick != "" or sturz > 0.0:
		return false
	if name_ == "delfin" and (im_wasser or pos.y > 9.0):
		return false
	if name_ != "delfin" and (im_wasser or pos.y < 1.5):
		return false
	trick = name_
	trick_t = 0.0
	trick_winkel = 0.0
	nass_seit = -1.0
	return true

## lenk: x = rechts(+)/links, y = vor(+)/zurück, je -1..1; hebel 0..1
func schritt(dt: float, lenk: Vector2, hebel: float) -> void:
	zeit += dt
	schutz = maxf(0.0, schutz - dt)
	boost = maxf(0.0, boost - dt)
	var wasser := Strecke.welle(pos.x, pos.z, zeit)
	if sturz > 0.0:
		sturz -= dt
		vel *= exp(-2.5 * dt)
		pos += vel * dt
		pos.y = lerpf(pos.y, wasser - 0.6, 1.0 - exp(-5.0 * dt))
		_jetski(dt)
		if sturz <= 0.0:
			_wiedereinstieg()
		return

	gas += (clampf(hebel, 0.0, 1.0) - gas) * minf(1.0, 3.5 * dt)

	# Körperhaltung: Feder-Dämpfer (Trägheit des Fahrers)
	var nick_soll := lenk.y * deg_to_rad(34.0)
	var roll_soll := lenk.x * deg_to_rad(28.0)
	var salto := false
	if trick == "salto":
		trick_t += dt
		salto = true
		var rate := TAU / 1.15
		nick -= rate * dt
		trick_winkel += rate * dt
		nick_v = 0.0
		if trick_winkel >= TAU:
			nick += TAU
			trick = ""
			ereignis.emit("salto", pos.y)
	elif trick == "schraube":
		trick_t += dt
		var rate := TAU / 0.9
		schraube += rate * dt
		trick_winkel += rate * dt
		if trick_winkel >= TAU:
			schraube = 0.0
			trick = ""
			ereignis.emit("schraube", pos.y)
	elif trick == "delfin":
		trick_t += dt
		# abtauchen (Düsen nach oben) bis ins Wasser, dann aufrichten und herausschießen
		if im_wasser and nass_seit < 0.0:
			nass_seit = trick_t
		if nass_seit < 0.0:
			nick_soll = deg_to_rad(75.0 if trick_t < 0.3 else 150.0)
		elif trick_t - nass_seit < 0.15:
			nick_soll = deg_to_rad(110.0)
		else:
			nick_soll = deg_to_rad(8.0)
		if nass_seit >= 0.0 and trick_t > nass_seit + 0.3 and not im_wasser and pos.y > wasser + 1.0 and aufrecht().y > 0.6:
			trick = ""
			ereignis.emit("delfin", pos.y)
		elif trick_t > 4.5:
			trick = ""
	if not salto:
		var steif := 70.0 if trick == "delfin" else 34.0
		nick_v += (steif * (nick_soll - nick) - 11.0 * nick_v) * dt
		nick += nick_v * dt
	roll_v += (34.0 * (roll_soll - roll) - 11.0 * roll_v) * dt
	roll += roll_v * dt
	gier -= lenk.x * 1.45 * dt

	var oben := aufrecht()
	var hoehe := maxf(0.0, pos.y - wasser)
	var schub := G * SCHUB_MAX * gas * maxf(0.0, 1.0 - DRUCKVERLUST * hoehe)
	if boost > 0.0:
		schub *= 1.12
	# Der Fahrer gleicht bei mäßiger Neigung den Höhenverlust aus
	schub /= clampf(oben.y, 0.82, 1.0)
	if oben.y < 0.0 and trick == "salto":
		schub *= 0.25  # kopfüber nimmt man Gas weg
	var a := oben * schub + Vector3(0, -G, 0)

	var flach := Vector3(vel.x, 0, vel.z)
	a -= flach * (0.22 + 0.011 * flach.length()) * (0.7 if boost > 0.0 else 1.0)
	a.y -= vel.y * (0.65 + 0.03 * absf(vel.y))
	# Die Düsen geben Halt gegen seitliches Rutschen
	var vor := vorwaerts()
	var seit := flach - vor * flach.dot(vor)
	a -= seit * 1.3

	var tief := wasser - pos.y
	if tief > 0.0:
		var anteil := clampf(tief / 1.3, 0.0, 1.0)
		a.y += G * 1.25 * anteil
		a -= vel * 1.5 * anteil

	# Schlauch: ab 12 m zieht er zurück
	var zum_jet := jet_pos - pos
	var abstand := zum_jet.length()
	spannung = clampf((abstand - 10.0) / (SCHLAUCH - 10.0), 0.0, 1.0)
	if abstand > 12.0:
		a += zum_jet / abstand * (abstand - 12.0) * 0.9

	vel += a * dt
	pos += vel * dt

	zum_jet = jet_pos - pos
	if zum_jet.length() > SCHLAUCH:
		var n := -zum_jet.normalized()
		pos = jet_pos + n * SCHLAUCH
		var raus := vel.dot(n)
		if raus > 0.0:
			vel -= n * raus

	_wasserkontakt(wasser)
	_grenzen()
	_jetski(dt)

func _wasserkontakt(wasser: float) -> void:
	var war := im_wasser
	im_wasser = pos.y < wasser - 0.05
	if pos.y < -3.2:
		pos.y = -3.2
		vel.y = maxf(vel.y, 0.0)
	if im_wasser and not war:
		var tempo := vel.length()
		var haltung := aufrecht().y
		ereignis.emit("platsch", tempo)
		# Flach aufklatschen oder viel zu schnell eintauchen wirft ab.
		# Füße voran (aufrecht) oder kopfüber im Delfinsprung ist sauber.
		var flach := haltung > -0.3 and haltung < 0.6
		if schutz <= 0.0 and trick != "delfin" and ((flach and tempo > 7.5) or vel.y < -13.0 or trick == "salto"):
			stuerze()
		elif schutz <= 0.0 and trick == "schraube":
			stuerze()

func stuerze() -> void:
	sturz = 1.8
	trick = ""
	schraube = 0.0
	ereignis.emit("sturz", vel.length())

func _wiedereinstieg() -> void:
	var s := -pos.z
	pos = Vector3(clampf(pos.x, Strecke.mitte(s) - 16.0, Strecke.mitte(s) + 16.0), 2.5, pos.z)
	vel = Vector3(0, 2.0, 0)
	gier = atan2(-(Strecke.mitte(s + 15.0) - pos.x), 15.0)
	nick = 0.0
	roll = 0.0
	nick_v = 0.0
	roll_v = 0.0
	gas = 0.55
	schutz = 2.0

func _grenzen() -> void:
	var s := -pos.z
	var m := Strecke.mitte(s)
	var rand_ := Strecke.HALB - 2.0
	if absf(pos.x - m) > rand_:
		var seite := signf(pos.x - m)
		pos.x = m + seite * rand_
		if vel.x * seite > 0.0:
			vel.x *= -0.35
		ereignis.emit("ufer", 0.0)
	if s < -20.0:
		pos.z = 20.0
		vel.z = minf(vel.z, 0.0)
	if s > Strecke.LAENGE - 60.0:
		pos.z = -(Strecke.LAENGE - 60.0)
		vel.z = maxf(vel.z, 0.0)

func pruefe_felsen(felsen: Array) -> void:
	for f in felsen:
		var d := Vector2(pos.x - f.x, pos.z - f.y)
		if absf(d.y) < 6.0 and d.length() < f.z + 0.5 and pos.y < f.z * 1.1 and sturz <= 0.0:
			var n := d.normalized()
			pos.x = f.x + n.x * (f.z + 0.6)
			pos.z = f.y + n.y * (f.z + 0.6)
			var tempo := vel.length()
			vel = Vector3(n.x, 0.3, n.y) * 4.0
			if schutz <= 0.0 and tempo > 6.0:
				stuerze()

## Der Jetski-Fahrer folgt versetzt hinterher, der Schlauch zieht ihn mit
func _jetski(dt: float) -> void:
	var vor := vorwaerts()
	var links := Vector3(vor.z, 0, -vor.x)
	var ziel := Vector3(pos.x, 0, pos.z) + vor * 0.5 + links * 2.4
	var d := ziel - Vector3(jet_pos.x, 0, jet_pos.z)
	var soll := Vector3(vel.x, 0, vel.z) + d * 1.6
	jet_vel = jet_vel.lerp(soll.limit_length(22.0), 1.0 - exp(-2.2 * dt))
	jet_pos += jet_vel * dt
	var s := -jet_pos.z
	jet_pos.x = clampf(jet_pos.x, Strecke.mitte(s) - Strecke.HALB + 2.0, Strecke.mitte(s) + Strecke.HALB - 2.0)
	jet_pos.y = Strecke.welle(jet_pos.x, jet_pos.z, zeit)
	var fahrt := jet_vel if jet_vel.length() > 2.0 else Vector3(pos.x - jet_pos.x, 0, pos.z - jet_pos.z)
	jet_gier = lerp_angle(jet_gier, atan2(-fahrt.x, -fahrt.z), 1.0 - exp(-2.5 * dt))
