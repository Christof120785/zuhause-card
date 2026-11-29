# Projekt Jarvis (Übergabe, Stand 26.11.2026)

> **Für eine Cloud-Sitzung (Repo zuhause-card):** Du hast keinen Zugriff auf den Pi und `/config`. Das Original liegt auf dem Pi unter `/config/jarvis/`, die Vorschau v1 hier unter `jarvis/vorschau-v1.html`. Schritt 1 (Vorschau v2) geht ohne Pi: Baue sie als Artifact. Alles, was auf dem Pi laufen muss (Dienst, Tailscale, Home Assistant), macht die Pi-Sitzung von Claude Code. Dieses Repo ist **öffentlich**: keine Passwörter, Tokens, Adressen oder privaten Daten hineinschreiben. `card.js` und `zuhause-card.js` nicht anfassen, die Karte lädt live von hier.

Parallelprojekt neben dem Haus-Home-Assistant. **Der bestehende Home Assistant bleibt unangetastet**, bis Christof einzelnen Schritten ausdrücklich zustimmt.

## Was Christof will
- **Er will mit Claude selbst sprechen**, mit Stimme, Optik und Ansprache wie Jarvis aus Iron Man. Gemeint ist nicht ein HA-Sprachassistent mit Claude dahinter, sondern Claude Code (also „du“), das zuhört, antwortet, Fragen beantwortet und **programmiert**, so wie im Chat, nur per Sprache, ähnlich wie „Hey Google“.
- Das Home-Assistant-Dashboard soll **nebenbei** aufrufbar sein, als Knopf oder Sprachbefehl („Jarvis, zeig mir das Haus“).
- Erste Version für **PC und Handy** (Browser), danach weitersehen.
- Optik: Iron-Man-HUD (leuchtender Kern, Ringe, Cyan auf Dunkelblau, Datenpaneele). Den Stil nachempfinden, nichts aus dem Film übernehmen (kein Marvel-Logo, kein Originaldesign).
- Ansprache: Jarvis redet Christof mit Namen an, höflich-trocken wie ein Butler, auf Deutsch.

## Stand
- **Vorschau v1** (HUD mit Beispielwerten, noch Haus-Paneele im Vordergrund):
  - Artifact: https://claude.ai/artifact/Hp34BC1u9R82MmAm9z8LQk
  - Datei: /config/jarvis/vorschau-v1.html
  - Christof fand die Richtung gut, will den Fokus aber auf das Gespräch mit Claude legen statt auf Haus-Daten.
- **Noch nichts installiert, nichts an HA geändert.**

## Geplante Architektur (Vorschlag, noch nicht freigegeben)
1. **Jarvis-Seite** (PC und Handy): Kern und Gespräch groß, Haus nur als Knopf. Darunter steht die letzte Antwort als Text oder Code.
2. **Sprache zu Text:** Web Speech API im Browser (Chrome, de-DE). Am PC kann sie bei offener Seite auf „Hey Jarvis“ hören. Am Handy öffnet ein Symbol auf dem Startbildschirm Jarvis direkt im Zuhörmodus. Echtes „Hey Jarvis“ im Hintergrund wie bei Google geht für Fremd-Apps nicht; das ist Christof so erklärt.
3. **Gehirn:** Ein kleiner Dienst auf dem Pi nimmt den Text an und reicht ihn an Claude Code im Headless-Modus weiter (`claude -p`, Sitzung fortsetzen, Arbeitsordner /config). Das läuft über Christofs bestehendes Claude-Konto, ohne eigenen API-Schlüssel; vorher prüfen.
4. **Text zu Sprache:** Kurze gesprochene Zusammenfassung über `speechSynthesis` im Browser oder Piper. Code und Tabellen erscheinen nur auf dem Bildschirm.
5. **HTTPS:** Das Browser-Mikrofon braucht HTTPS. Vorschlag ist das kostenlose **Tailscale** (HTTPS-Zertifikat, auch von unterwegs). Das ist eine Installation und braucht Christofs OK. Nabu Casa scheidet aus, Christof will keine Abos.
6. **Sicherheit:**
   - eigener Login
   - Jarvis fragt vor jeder Änderung laut nach („Soll ich das umsetzen?“)
   - alle Regeln aus CLAUDE.md und dem Gedächtnis gelten: Backups, nichts löschen ohne Rücksprache, keine Passwörter in Dateien

## Nächste Schritte (von Christof noch zu bestätigen)
1. Vorschau v2: Gespräch und Kern im Mittelpunkt, Haus als Knopf, Beispiel-Unterhaltung, in der Jarvis etwas programmiert. Als grafisches Artifact, keine Textskizze.
2. Nur lesend prüfen, wie ein Dienst im Claude-Code-Add-on vom Heimnetz erreichbar wäre (Ports, Ingress) oder ob ein eigenes kleines Add-on nötig ist.
3. Entscheidungen von Christof einholen: Tailscale, Ort der Seite, Login.

## Regeln von Christof, die auch hier gelten
- Antworten auf Deutsch, kurz und klar.
- Vor sichtbaren Änderungen eine grafische Vorschau zeigen.
- Nichts ungefragt installieren, keine Abos.
- Versionsnummer nennen; die Jarvis-Seite bekommt eine eigene Versionsnummer oben links.
- Keine Passwörter, Schlüssel oder Adressen in Dateien schreiben.
