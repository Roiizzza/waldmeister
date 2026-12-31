# Spielwiese

Startseite mit Auswahl: Waldmeister, Goldwäscher, Tiefenrausch (three.js, jeweils eine HTML-Datei).
Benötigt Internet für three.js (cdnjs) und Google Fonts. Spielstände liegen im localStorage des Browsers.

## Hauptspiel Wüstensauger

`wuestensauger/` ist das Hauptspiel und steht ganz oben auf der Startseite. Neue Mechaniken entstehen dort zuerst.

## Meeresreiniger

`meeresreiniger/` ist eine Unterwasser-Variante von Wüstensauger (gleiche Steuerung, Menüs und Shop-Aufbau, Meeres-Farbwelt). Neu: Schwimmen, Atemluft und Wrackbergung.

## Zusammenarbeit und Änderungsprotokoll

Alle Regeln stehen in `CLAUDE.md` (auch für Claude-Sitzungen verbindlich).
Kurz: Vor dem Arbeiten `git pull` und `git config user.name "Dein Name"`. Nach jeder Änderung
`python3 tools/log.py <spiel> <neu|besser|fix> "Text"` ausführen, dann committen und pushen.
Die Startseite zeigt das Protokoll (filterbar nach Spiel, Art und Person) und den automatisch erzeugten Verlauf aller Commits.

**Wichtig für alle:** Jedes Spiel bleibt in seinem eigenen Ordner und darf andere Spiele und deren Speicherstände nicht verändern. Details stehen in `CLAUDE.md` unter „Spiele sind voneinander getrennt“.

## Timber & Craft

`timber-craft/` ist ein Godot-4.3-Web-Export (Compatibility-Renderer, ohne Threads). Fällen, verarbeiten, verkaufen, aufrüsten. Läuft auf Handy (Touch-Joystick) und PC. Der Spielstand liegt unter dem localStorage-Schlüssel `timber-craft:save`.

## Sunshy

`sunshy/` ist ein Godot-4.7.2-Web-Export (Compatibility-Renderer, ohne Threads). Schattenrätsel mit 100 Leveln: Sonne über den Bogen ziehen, bis ein Schattenweg zur Kellertür führt. Läuft auf Handy (Touch) und PC (Maus oder Pfeiltasten + Leertaste). Der Spielstand liegt unter dem localStorage-Schlüssel `sunshy:save`.

## Grand Canyon Survival

`grand-canyon/` ist ein Godot-4.4.1-Web-Export (ohne Threads), Quelle in `grand-canyon/quelle/`. Spielstand: `grand-canyon-save.cfg`. Adminbereich zum Testen: `grand-canyon/?admin=1`.

## Colorado Rafting

`colorado-rafting/` ist ein Godot-4.5.1-Web-Export (ohne Threads), Quelle in `colorado-rafting/quelle/`. Spielstand: `colorado-rafting-stand.cfg`.

## Wingsuit Canyon

`wingsuit-canyon/` ist ein Godot-4.5.1-Web-Export (ohne Threads), Quelle in `wingsuit-canyon/quelle/`. Spielstand: `wingsuit-canyon-stand.cfg`.

## Canyon Race

Rennen mit Buggy, Mountainbike, Wingsuit und Kajak. Web-Export aus Godot 4.5.1 (ohne Threads), Quelltext in `canyon-race/quelle/`, Spielstand in `canyon-race-stand.cfg`.

## Flyboard Fjord

`flyboard-fjord/` ist ein Godot-4.5.1-Web-Export (ohne Threads), Quelle in `flyboard-fjord/quelle/`. Jetski-Flyboard mit Rennen und Freestyle. Spielstand: `flyboard-fjord-stand.cfg`.

## Steilhang Crew
Holzfäller-Spiel in Godot (Querformat): sechs Einsätze und eine Saison gegen drei Trupps. Ordner `steilhang-crew/`, Quellen in `steilhang-crew/quelle/`.

## Krawallburg

`krawallburg/` ist ein Godot-4.8-Web-Export (Compatibility-Renderer, ohne Threads), Quelle in `krawallburg/quelle/`. Große Low-Poly-Parcours mit Rüblingen: vier Ausscheidungsrunden gegen 19 Bots, Online-Modus folgt später. Die Figur wird unter `krawallburg-figur.json` gespeichert.

## Pulverrausch

Snowboard-Rennen in Godot (Querformat): vier Pisten gegen drei Gegner mit Funpark, Tricks, Rails, Gletscherspalten, Lawine und Aufträgen. Ordner `pulverrausch/`, Quellen in `pulverrausch/quelle/`.

## Geisterelixier

Sortierpuzzle in Godot 4.5 (Hochformat): Trankflaschen in Pfeilrichtung losschicken und mit Elementgeistern füllen. Ordner `geisterelixier/`, Quellen in `geisterelixier/quelle/`. Spielstand: `geisterelixier:save`.

## Riesenwelle

Surfspiel in Godot 4.5 (Querformat): offener Ozean mit fünf brechenden Wellen (Tube, Snaps, Airs) und Kitesurfen auf freier Karte. Ordner `riesenwelle/`, Quellen in `riesenwelle/quelle/`. Spielstand: `user://riesenwelle-stand.cfg`.

## Almbauer

Bergbauernhof am Steilhang mit Heu, Vieh, Käse, Seilbahn, Wetter und Jahreszeiten (Godot). Quellen in `almbauer/quelle/`.

## Flick & Zwirn

Koop-Rätselspiel in Godot 4.5.1 (fürs Hochformat gebaut, Querformat geht auch, ohne Threads): fünf Welten mit 15 Leveln für zwei Figuren, online über Raumcode oder mit KI-Partner. Ordner `flick-und-zwirn/`, Quellen in `flick-und-zwirn/quelle/`. Online läuft als Direktverbindung über PeerJS (`netz.js`). Spielstand: `flick-und-zwirn:save`. Lösbarkeit aller Level prüfen: `godot --headless -s test/loesen.gd` im Quellordner.

## Schub & Zug / Plus & Minus

Zwei Koop-Denkspiele in Godot 4.5.1 mit je 20 Rätseln, online über Raumcode oder allein. Beide nutzen dieselben Quellen in `schub-und-zug/quelle/`; `plus-und-minus/` enthält nur den Export, eigene Rätsel (`level.js`) und Angaben (`spielname.js`). Regeln und Löser stehen in `kern.js`, die Sitzung in `spiel.js`. Rätselsuche, Auswahl und Prüfung liegen in `schub-und-zug/quelle/werkzeug/`. Spielstände: `schub-und-zug:save`, `plus-und-minus:save`.

## Waldwächter

AR-Action im Browser (WebXR, three.js): Gegner zwischen echten Bäumen abwehren. Ordner `waldwaechter/`.
