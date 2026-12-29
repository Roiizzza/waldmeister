# Pulverrausch – Quelltext

Godot 4.5.1, Renderer „Compatibility“, Web-Export ohne Threads.

    godot --headless --path . --export-release Web ../index.html
    godot --headless --path . -s res://test/fahrt_test.gd   # alle Pisten schaffbar
    godot --headless --path . -s res://test/trick_test.gd   # Tricks möglich, Nichtstun reicht nicht
    godot --headless --path . -s res://test/rennen_test.gd  # ganze Rennen mit Gegnern
    godot --headless --path . -s res://test/landung_test.gd # Selbstausrichten nach dem Loslassen

- `scripts/piste.gd` – die vier Pisten
- `scripts/fahrer.gd` – Fahrphysik, Tricks, Punkte
- `scripts/welt.gd`, `modelle.gd`, `bau.gd` – Grafik
- `scripts/spiel.gd`, `hud.gd` – Ablauf, Kamera, Steuerung
