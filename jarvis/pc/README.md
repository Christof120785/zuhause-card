# Jarvis (PC-Version)

Sprach-Assistent für den Windows-PC nach `../PROJEKT.md` und der Bauanleitung.
Oberfläche im Chrome-Browser, Server lokal auf `localhost`, Gehirn ist Claude über die
Anthropic-API, Stimme über ElevenLabs.

**Stand: Etappe 2 (Sprechen) fertig.** Es fehlen noch: Werkzeuge (Wetter, Web, Bildschirm,
Browser), Autostart mit Doppelklatschen, Outlook, Google und Home Assistant.

## Einrichten (einmalig)

Windows, Python 3.11 oder neuer, Chrome.

```bat
cd jarvis\pc
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
python onboarding.py
```

`onboarding.py` fragt nach Name, Anrede und den beiden Schlüsseln:

- **Anthropic:** console.anthropic.com, Menüpunkt API Keys. Die API wird nach Verbrauch
  abgerechnet und ist getrennt vom Claude-Abo. Mit dem Modell Haiku kostet ein Gespräch
  Bruchteile eines Cents.
- **ElevenLabs:** elevenlabs.io, Profil, API Keys. Der Gratis-Tarif reicht zum Ausprobieren.
  Das Skript schlägt ruhige Stimmen vor und listet die Stimmen des eigenen Kontos.

Beides landet in `.env` und `config.json`. Beide Dateien stehen in `.gitignore` und gehören
nie in das Repo.

## Starten

```bat
.venv\Scripts\activate
python backend\main.py
```

Oder einfacher: Doppelklick auf `Start.cmd`. Das Fenster muss offen bleiben, solange Jarvis läuft.

Dann `http://localhost:8765` in Chrome öffnen. Auf `localhost` erlaubt Chrome das Mikrofon
ohne https.

- **Sprechen:** Knopf in der Mitte drücken und reden.
- **Wachwort:** Knopf „Wachwort" einschalten, dann genügt „Jarvis, …", solange die Seite
  offen ist. Ein Wachwort im Hintergrund, ohne offene Seite, kommt mit dem Klatsch-Skript
  in Etappe 5.
- **Esc** bricht das Sprechen ab, **Neu** beginnt ein neues Gespräch.

## Ohne Schlüssel ausprobieren

```bat
set JARVIS_FAKE=1
python backend\main.py
```

Feste Antworten und ein Ton statt der Stimme. Kostet nichts und ruft nichts im Netz ab.
Dieselbe Vorschau liegt als einzelne Datei unter `vorschau.html` und läuft per Doppelklick,
ganz ohne Python. Neu bauen nach Änderungen am Frontend: `python build_vorschau.py`.

## Aufbau

```
backend/main.py      Server (FastAPI): /api/chat, /api/tts, /api/status, /api/reset
backend/llm.py       Gespräch mit Claude, Kurzzeitgedächtnis, Tokenzählung
backend/tts.py       ElevenLabs im Streaming
backend/prompts/     Systemprompt (Persönlichkeit und Regeln)
frontend/            HUD: Kern, Spracherkennung, Protokoll
onboarding.py        fragt die Angaben ab, schreibt config.json und .env
logs/actions.log     was gesagt, geantwortet und getan wurde
```

## Regeln, die fest eingebaut sind

Jarvis bestätigt vor jeder Änderung, sendet nie selbstständig eine Mail, fragt bei Terminen
zuerst nach dem Kalender und schreibt keine Emojis. Die Regeln stehen in
`backend/prompts/system.md`.
