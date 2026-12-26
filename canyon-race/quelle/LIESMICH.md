# Canyon Race

Rennen mit vier Fahrzeugen auf einer durchgehenden Strecke, Godot 4.5.1, Hochformat.

1. **Buggy** durch die Wüste bis zur Abbruchkante
2. **Mountainbike** auf dem Felspfad an der Schluchtwand, mit Lücken und Baumstämmen
3. **Wingsuit** von der Rampe hinab in die Schlucht
4. **Kajak**: Schirmlandung auf dem Steg, dann Wildwasser bis ins Ziel

## Steuerung
- Handy neigen oder kleiner Analogstick (Einstellungen), am PC Pfeiltasten
- SCHUB (Leertaste): wenn der Ring voll ist. Lädt sich durch Driften, Überholen, Ringe, Slalomtore und blaue Flaschen
- Aktion (Umschalt oder X): DRIFT im Buggy, SPRUNG auf Rad und Kajak, ROLLE im Wingsuit
- Beim Fahrzeugwechsel bei Grün tippen: Der Wechsel geht schneller, und man startet mit mehr Tempo

## Rennen
Fünf Rennen, fünf Gegner. Platz 1 bis 3 schaltet das nächste Rennen frei. Erreichte Etappen lassen sich einzeln üben.

## Einstellen
- `scripts/spiel.gd`: Tempo, Lenkung, Schub je Etappe (`TEMPO`, `SEITE`, `NITRO`), Gegnerstärke je Rennen (`LIGA`), Tageszeiten (`LICHT`)
- `scripts/plan.gd`: Dichte und Art der Hindernisse
- `scripts/kurs.gd`: Streckenverlauf und Etappenlängen
- Spielstand: `user://canyon-race-stand.cfg`
