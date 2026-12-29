# Krawallburg (Prototyp)

Öffnen: Godot 4.8 starten, "Importieren", project.godot wählen, F5.

- main.gd      Ablauf, Kamera, Runden, Speichern
- runner.gd    Figur (Physik, Animation)
- ruebling.gd  die Low-Poly-Rüblinge (Formen, Farben, Hüte)
- lowpoly.gd   Baukasten für facettierte Meshes
- course.gd    Kollision, gemeinsame Bausteine, Plan der vier Strecken
- segments.gd  die Hindernis-Abschnitte samt Bot-Verhalten
- scenery.gd   Licht, Wasser, Gelände, Natur, Burg, Publikum
- art.gd       Materialien, Shader, Mesh-Merging
- hud.gd / fx.gd  Oberfläche, Touch, Partikel, Töne, Musik

Tests: godot --headless --path . -- --autotest

Online später: Jede Figur wird nur über Runner.cmd (Richtung, Sprung, Halten, Hecht) gesteuert.
