# Bully – Eishockey aus der Ich-Perspektive (Prototyp)

3 gegen 3 mit Torwart. Du spielst Stürmer (Center) oder Torwart des Heimteams „Bully“ (blau) gegen „Frost“ (rot).
Läuft im Browser mit three.js, ohne Build-Schritt. Einstellungen liegen im localStorage unter `bully:settings`.

## Steuerung
| PC | Touch | Stürmer | Torwart |
|---|---|---|---|
| W A S D | linker Stick | Laufen, S bremst | im Torraum bewegen |
| Maus | rechts wischen | Blick / Zielen | Blick |
| Shift | Stick ganz auslenken | Sprint (Ausdauer) | – |
| Linksklick halten | SCHUSS | Schuss aufladen, Loslassen schießt aufs Fadenkreuz; ohne Puck: Stockcheck | Butterfly |
| Rechtsklick / E | PASS | Pass in Blickrichtung; ohne Puck: Pass fordern | Puck passen |
| Leertaste | CHECK / HECHT | Bodycheck | Hechtsprung |
| V | 👁 | Ich-Perspektive / Schulterblick | |

## Aufbau (für den Godot-Port)
| Datei | Inhalt | Godot-Entsprechung |
|---|---|---|
| `js/config.js` | Maße der Eisfläche (NHL-nah), Physik-Werte, Schwierigkeitsgrade | Resource / Autoload `Config` |
| `js/sim.js` | `Match` (Phasen: Bully, Spiel, Tor, Unterbrechung, Pause, Ende), `Skater`, Puck-Integrator mit Unterschritten, Bande/Tor/Torwart-Kollision, Abseits und Icing | `GameState`-Autoload, `Skater` als CharacterBody3D, Puck als eigener Node mit `_physics_process` |
| `js/ai.js` | KI: Puckführer (Schuss/Pass/Ausweichen), Unterstützung, Pressing/Deckung, Torwart mit Schussvorhersage | Skript pro Spieler oder ein `AIDirector` |
| `js/render.js` | Stadion, Figuren, Kamera, Partikel | Szenen `Arena.tscn`, `Player.tscn`, `Camera3D` |
| `js/input.js` | Maus/Tastatur und Touch | InputMap-Aktionen + Touch-UI |
| `js/audio.js` | Klänge, per WebAudio erzeugt | AudioStreamPlayer3D mit echten Samples |
| `js/main.js` | Menü, HUD, Schleife, Steuerung der eigenen Figur | `Main.tscn` + UI-Szenen |

Die Simulation (`sim.js`, `ai.js`) hängt nicht von three.js ab und läuft auch headless in Node.
Die KI nutzt dieselben Aktionen wie die Spielerin oder der Spieler (`shootAt`, `passTo`, `poke`, `check`).
Koordinaten: x = Längsachse (Tore bei ±26,6 m), z = Querachse, y = Höhe. Team 0 greift Richtung +x an, es gibt keinen Seitenwechsel.

## Bewusst vereinfacht (Prototyp)
- Keine Strafen, kein Seitenwechsel, kein Spielerwechsel.
- Abseits und Icing sind vereinfacht (kein Hybrid-Icing, kein verzögertes Abseits).
- Bully: Timing-Klick entscheidet die Gewinnchance.
