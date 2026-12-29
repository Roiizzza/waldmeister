# Krawallburg (Prototyp)

Öffnen: Godot 4.8 starten, "Importieren", project.godot wählen, F5.

- main.gd      Ablauf, Kamera, Runden
- runner.gd    Figur (Skelett, Animation, Bewegung)
- courses.gd   die fünf Parcours samt Bot-Verhalten
- course.gd    Kollision und gemeinsame Bausteine
- scenery.gd   Licht, Wasser, Gelände, Burg, Publikum
- art.gd       Materialien und Shader
- hud.gd / fx.gd  Oberfläche, Touch, Partikel, Töne

Tests: godot --headless --path . -- --autotest

Online später: Jede Figur wird nur über Runner.cmd (Richtung, Sprung, Hecht) gesteuert.
