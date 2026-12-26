# Wingsuit Canyon

Wingsuit-Flug durch den Grand Canyon, Hochformat, für Godot 4.5 oder neuer (Compatibility-Renderer).

**Öffnen:** Godot starten, „Importieren“, `project.godot` wählen, dann F5.

**Steuerung:** Handy seitlich neigen lenkt, nach vorn kippen ist Sturzflug, zum Körper ziehen steigt. Seitlich wischen: Fassrolle, hochwischen: Salto, SCHUB zündet die Fackeln. In den Einstellungen umschaltbar auf einen Analogstick (Seite, Größe, Richtung und Empfindlichkeit wählbar).

**Regeln:** Bodenkontakt beendet den Flug und halbiert das Geld (`BODEN_ANTEIL`). Ein Aufprall auf eine Felswand mit Loch kostet zwei Schutz. Wie schnell die Schlucht enger wird, steht in `Fluss.enge()`, die Lochgrößen in `TOR_RADIUS`.

**Hauptmenü:** Endlosflug, Parkour, Werkstatt, Einstellungen.

**Parkour:** Zehn Level auf zehn Karten (Grand Canyon, Nebelwald, Eisfjord, Großstadt, Vulkan, Kristallhöhle, Himmelsinseln, Tempel, Neonstadt, Sturmnacht). Jeder Ring zählt. Drei Herzen (`HERZEN` in `scripts/parkour.gd`), Kontrollpunkte, drei Sterne je Level. Das nächste Level öffnet sich erst, wenn das vorige geschafft ist. Upgrades wirken hier nicht, damit die Level für alle gleich schwer sind. Aufbau, Tempo und Reihenfolge der Hindernisse stehen in `LEVEL` in `scripts/karten.gd`, die Farben und das Gelände in `KARTEN`, das Licht in `LICHT`.

**Endlosflug, Fortschritt:** Jeder Flug endet, wenn die Kraft leer ist oder der Schutz verbraucht wurde. Münzen, Strecke, Etappen und Aufträge bringen Geld, das in der Werkstatt in acht Upgrades fließt.

Am PC: Pfeiltasten, Leertaste Schub, R Rolle, F Salto, P Pause.

| Datei | Inhalt |
|---|---|
| `scripts/spiel.gd` | Flugphysik, Hindernisse, Punkte, Kamera. Oben stehen Sturzflug, Nähe-Abstand und Münzwerte |
| `scripts/karten.gd` | Karten und die zehn Level |
| `scripts/parkour.gd` | baut aus der Aufgabenfolge die Strecke |
| `scripts/laden.gd` | Upgrades mit Preisen und Wirkung, Aufträge, Anzüge, Spielstand |
| `scripts/fluss.gd` | Verlauf, Gefälle und Wasserfälle |
| `scripts/canyon.gd` | Felswände, Brücken, Felsnadeln; `abstand()` gilt für Bild und Kollision |
| `scripts/flieger.gd` | Pilot, Rauchspuren, Notschirm |
| `scripts/lenkung.gd` | Neigungssensor und Empfindlichkeit |
| `scripts/hud.gd` | Anzeige und Menüs |

**Musik:** Menü „Across the Canyon Floor“, Flug „Crest of the Hidden Valley“. Lautstärke, Schleifenpunkt und Überblendung stehen in `scripts/musik.gd`, für den Browser zusätzlich in `web/huelle.html`. Dort liegen auch die MP3-Dateien, die neben die `index.html` gehören.

**Grafik:** Die Stufen stehen in `STUFEN` in `spiel.gd`. „Automatisch“ geht bei weniger als 50 Bildern pro Sekunde eine Stufe herunter.

Browser-Version: Export-Vorlage „Web“ (ohne Threads), Hülle `web/huelle.html`, Startbild `web/start.jpg` neben die `index.html` legen. Spielstand: `wingsuit-canyon-stand.cfg`. Texturen und Klänge wurden für dieses Spiel erzeugt. Schrift: Barlow Condensed (OFL).
