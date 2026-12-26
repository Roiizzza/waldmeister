# Colorado Rafting

Wildwasser im Sportkajak durch den Grand Canyon, Hochformat, für Godot 4.5 oder neuer (Compatibility-Renderer).

**Öffnen:** Godot starten, „Importieren“, `project.godot` wählen, dann F5. Das geht auch im Godot-Editor für Android.

**Steuerung:** Handy neigen lenkt (umschaltbar auf Daumen), Hochwischen springt, der Knopf SCHUB zündet die Fackeln, in der Luft gibt seitliches Wischen eine Fassrolle und Hochwischen einen Salto. Am PC: Maus ziehen oder Pfeiltasten links/rechts, Pfeil hoch zum Springen, R für die Rolle, Leertaste für Schub, P für Pause.

| Datei | Inhalt |
|---|---|
| `scripts/spiel.gd` | Ablauf, Hindernisse, Kamera. Oben stehen Tempo, Schub und die Tageszeiten (`ZEITEN`) |
| `scripts/fluss.gd` | Verlauf, Breite, Stromschnellen und Wasserfälle des Flusses |
| `scripts/canyon.gd` | baut Felswände, Ufer und Felsbögen im Hintergrund |
| `scripts/kajak.gd` | Kajak, Fahrer, Fackeln, Gischt |
| `scripts/lenkung.gd` | Neigungssensor und Empfindlichkeit |
| `scripts/hud.gd` | Anzeige und Menüs |
| `shaders/` | Fels, Wasser, Schaum, Himmel, Flagge |

Texturen, Klänge und Musik wurden für dieses Spiel erzeugt. Schrift: Barlow Condensed (OFL, siehe `assets/SCHRIFT_LIZENZ.txt`).

**Browser-Version:** Export-Vorlage „Web“ (ohne Threads), Seitenhülle in `web/huelle.html`, Startbild `web/start.jpg` neben die `index.html` legen. Spielstand: `colorado-rafting-stand.cfg`.
