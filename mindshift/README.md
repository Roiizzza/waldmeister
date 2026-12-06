# MindShift v0.1

Ein responsives Logikspiel mit 100 Leveln in zehn Kapiteln, zehn Boss-Missionen, dunklem Neon-Design, Maus-/Touch-Bedienung, Hinweisen und lokal gespeichertem Fortschritt.

## Lokal starten

Es gibt keinen Build-Schritt. Für einen lokalen Webserver:

```bash
npm start
```

Alternativ kann jeder statische Webserver verwendet werden. Danach die angezeigte lokale Adresse öffnen.

## Tests

```bash
npm test
```

Die Tests prüfen Anzahl und Reihenfolge der Rätsel, Pflichttexte, Schwierigkeitskurve sowie korrekte und falsche Lösungen.

## Bedienung und Speicherung

- Ein Level wird nach dem vorherigen freigeschaltet. Jedes zehnte Level ist eine besonders schwere Boss-Mission.
- Die Kampagne kombiniert Muster, Zahlenlogik, visuelle Logik, Gedächtnis, Schaltfelder, Sprachcodes, Aussagenlogik, Pfade und Wahrscheinlichkeiten.
- **Hinweis** kostet einmalig 25 Punkte pro Level.
- **↻** startet das aktuelle Rätsel neu.
- Fortschritt, Punkte und verwendete Hinweise liegen ausschließlich im `localStorage` des Browsers.
- Über „Gesamten Fortschritt löschen“ kann der lokale Spielstand zurückgesetzt werden.

## GitHub Pages vorbereiten

Der Workflow `.github/workflows/pages.yml` ist absichtlich nur manuell startbar. So wird das private Repository nicht unbeabsichtigt veröffentlicht.

1. Repository **Settings → Pages** öffnen.
2. Unter **Build and deployment** als Quelle **GitHub Actions** wählen.
3. Unter **Actions** den Workflow „Deploy MindShift to Pages“ manuell starten.

Vor Schritt 2 prüfen, wer die Pages-Website sehen kann. Die Repository-Sichtbarkeit wird durch dieses Projekt nicht geändert.

## Struktur

- `index.html` – semantische Oberfläche und Ansichten
- `styles.css` – responsives Neon-Design
- `puzzles.js` – Rätseldaten und prüfbare Lösungslogik
- `app.js` – Spielzustand, Rendering, Interaktion und Speicherung
- `tests/` – automatisierte Logiktests



