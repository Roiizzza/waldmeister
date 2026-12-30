# Riesenwelle (Quellen)

Godot 4.5.1, Renderer „Compatibility“, Web-Export ohne Threads nach `../index.html`.

- `scripts/welle.gd`: Form und Ablauf der Welle. Muss zu `shader/gemeinsam.gdshaderinc` passen.
- `scripts/freimeer.gd`, `kite.gd`, `kitewelt.gd`: Kitesurfen. `freimeer.gd` muss zu `shader/meer_frei.gdshader` passen.
- `scripts/surfer.gd`: Surfphysik, Punkte, Hindernisse, Autopilot.
- `scripts/spiel.gd`, `hud.gd`: Darstellung, Menüs, Steuerung.
- Tests: `godot --headless --path . -s res://test/fahrt_test.gd`, Bilder: `test/foto.gd`.
- In Shadern nie `pow()` mit negativer Basis: das reißt auf manchen Grafikchips Löcher ins Wasser.
