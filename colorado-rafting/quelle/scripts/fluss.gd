class_name Fluss
## Verlauf des Flusses. s ist die Strecke flussabwärts in Metern (s = -z).

const ABSCHNITT := 600.0  ## Länge eines Streckenabschnitts bis zum nächsten Felsbogen
static var zeit := 0.0

static func mitte(s: float) -> float:
	return smoothstep(30.0, 220.0, s) * (25.0 * sin(s * 0.0195) + 7.5 * sin(s * 0.043 + 1.3))

static func steigung(s: float) -> float:
	return (mitte(s + 0.5) - mitte(s - 0.5))

## Wie viel länger der Weg in der Kurve ist als die Strecke s
static func laenge(s: float) -> float:
	var st := steigung(s)
	return sqrt(1.0 + st * st)

## Krümmung: > 0 biegt nach rechts
static func kurve(s: float) -> float:
	return (mitte(s + 2.0) - 2.0 * mitte(s) + mitte(s - 2.0)) / 4.0

static func breite(s: float) -> float:
	return (6.4 + 1.2 * sin(s * 0.019 + 0.7) + 0.6 * sin(s * 0.047)) * laenge(s)

## 0 = ruhiges Wasser, 1 = Stromschnelle
static func wild(s: float) -> float:
	return (0.34 + 0.66 * smoothstep(0.0, 0.7, sin(s * 0.0299 - 1.0))) * smoothstep(25.0, 70.0, s)

const FALL_ERSTER := 240.0   ## erste Wasserfallkante
const FALL_ABSTAND := 210.0
const FALL_HOEHE := 4.4
const FALL_LAENGE := 3.5

## Höhe des Wasserspiegels: ebene Stücke, dazwischen Wasserfälle. Muss zu wellen.gdshaderinc passen.
static func pegel(s: float) -> float:
	var q := (s - FALL_ERSTER) / FALL_ABSTAND
	if q < 0.0: return 0.0
	return -FALL_HOEHE * (floorf(q) + smoothstep(0.0, FALL_LAENGE / FALL_ABSTAND, q - floorf(q)))

## Nächste Wasserfallkante ab s
static func kante(s: float) -> float:
	return FALL_ERSTER + maxf(0.0, ceilf((s - FALL_ERSTER) / FALL_ABSTAND)) * FALL_ABSTAND

## Muss zu shaders/wellen.gdshaderinc passen.
static func welle(x: float, s: float) -> float:
	var a := sin(s * 0.9 + x * 0.5 - zeit * 2.2) * 0.5 + sin(s * 0.53 - x * 0.8 - zeit * 1.5) * 0.5
	return a * (0.08 + 0.58 * wild(s))
