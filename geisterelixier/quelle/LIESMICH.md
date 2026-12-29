# Geisterelixier – Quelltext

Godot 4.5, Renderer „Compatibility“, Web-Export ohne Threads.

    python3 web/bauen.py                                       # exportieren und in den Spielordner packen
    godot --headless --path . -s res://test/simtest.gd         # 120 Level: lösbar? wie schwer?
    godot --headless --path . -s res://test/schwere.gd         # Gewinnquoten je Level
    A=1 B=120 godot --headless --path . -s res://test/kurve.gd # Varianten für die Schwierigkeitskurve suchen (VAR in logic.gd)
    godot --path . --fixed-fps 60 res://test/shotplay.tscn     # spielt Level ganz durch, prüft Zeitumkehr und Sackgasse
    godot --path . --disable-vsync res://test/perf.tscn        # Bildzeit je Grafikeinstellung (LV=14)

- `logic.gd` – Regeln, Levelbau, Lösbarkeit
- `main.gd` – Szene, Ablauf, Animation, Bildraten-Automatik
- `geo.gd` – Formen und zusammengefasste Netze, `cat.gd` – Kater mit Skelett
- `shd/` – Shader, `tex/` – Texturen (erzeugt mit `web/texturen.py`)
- `web/huelle.html` – Bedienung, Ton, Laden, Spielstand (`geisterelixier:save`)

Schrift: Alegreya Sans (SIL Open Font License 1.1, Juan Pablo del Peral, Huerta Tipográfica).
