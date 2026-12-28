# Flyboard Fjord

Jetski-Flyboard im Fjord, Hochformat, Godot 4.5.1 (Compatibility-Renderer). Web-Export liegt eine Ebene höher.

**Steuerung:** links ziehen = neigen (vor = schneller, seitlich = Kurve), rechts Gashebel (bleibt stehen). Knöpfe SALTO, SCHRAUBE, DELFIN. PC: W/S A/D, Pfeil hoch/runter oder Leertaste/Umschalt für Gas, 1/2/3 Tricks, P Pause.

**Modi:** Rennen (1.200 m, 12 Tore, 3 Gegner, jedes verpasste Tor +2 s) und Freestyle (90 s, Punkte mit Serien).

**Physik** (`scripts/physik.gd`): Der Schub wirkt entlang der Körperachse, Pumpe mit Verzögerung, Druckverlust je Meter Höhe, 18 m Schlauch, Luft- und Wasserwiderstand, Auftrieb. Flaches Aufklatschen wirft ab, sauberes Eintauchen nicht.

**Grafik:** Rauschtexturen, Normal- und Rauheitsverlauf am Ufer, vorberechnete Verschattung, Abendhimmel, weiche Schatten, Wasserspiegelung, Streulicht in Wellenkämmen, Gischt, Sonnenstrahlen, Tempo-Unschärfe, Farbstimmung. „Grafik: Schnell“ schaltet Spiegelung und Schatten ab.

**Testen:** `godot --headless -s res://test/physik_test.gd`
**Export:** `godot --headless --export-release Web ../index.html`, danach `start.jpg` daneben lassen.

Spielstand: `flyboard-fjord-stand.cfg`. Modelle, Texturen, Klänge und Musik werden im Projekt selbst erzeugt.
