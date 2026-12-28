# Steilhang Crew (Godot 4.5, Querformat)

Holzfäller-Spiel: sechs Einsätze (Fällen, Seilkran, Verladen, Holztruck, Hubschrauber, Sumpfbergung)
in einer Saison über 12 Tage gegen drei Trupps.

- Exportieren: `godot --headless --path . --export-release Web ../index.html`
- Jeder Einsatz mit Autopilot bei jedem Wetter: `godot --headless --path . -s res://test/einsatz_test.gd`
- Bildschirmfotos: `xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 --path . -s res://test/foto.gd -- /tmp/fotos`
- Spielstand: `user://steilhang-crew-stand.cfg`
