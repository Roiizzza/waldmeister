class_name Kurs
## Die ganze Rennstrecke in einer Formel. s ist die Strecke in Metern (s = -z).
## Wüste auf dem Plateau -> Felspfad an der rechten Wand -> Flug durch die Schlucht -> Wildwasser.

enum { AUTO, RAD, FLUG, KANU }
const AUTO_ENDE := 1920.0
const RAD_ENDE := 2800.0
const FLUG_ENDE := 5110.0   ## AUTO_ENDE + 29 Wasserfallbecken
const ZIEL := 6260.0
const GRENZEN := [0.0, AUTO_ENDE, RAD_ENDE, FLUG_ENDE, ZIEL]
const STEG := FLUG_ENDE + 74.0
const GEFAELLE := 0.26
const BECKEN := 110.0
const TIEFE := 72.0         ## so tief liegt der Fluss an der Abbruchkante unter dem Plateau
const PFAD := 1.55          ## halbe Breite des Felspfads
const FALL1 := FLUG_ENDE + 230.0   ## kleine Wasserfälle auf der Kajakstrecke
const FALLABSTAND := 175.0
const FALLHOEHE := 4.4
static var zeit := 0.0
static var phase := 0.0
static var luecken := []    ## Lücken im Felspfad als [s, Länge]

static func etappe(s: float) -> int: return AUTO if s < AUTO_ENDE else RAD if s < RAD_ENDE else FLUG if s < FLUG_ENDE else KANU

static func mitte(s: float) -> float:
	return smoothstep(20.0, 260.0, s) * (30.0 * sin(s * 0.0105 + phase) + 13.0 * sin(s * 0.0265 + 2.0 * phase + 1.0)) - 0.0
## Abstand des Weges von der Flussmitte: der Pfad liegt an der rechten Wand
static func versatz(s: float) -> float:
	return (26.0 + 1.6 * sin(s * 0.023 + phase)) * smoothstep(AUTO_ENDE - 420.0, AUTO_ENDE - 60.0, s) * (1.0 - smoothstep(RAD_ENDE + 5.0, RAD_ENDE + 190.0, s))
static func weg(s: float) -> float: return mitte(s) + versatz(s)
static func steigung(s: float) -> float: return weg(s + 0.5) - weg(s - 0.5)
static func fluss_steigung(s: float) -> float: return mitte(s + 0.5) - mitte(s - 0.5)
static func laenge(s: float) -> float:
	var st := steigung(s); return sqrt(1.0 + st * st)
static func kurve(s: float) -> float: return (weg(s + 4.0) - 2.0 * weg(s) + weg(s - 4.0)) / 16.0

static func breite(s: float) -> float:
	var st := fluss_steigung(s); var k := smoothstep(FLUG_ENDE - 60.0, FLUG_ENDE + 40.0, s)
	return (5.6 + 1.0 * sin(s * 0.013 + phase) + 0.5 * sin(s * 0.047) + 1.3 * k) * sqrt(1.0 + st * st)
static func enge(s: float) -> float:
	return lerpf(lerpf(0.95, 0.62, smoothstep(RAD_ENDE, FLUG_ENDE - 200.0, s)), 0.85, smoothstep(FLUG_ENDE, FLUG_ENDE + 100.0, s))
static func wild(s: float) -> float:
	if s < FLUG_ENDE: return 0.18
	return 0.18 + smoothstep(FLUG_ENDE + 110.0, FLUG_ENDE + 170.0, s) * (0.20 + 0.60 * smoothstep(0.0, 0.7, sin(s * 0.0299 + phase)))

## Gedachte glatte Höhe des Flusstals
static func glatt(s: float) -> float:
	if s < FLUG_ENDE: return -TIEFE - GEFAELLE * maxf(0.0, s - AUTO_ENDE)
	var d := s - FLUG_ENDE
	return -TIEFE - GEFAELLE * (FLUG_ENDE - AUTO_ENDE) - GEFAELLE * BECKEN * smoothstep(0.0, 40.0, d) - FALLHOEHE * maxf(0.0, (s - FALL1) / FALLABSTAND + 0.5)
static func pegel(s: float) -> float:
	if s < AUTO_ENDE: return -TIEFE
	if s < FLUG_ENDE + 20.0:
		var q := (s - AUTO_ENDE) / BECKEN
		return -TIEFE - GEFAELLE * BECKEN * (floorf(q) + smoothstep(0.0, 7.0 / BECKEN, q - floorf(q)))
	var u := -TIEFE - GEFAELLE * (FLUG_ENDE - AUTO_ENDE) - GEFAELLE * BECKEN
	var q := (s - FALL1) / FALLABSTAND
	return u if q < 0.0 else u - FALLHOEHE * (floorf(q) + smoothstep(0.0, 3.5 / FALLABSTAND, q - floorf(q)))
## Nächste Wasserfallkante der Kajakstrecke ab s
static func kante(s: float) -> float: return FALL1 + maxf(0.0, ceilf((s - FALL1) / FALLABSTAND)) * FALLABSTAND

## Höhenverlauf der Wüstenpiste mit Kuppen
static func kuppen(s: float) -> float:
	return (2.3 * sin(s * 0.030 + phase) + 1.2 * sin(s * 0.069 + 1.0)) * smoothstep(60.0, 220.0, s) * (1.0 - smoothstep(AUTO_ENDE - 260.0, AUTO_ENDE - 90.0, s))
## Höhe des Pfads über Kurs.glatt
static func pfadhoehe(s: float) -> float: return lerpf(TIEFE, 47.0, clampf((s - AUTO_ENDE) / (RAD_ENDE - AUTO_ENDE), 0.0, 1.0))
## Fahrbahnhöhe von Buggy und Rad
static func bahnhoehe(s: float) -> float:
	return kuppen(s) if s < AUTO_ENDE else glatt(s) + pfadhoehe(s)
static func in_luecke(s: float, rand := 0.0) -> bool:
	for l in luecken:
		if s > l[0] + rand and s < l[0] + l[1] - rand: return true
	return false

## Muss zu shaders/wellen.gdshaderinc passen.
static func welle(x: float, s: float) -> float:
	var a := sin(s * 0.9 + x * 0.5 - zeit * 2.2) * 0.5 + sin(s * 0.53 - x * 0.8 - zeit * 1.5) * 0.5
	return a * (0.08 + 0.58 * wild(s))
