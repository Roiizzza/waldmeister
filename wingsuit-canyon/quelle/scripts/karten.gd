class_name Karten
## Aussehen und Gelände der Karten sowie die zehn Parkour-Level.
## art: schlucht (Felswände), mauer (Tempelgang), hoehle (geschlossener Tunnel), stadt (Häuser), himmel (Wolkenmeer)

const SAND := {flach_a = Color(0.797, 0.594, 0.437), flach_b = Color(0.906, 0.742, 0.576), ritze = Color(0.485, 0.304, 0.235)}

## Gesteinsschichten als Farbverlauf, von oben nach unten; "" = die Textur des Grand Canyon
const SCHICHTEN := {
	kalk = [Color("8c8a7a"), Color("a3a08c"), Color("6f7164"), Color("98947f"), Color("5d6257"), Color("8c8a7a")],
	eis = [Color("cfe6f2"), Color("9fcbe2"), Color("e8f4f9"), Color("7fb4d3"), Color("c3e0ee"), Color("a9d2e6"), Color("cfe6f2")],
	basalt = [Color("3a3234"), Color("2a2426"), Color("4a3b38"), Color("241f22"), Color("3d2f2d"), Color("3a3234")],
	kristall = [Color("6b5470"), Color("4a3b5c"), Color("80627c"), Color("3d3654"), Color("6d4f66"), Color("6b5470")],
	insel = [Color("8d7663"), Color("a58c74"), Color("6f5a4c"), Color("977f6a"), Color("8d7663")],
	tempel = [Color("c9a873"), Color("b8925d"), Color("d3b785"), Color("a9834f"), Color("c9a873")],
	sturm = [Color("5e6470"), Color("474c58"), Color("6f7480"), Color("3c414c"), Color("5e6470")],
}

## Ringe je Karte: Sorte (0 Feuer, 1 Blitze, 2 Kristallzacken, 3 Wirbel), Farbe innen, Mitte, außen
const RINGE := {
	canyon = [0, Color(1.0, 0.95, 0.60), Color(1.0, 0.48, 0.04), Color(0.80, 0.06, 0.0)],
	wald = [3, Color(1.0, 1.0, 0.70), Color(1.0, 0.72, 0.10), Color(0.75, 0.32, 0.0)],
	eis = [2, Color(0.92, 1.0, 1.0), Color(0.10, 0.62, 1.0), Color(0.02, 0.16, 0.72)],
	stadt = [1, Color(1.0, 1.0, 0.80), Color(1.0, 0.72, 0.05), Color(0.90, 0.25, 0.0)],
	vulkan = [0, Color(0.95, 1.0, 0.80), Color(0.25, 1.0, 0.35), Color(0.0, 0.42, 0.25)],
	hoehle = [2, Color(1.0, 0.98, 0.75), Color(1.0, 0.70, 0.10), Color(0.75, 0.25, 0.0)],
	himmel = [3, Color(1.0, 0.86, 0.38), Color(1.0, 0.30, 0.06), Color(0.85, 0.02, 0.30)],
	tempel = [3, Color(0.90, 1.0, 1.0), Color(0.05, 0.85, 0.95), Color(0.0, 0.30, 0.65)],
	neon = [0, Color(0.92, 1.0, 1.0), Color(0.10, 0.95, 1.0), Color(0.25, 0.10, 1.0)],
	sturm = [1, Color(1.0, 1.0, 0.90), Color(1.0, 0.85, 0.20), Color(0.70, 0.35, 1.0)],
	boden = [0, Color(1.0, 1.0, 0.92), Color(1.0, 0.22, 0.12), Color(0.60, 0.0, 0.18)],
	kontrolle = [0, Color(0.92, 0.98, 1.0), Color(0.12, 0.50, 1.0), Color(0.08, 0.05, 0.80)],
	ziel = [3, Color(1.0, 1.0, 0.85), Color(1.0, 0.82, 0.10), Color(1.0, 0.35, 0.0)],
}

const KARTEN := {
	canyon = {art = "schlucht", gefaelle = 0.26, weit = 0.0, hoch = 1.0, schmal = 0.0, flach_a = SAND.flach_a, flach_b = SAND.flach_b, ritze = SAND.ritze, dunst = true, deko = [["busch", 18, 0.9, 2.0, false]], h = [11.0, 37.0]},
	wald = {art = "schlucht", gefaelle = 0.22, weit = 6.0, hoch = 0.75, schmal = 0.95, schichten = "kalk", flach_a = Color(0.26, 0.42, 0.14), flach_b = Color(0.44, 0.56, 0.20), flach_ab = 0.52, ritze = Color(0.20, 0.24, 0.16), moos = 0.95, moos_farbe = Color(0.23, 0.42, 0.13),
		tief = Color(0.05, 0.36, 0.33), mittel = Color(0.16, 0.60, 0.50), dunst = true, deko = [["baum", 20, 2.2, 4.6, false], ["baum", 16, 3.0, 5.5, true], ["farn", 26, 1.2, 2.6, false]], h = [12.0, 36.0], wetter = "blaetter"},
	eis = {art = "schlucht", gefaelle = 0.16, weit = 7.0, hoch = 0.95, schmal = 0.85, schichten = "eis", flach_a = Color(0.80, 0.88, 0.95), flach_b = Color(0.95, 0.98, 1.0), flach_ab = 0.55, ritze = Color(0.30, 0.58, 0.78), glatt = 0.7, hell = 1.35,
		tief = Color(0.02, 0.22, 0.36), mittel = Color(0.10, 0.48, 0.62), grund_a = Color(0.35, 0.50, 0.58), grund_b = Color(0.60, 0.74, 0.80), dunst = true, deko = [["tanne", 16, 2.0, 4.0, false], ["tanne", 14, 2.6, 4.6, true]], h = [10.0, 34.0], wetter = "schnee"},
	stadt = {art = "stadt", gefaelle = 0.0, kurven = 0.42, weit = 7.0, hoch = 1.0, schmal = 1.0, flach_a = Color(0.42, 0.42, 0.43), flach_b = Color(0.52, 0.51, 0.50), ritze = Color(0.2, 0.2, 0.2), tief = Color(0.04, 0.24, 0.30), mittel = Color(0.12, 0.44, 0.48), deko = [["laterne", 8, 1.0, 1.0, false], ["baum", 9, 1.6, 2.4, false]], h = [9.0, 34.0]},
	vulkan = {art = "schlucht", gefaelle = 0.20, weit = 3.0, hoch = 1.0, schmal = 0.80, schichten = "basalt", flach_a = Color(0.20, 0.17, 0.17), flach_b = Color(0.33, 0.28, 0.26), ritze = Color(0.10, 0.05, 0.05), glut = 1.0, lava = true, hell = 1.15, deko = [["glut", 12, 0.4, 1.3, false]], h = [12.0, 34.0], wetter = "funken"},
	hoehle = {art = "hoehle", gefaelle = 0.10, weit = 10.0, hoch = 1.0, schmal = 1.0, decke = 27.0, schichten = "kristall", flach_a = Color(0.42, 0.33, 0.44), flach_b = Color(0.58, 0.46, 0.56), ritze = Color(0.16, 0.09, 0.20), hell = 1.5, tief = Color(0.02, 0.30, 0.45), mittel = Color(0.08, 0.62, 0.78), grund_a = Color(0.25, 0.35, 0.55), grund_b = Color(0.35, 0.60, 0.80), deko = [["kristall", 13, 0.7, 2.6, false], ["kristallb", 10, 0.7, 2.4, false], ["kristallc", 12, 0.9, 3.0, "wand"]], h = [6.0, 17.0], wetter = "glitzer"},
	himmel = {art = "himmel", gefaelle = 0.0, kurven = 0.55, weit = 60.0, hoch = 1.0, schmal = 1.0, schichten = "insel", schicht_laenge = 30.0, flach_a = Color(0.33, 0.56, 0.18), flach_b = Color(0.55, 0.72, 0.28), flach_ab = 0.50, ritze = Color(0.35, 0.25, 0.20), moos = 0.35, moos_farbe = Color(0.36, 0.55, 0.20), deko = [], h = [9.0, 36.0]},
	tempel = {art = "mauer", gefaelle = 0.12, kurven = 0.5, weit = 7.5, hoch = 1.0, schmal = 1.0, schichten = "tempel", schicht_laenge = 60.0, flach_a = Color(0.66, 0.56, 0.36), flach_b = Color(0.80, 0.70, 0.48), ritze = Color(0.30, 0.22, 0.13), quader = 1.0, moos = 0.55, moos_farbe = Color(0.30, 0.42, 0.14), tief = Color(0.05, 0.34, 0.28), mittel = Color(0.20, 0.56, 0.42), dunst = true, deko = [["baum", 9, 1.6, 3.0, false], ["farn", 24, 1.0, 2.2, false], ["baum", 12, 2.6, 4.6, true]], h = [10.0, 31.0], wetter = "blaetter"},
	neon = {art = "stadt", gefaelle = 0.0, kurven = 0.60, weit = 5.0, hoch = 1.25, schmal = 1.0, nacht = 1.0, flach_a = Color(0.20, 0.21, 0.26), flach_b = Color(0.28, 0.29, 0.35), ritze = Color(0.08, 0.08, 0.12), tief = Color(0.01, 0.08, 0.14), mittel = Color(0.04, 0.16, 0.24), deko = [["laterne", 10, 1.0, 1.0, false]], h = [9.0, 34.0], wetter = "regen"},
	sturm = {art = "schlucht", gefaelle = 0.26, weit = 1.0, hoch = 1.1, schmal = 0.67, schichten = "sturm", flach_a = Color(0.34, 0.37, 0.40), flach_b = Color(0.46, 0.49, 0.52), ritze = Color(0.12, 0.13, 0.17), glatt = 0.35, hell = 1.1, tief = Color(0.02, 0.12, 0.17), mittel = Color(0.10, 0.28, 0.34), grund_a = Color(0.3, 0.33, 0.36), grund_b = Color(0.45, 0.48, 0.52), dunst = true, deko = [["tanne", 10, 1.6, 3.0, false], ["busch", 14, 0.9, 2.0, false]], h = [11.0, 36.0], wetter = "sturm"},
}

## Licht der Karten, dieselben Angaben wie ZEITEN in spiel.gd
const LICHT := {
	wald = {az=38.0, el=36.0, sonne=Color(1.0, 0.95, 0.80), kraft=1.65, oben=Color(0.28, 0.52, 0.74), unten=Color(0.80, 0.90, 0.88), schein=Color(1.0, 0.96, 0.80), berg=Color(0.24, 0.38, 0.34), umg=Color(0.64, 0.76, 0.74), umk=0.68, nebel=Color(0.76, 0.86, 0.83), dichte=0.0062, staub=0.35},
	eis = {az=28.0, el=24.0, sonne=Color(1.0, 0.93, 0.86), kraft=1.45, oben=Color(0.14, 0.38, 0.74), unten=Color(0.80, 0.90, 0.97), schein=Color(1.0, 0.92, 0.82), berg=Color(0.45, 0.58, 0.74), umg=Color(0.60, 0.72, 0.92), umk=0.62, nebel=Color(0.76, 0.87, 0.95), dichte=0.0040, staub=0.0},
	stadt = {az=30.0, el=40.0, sonne=Color(1.0, 0.95, 0.86), kraft=1.6, oben=Color(0.20, 0.46, 0.82), unten=Color(0.78, 0.87, 0.94), schein=Color(1.0, 0.95, 0.82), berg=Color(0.5, 0.6, 0.7), umg=Color(0.66, 0.74, 0.88), umk=0.66, nebel=Color(0.76, 0.84, 0.91), dichte=0.0038, staub=0.1, berge=0.0},
	vulkan = {az=12.0, el=20.0, sonne=Color(1.0, 0.56, 0.32), kraft=1.0, oben=Color(0.12, 0.07, 0.09), unten=Color(0.52, 0.20, 0.10), schein=Color(1.0, 0.36, 0.10), berg=Color(0.10, 0.05, 0.05), umg=Color(0.86, 0.56, 0.48), umk=0.92, nebel=Color(0.40, 0.15, 0.09), dichte=0.0058, staub=0.3},
	hoehle = {az=10.0, el=60.0, sonne=Color(0.60, 0.72, 1.0), kraft=0.55, oben=Color(0.03, 0.03, 0.08), unten=Color(0.10, 0.12, 0.26), schein=Color(0.3, 0.5, 0.8), berg=Color(0.05, 0.05, 0.10), umg=Color(0.74, 0.66, 0.88), umk=1.05, nebel=Color(0.10, 0.14, 0.26), dichte=0.0085, staub=0.0, berge=0.0, schatten=false},
	himmel = {az=34.0, el=30.0, sonne=Color(1.0, 0.90, 0.76), kraft=1.8, oben=Color(0.15, 0.42, 0.86), unten=Color(0.66, 0.82, 0.96), schein=Color(1.0, 0.86, 0.66), berg=Color(0.7, 0.8, 0.9), umg=Color(0.70, 0.76, 0.94), umk=0.66, nebel=Color(0.72, 0.85, 0.96), dichte=0.0018, staub=0.0, berge=0.0},
	tempel = {az=24.0, el=28.0, sonne=Color(1.0, 0.82, 0.55), kraft=1.9, oben=Color(0.26, 0.46, 0.66), unten=Color(0.94, 0.84, 0.66), schein=Color(1.0, 0.82, 0.52), berg=Color(0.34, 0.40, 0.26), umg=Color(0.74, 0.72, 0.66), umk=0.66, nebel=Color(0.88, 0.80, 0.62), dichte=0.0046, staub=0.2},
	neon = {az=-20.0, el=36.0, sonne=Color(0.60, 0.66, 1.0), kraft=0.55, oben=Color(0.02, 0.02, 0.07), unten=Color(0.20, 0.10, 0.30), schein=Color(0.6, 0.3, 0.8), berg=Color(0.1, 0.1, 0.2), umg=Color(0.50, 0.44, 0.86), umk=0.62, nebel=Color(0.17, 0.10, 0.28), dichte=0.0062, staub=0.0, berge=0.0, sterne=0.5},
	sturm = {az=18.0, el=32.0, sonne=Color(0.70, 0.80, 1.0), kraft=0.95, oben=Color(0.07, 0.09, 0.14), unten=Color(0.30, 0.35, 0.44), schein=Color(0.5, 0.6, 0.8), berg=Color(0.10, 0.12, 0.17), umg=Color(0.52, 0.60, 0.80), umk=0.62, nebel=Color(0.25, 0.30, 0.38), dichte=0.0074, staub=0.55},
}

## tempo in m/s, abst = Meter zwischen zwei Aufgaben, ring = Radius der Ringe, wander = Anteil wandernder Ringe
## folge: Aufgaben in Reihenfolge, "k" = Kontrollpunkt
const LEVEL := [
	{name = "Grand Canyon", karte = "canyon", licht = 0, tipp = "Flieg durch jeden Ring", tempo = 39.0, abst = 72.0, ring = 4.0, wander = 0.0, versatz = 0.0, schmal = 1.0,
		folge = "ring nadel ring nadel tor k bruecke nadel ring nadel2 k seil nadel tor nadel2 ring tor"},
	{name = "Nebelwald", karte = "wald", licht = "wald", tipp = "Slalom durch die Felssäulen", tempo = 41.0, abst = 69.0, ring = 3.95, wander = 0.15, versatz = 1.7,
		folge = "ring nadel2 nadel ring seil nadel2 k nadel2 kondor nadel tor nadel2 k kondor nadel2 ring nadel2 tor nadel2 nadel"},
	{name = "Eisfjord", karte = "eis", licht = "eis", tipp = "Triff das Loch in der Eiswand", tempo = 43.0, abst = 63.0, ring = 3.7, wander = 0.2, versatz = 3.1,
		folge = "ring bruecke nadel2 tor ring nadel k nadel2 tor kondor nadel2 tor k bruecke nadel2 tor nadel2 kondor tor nadel tor"},
	{name = "Großstadt", karte = "stadt", licht = "stadt", tipp = "Achte auf die Abrissbirnen", tempo = 43.5, abst = 67.0, ring = 3.8, wander = 0.15, versatz = 0.9,
		folge = "ring steg pendel drohne steg k pendel drohne steg pendel ring pendel k drohne pendel steg pendel drohne steg pendel ring"},
	{name = "Vulkan", karte = "vulkan", licht = "vulkan", tipp = "Warte die Lavafontänen ab", tempo = 44.0, abst = 66.0, ring = 3.7, wander = 0.25, versatz = 4.4,
		folge = "ring fontaene nadel fontaene2 tor k fontaene bruecke fontaene2 nadel2 fontaene k tor fontaene2 nadel2 fontaene2 ring tor fontaene2 fontaene"},
	{name = "Kristallhöhle", karte = "hoehle", licht = "hoehle", tipp = "Über dir ist die Decke", tempo = 46.5, abst = 58.0, ring = 2.8, wander = 0.2, versatz = 2.2,
		folge = "ring zapfen stein zapfen2 stein k zapfen2 kondor ring zapfen2 stein tor k zapfen2 stein zapfen2 kondor tor zapfen2 stein zapfen2 tor"},
	{name = "Himmelsinseln", karte = "himmel", licht = "himmel", tipp = "Seitenwind drückt dich weg", tempo = 47.0, abst = 64.0, ring = 3.4, wander = 0.5, versatz = 5.2,
		folge = "ring insel wind insel2 ring k insel2 wind ring insel2 ballon k wind insel2 ring wind insel2 ballon k wind insel2 ring insel2 wind ring"},
	{name = "Tempel der Wächter", karte = "tempel", licht = "tempel", tipp = "Die Tore gehen auf und zu", tempo = 47.0, abst = 68.0, ring = 3.6, wander = 0.2, versatz = 1.1,
		folge = "ring schieber rotor ring tor k pendel schieber ring rotor tor k schieber pendel rotor schieber k tor pendel ring rotor schieber tor"},
	{name = "Neonstadt", karte = "neon", licht = "neon", tipp = "Laser wandern, achte auf ihren Takt", tempo = 49.0, abst = 63.0, ring = 3.5, wander = 0.4, versatz = 3.7,
		folge = "ring laser2 steg laser drohne k schieber laser2 ring steg laser2 k pendel laser2 drohne schieber laser2 k steg laser2 schieber laser2 pendel laser2"},
	{name = "Sturmnacht", karte = "sturm", licht = "sturm", tipp = "Alles auf einmal. Viel Glück!", tempo = 51.0, abst = 62.0, ring = 3.75, wander = 0.35, versatz = 2.8,
		folge = "ring nadel2 tor wind rotor k bruecke pendel nadel2 tor fontaene2 k wind rotor laser2 tor nadel2 k schieber pendel rotor tor laser2 k nadel2 schieber tor rotor laser2 tor"},
]

## Verfolgungsjagd: drei Etappen, danach wieder von vorn und schneller. level = Nummer in LEVEL für Karte und Licht
const JAGD_LAENGE := 1500.0
const JAGD := [
	{jaeger = "lawine", level = 2, name = "LAWINE!", tipp = "Ringe bringen Vorsprung", vorrat = ["ring", "ring", "nadel", "nadel2", "tor", "bruecke", "kondor"]},
	{jaeger = "lava", level = 4, name = "LAVAWELLE!", tipp = "Pass auf die Fontänen auf", vorrat = ["ring", "ring", "fontaene", "nadel2", "tor", "fontaene2", "bruecke"]},
	{jaeger = "drache", level = 9, name = "DRACHE!", tipp = "Weich seinen Feuerbällen aus", vorrat = ["ring", "ring", "nadel2", "tor", "wind", "pendel", "rotor", "bruecke"]},
]

static func verlauf(namen: String) -> GradientTexture2D:
	var f: Array = SCHICHTEN[namen]; var g := Gradient.new(); var o := PackedFloat32Array(); var c := PackedColorArray(); var n := f.size() * 3
	for i in n + 1:   # drei Durchläufe mit etwas Unruhe, damit die Bänder nicht gleichmäßig wirken
		o.append(clampf((i + 0.35 * sin(i * 2.3)) / float(n), 0.0, 1.0) if i > 0 and i < n else i / float(n)); var q: Color = f[i % f.size()]; c.append(q.darkened(0.10 * absf(sin(i * 1.9))) if i > 0 and i < n else f[0])
	g.offsets = o; g.colors = c
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 4; t.height = 256; t.fill_from = Vector2(0, 0); t.fill_to = Vector2(0, 1); return t
