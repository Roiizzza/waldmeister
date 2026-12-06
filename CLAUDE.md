# Regeln für dieses Projekt (Spielwiese)

Gilt für alle, die hier mit Claude oder von Hand arbeiten.

## Änderungsprotokoll führen (Pflicht)
Nach **jeder** Änderung an einem Spiel einen Eintrag ins Protokoll schreiben. Es erscheint auf der Startseite.

    python3 tools/log.py <spiel> <neu|besser|fix> "Kurzer Satz, was sich für Spielerinnen und Spieler ändert" [--von "Name"]

- `neu` = neue Mechanik/Funktion, `besser` = verbessert, `fix` = Fehler behoben.
- Beschreibe die Mechanik, nicht den Code. Ein Satz, ein Eintrag pro Änderung.
- Spiele: seite, waldmeister, goldwaescher, tiefenrausch, minenschicht, steinbruch, wuestensauger, meeresreiniger, hafenmeister, bohrinsel, sternenschmied, arkhero.
- Der Name kommt aus `git config user.name`. Jede Person stellt vorher ihren eigenen Namen ein:
  `git config user.name "Dein Name"`. Nur so sieht man später, wer was gemacht hat.
- Die Registerkarte „Verlauf“ auf der Startseite wird beim Veröffentlichen automatisch aus dem Git-Verlauf erzeugt.

## Spiele sind voneinander getrennt (Pflicht für alle Mitwirkenden)
Mehrere Personen legen hier Spiele an. Jedes neue oder geänderte Spiel darf die anderen Spiele **nicht verändern und nicht beeinflussen**.

- **Eigener Ordner:** Ein Spiel liegt komplett in seinem Unterordner (`mein-spiel/`). Dateien in den Ordnern anderer Spiele werden nicht angefasst, umbenannt oder gelöscht, außer die Person, der das Spiel gehört, hat es ausdrücklich erlaubt.
- **Gemeinsame Dateien nur ergänzen:** `index.html` (Startseite), `changelog.json`, `guide.js`, `settings.js`, `img/`, `README.md` dürfen nur um den eigenen Eintrag **ergänzt** werden. Einträge anderer Spiele bleiben unverändert. Ein Vorschaubild kommt als `img/<spielname>.jpg` dazu.
- **Nicht ändern ohne Rücksprache mit Sergej:** `.github/`, `tools/`, `server.js`, `package.json`, `CLAUDE.md`, `AGENTS.md`.
- **Speicherstände:** Alle Spiele teilen sich `roiizzza.github.io`, also auch denselben `localStorage`. Jeder Schlüssel beginnt mit dem Spielnamen (z. B. `mein-spiel:save`). Verboten sind `localStorage.clear()`, `sessionStorage.clear()` und das Lesen, Überschreiben oder Löschen fremder Schlüssel. Dasselbe gilt für IndexedDB-Datenbanken und Cookies.
- **Service Worker / Offline-Cache:** Nur mit `./sw.js` im eigenen Ordner registrieren, damit er nur für diesen Ordner gilt. Cache-Namen beginnen mit dem Spielnamen. Beim Aufräumen werden nur eigene Caches gelöscht (`k.startsWith('mein-spiel-')`), nie `caches.keys()` komplett.
- **Keine globalen Eingriffe:** Kein Code, der andere Spielordner lädt, verändert oder umleitet.
- **Vor dem Push prüfen:** `git status` und `git diff --stat` dürfen nur den eigenen Ordner und die eigenen Ergänzungen in den gemeinsamen Dateien zeigen. Immer erst `git pull`, damit keine fremden Änderungen überschrieben werden. Niemals `git push --force`.

## Wüstensauger ist das Hauptspiel
- Neue Mechaniken entstehen zuerst in `wuestensauger/index.html`.
- Spieldateien sind einzelne HTML-Dateien mit three.js; Anleitung/Handbuch stehen in `guide.js` und `settings.js`.

## Commits
Kurze deutsche Commit-Nachricht, die beschreibt, was sich im Spiel geändert hat.
