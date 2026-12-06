# Spielwiese

Sergejs Standardziel für neue Spiele und Spiel-Updates ist dieses Repository: `Roiizzza/waldmeister` (https://roiizzza.github.io/waldmeister/).

- Neue Spiele in einem eigenen Unterordner veröffentlichen und auf der Startseite verlinken.
- Bestehende Spiele und ihre Speicherstände bei anderen Spiel-Uploads erhalten.
- Für Änderungen einen Eintrag mit `python3 tools/log.py <spiel> <neu|besser|fix> "Beschreibung" --von "Codex"` ergänzen; neue Spiele zuerst unter `spiele` in `changelog.json` registrieren.
- Kurze deutsche Commit-Nachrichten verwenden.
- Spiele sind voneinander getrennt: Es gelten die Regeln unter „Spiele sind voneinander getrennt“ in `CLAUDE.md` (eigener Ordner, fremde Spiele nicht ändern, Speicher- und Cache-Schlüssel mit Spielnamen-Präfix, kein `localStorage.clear()`).
