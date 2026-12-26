# Wingsuit Canyon

Wingsuit-Flug durch den Grand Canyon, Hochformat, für Godot 4.5 oder neuer (Compatibility-Renderer).

**Öffnen:** Godot starten, „Importieren“, `project.godot` wählen, dann F5.

**Steuerung:** Handy seitlich neigen lenkt, nach vorn kippen ist Sturzflug, zum Körper ziehen steigt. Seitlich wischen: Fassrolle, hochwischen: Salto, SCHUB zündet die Fackeln. Umschaltbar auf Daumensteuerung. Am PC: Pfeiltasten, Leertaste Schub, R Rolle, F Salto, P Pause.

| Datei | Inhalt |
|---|---|
| `scripts/spiel.gd` | Flugphysik, Hindernisse, Punkte, Kamera. Oben stehen Tempo, Sturzflug und Nähe-Abstand |
| `scripts/fluss.gd` | Verlauf, Gefälle und Wasserfälle |
| `scripts/canyon.gd` | Felswände, Brücken, Felsnadeln; `abstand()` gilt für Bild und Kollision |
| `scripts/flieger.gd` | Pilot, Rauchspuren, Notschirm |
| `scripts/lenkung.gd` | Neigungssensor und Empfindlichkeit |
| `scripts/hud.gd` | Anzeige und Menüs |

Browser-Version: Export-Vorlage „Web“ (ohne Threads), Hülle `web/huelle.html`, Startbild `web/start.jpg` neben die `index.html` legen. Spielstand: `wingsuit-canyon-stand.cfg`. Texturen, Klänge und Musik wurden für dieses Spiel erzeugt. Schrift: Barlow Condensed (OFL).
