# Almbauer (Godot 4.5.1)

Bergbauernhof am Steilhang: Heu, Kühe, Käse, Seilbahn, Wetter, vier Jahreszeiten, 23 Aufträge bis zur Meisteralm.

- `scripts/alm.gd` – reine Spiellogik (ohne Grafik testbar)
- `scripts/welt.gd` – 3D-Welt, `spiel.gd` – Ablauf, `hud.gd` – Menüs und Touch
- `test/spiel_test.gd` – ein Test-Bauer spielt bis zum Finale
- `test/ablauf_test.gd` – bedient Menüs und Steuerung per Fingertipp
- `test/foto.gd` – Bildschirmfotos

Export (aus diesem Ordner): `godot --headless --path . --export-release Web ../index.html`
Klänge neu erzeugen: `python3 assets/toene.py`
