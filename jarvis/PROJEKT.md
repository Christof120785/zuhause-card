# Projekt Jarvis (Übergabe, Stand 29.11.2026)

> **Für die Jarvis-Sitzung:** Dieses Repo ist **öffentlich**. Keine Passwörter, Tokens, Adressen oder privaten Daten hineinschreiben. `card.js` und `zuhause-card.js` (die Haus-Karte) nicht anfassen, die Karte lädt live von hier. Für den Pi und Home Assistant ist die Pi-Sitzung von Claude Code zuständig.

## Neue Richtung (29.11.): Jarvis wird ein PC-Projekt
Christof will einen echten Alltags-Assistenten: per Sprache mit Claude reden wie im Chat, Dinge lösen, programmieren und **auf dem PC den Alltag managen (Termine, Mails usw.)**. Das Haus ist nur ein Teil davon. Als Anregung hat er diesen Artikel geschickt: https://medium.com/@hetkakadiya8917/what-is-jarvis-how-to-make-a-jarvis-iron-man-jarvis-ai-desktop-voice-assistant-python-878d467e470f (ein einfaches Python-Beispiel für einen Desktop-Assistenten, technisch veraltet, aber die Richtung stimmt).

Erkenntnis: Der Home-Assistant-Pi ist dafür der falsche Ort. Er ist abgeschottet (kein Zugriff auf Mail, Kalender oder Desktop) und zu schwach für natürliche Stimmen, und Basteleien gefährden das laufende Haus.

**Christofs Vorgaben**
- Windows-PC, Browser **Chrome** (er will in Chrome bleiben, nicht Edge). Zweites Gerät: Handy (Android).
- Optik und Ansprache **so nah wie möglich am Film-Jarvis**: HUD mit leuchtendem Kern und Ringen, Cyan auf Dunkelblau. Spricht Christof mit Namen an, höflich und trocken wie ein Butler, auf Deutsch. Den Stil nachempfinden, nichts aus dem Film übernehmen (kein Marvel-Logo).
- **Stimme:** Die Piper-Stimmen (Thorsten, Karlsson usw.) findet er „absolut gruselig und extrem künstlich“, also nicht nehmen. Er will eine natürliche Stimme, so nah wie möglich am Original. **Grenze:** Die Stimmen von Paul Bettany und des deutschen Synchronsprechers dürfen nicht geklont oder nachgebaut werden. Möglich ist eine eigene Stimme im gleichen Charakter (männlich, ruhig, kultiviert, leicht ironisch), zum Beispiel eine hochwertige Neural-Stimme am PC.
- Keine Abos, nichts ungefragt installieren. Zugangsdaten trägt Christof selbst ein.
- Vor sichtbaren Änderungen eine **grafische Vorschau** (Artifact), keine Textskizze. Versionsnummer oben links und nach jeder Änderung nennen.
- Antworten auf Deutsch, kurz und klar.

**Vorschlag für den Aufbau (mit Christof abstimmen)**
1. Ein eigenes PC-Programm bzw. eine lokale Web-App auf dem PC mit der HUD-Optik aus `vorschau-v2.html` bzw. `addon/www/index.html`.
2. Sprache rein: Mikrofon am PC. Auf `localhost` braucht das Browser-Mikrofon kein HTTPS. „Hey Jarvis“ bei offener Seite oder per Tastenkürzel.
3. Gehirn: Claude Code bzw. das Claude Agent SDK lokal auf dem PC, mit Christofs Claude-Konto. Dazu Zugriff auf Mail und Kalender über Konnektoren oder MCP. Vor jeder Änderung und vor jedem Senden fragt Jarvis nach („Soll ich das umsetzen?“).
4. Sprache raus: natürliche Neural-Stimme, die der PC erzeugt und die in Chrome abgespielt wird.
5. Haus nebenbei: Home-Assistant-Schnittstelle (REST oder Websocket) mit eigenem Benutzer bzw. Token, das Christof selbst anlegt.
6. Später das Handy.

## Was bisher entstanden ist
- `vorschau-v1.html` und `vorschau-v2.html`: grafische Vorschauen (v2 stellt Gespräch und Kern in den Mittelpunkt, das Haus ist nur ein Knopf).
- `addon/`: Home-Assistant-Add-on „Jarvis“ v0.4, läuft auf dem Pi in der Seitenleiste (Auftrag A20).
  - Funktioniert: Claude Code headless, liest Zustände mit `ha-state`, fragt vor Änderungen. Der Sicherheitstest steht noch aus.
  - Stimme über Piper und Handy-Ansicht als App sind eingebaut. Das Mikrofon geht dort nur mit HTTPS oder einer Chrome-Flag.
  - Das Add-on bleibt vorerst stehen. Ob es gelöscht wird, entscheidet Christof.
- Server-Code und Oberfläche aus `addon/` lassen sich für die PC-Version wiederverwenden: `server.js` startet Claude Code mit `--resume`, erkennt die Bestätigungsfrage und gibt Schreibrechte erst nach dem Ja.

## Nächster Schritt
Mit Christof klären, wo das PC-Projekt liegt (eigenes Repo oder Ordner auf dem PC) und ob Claude Code dafür lokal auf seinem PC laufen soll. Danach eine grafische Vorschau für die PC-Version mit Alltagsfunktionen: Termine heute, ungelesene Mails, Gespräch, Haus-Knopf.
