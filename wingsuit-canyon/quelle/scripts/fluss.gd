class_name Fluss
## Verlauf der Schlucht. s ist die Strecke in Metern (s = -z). Alles fällt mit GEFAELLE ab.

const ABSCHNITT := 1000.0   ## Länge einer Welt im Endlosflug
const GEFAELLE := 0.26
const BECKEN := 110.0        ## Abstand der Wasserfälle
const FALL_LAENGE := 7.0
static var zeit := 0.0
# Diese Werte setzt jede Karte (scripts/karten.gd); die Vorgaben gehören zum Endlosflug
static var gefaelle := GEFAELLE
static var kurven := 1.0          ## Ausschlag der Kurven
static var versatz := 0.0         ## verschiebt den Verlauf, damit jede Karte anders liegt
static var schmal := 0.0          ## feste Enge, 0 = wird mit der Strecke enger
static var ufer := 1.0            ## Breite des Flusses

static func mitte(s: float) -> float:
	return kurven * smoothstep(40.0, 420.0, s) * (46.0 * sin(s * 0.0098 + versatz) + 12.0 * sin(s * 0.0241 + 1.3 + versatz * 2.0))
static func steigung(s: float) -> float: return mitte(s + 0.5) - mitte(s - 0.5)
static func laenge(s: float) -> float:
	var st := steigung(s); return sqrt(1.0 + st * st)
static func kurve(s: float) -> float: return (mitte(s + 4.0) - 2.0 * mitte(s) + mitte(s - 4.0)) / 16.0
static func breite(s: float) -> float: return ufer * (5.6 + 1.1 * sin(s * 0.013 + 0.7) + 0.5 * sin(s * 0.047)) * laenge(s)
## Verengung: 1 am Start, 0,5 nach 6 km, nie unter 0,3
static func enge(s: float) -> float: return schmal if schmal > 0.0 else maxf(0.3, 1.0 / (1.0 + maxf(s, 0.0) / 6000.0))
static func wild(s: float) -> float: return 0.12 + 0.35 * smoothstep(0.1, 0.8, sin(s * 0.021))
## Gedachte schiefe Ebene, auf die sich Flughöhe und Felswände beziehen
static func glatt(s: float) -> float: return -gefaelle * s
## Wasserspiegel, muss zu wellen.gdshaderinc passen
static func pegel(s: float) -> float:
	var q := s / BECKEN
	return -gefaelle * BECKEN * (floorf(q) + smoothstep(0.0, FALL_LAENGE / BECKEN, q - floorf(q)))
