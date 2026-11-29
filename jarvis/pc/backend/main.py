"""Jarvis-Server: nimmt Text von der Oberfläche an, fragt Claude und liefert die Stimme."""
from __future__ import annotations

import json
import logging
import math
import os
import struct
from pathlib import Path

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse, StreamingResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

WURZEL = Path(__file__).resolve().parent.parent
FRONTEND = WURZEL / "frontend"
LOGS = WURZEL / "logs"
LOGS.mkdir(exist_ok=True)

load_dotenv(WURZEL / ".env")

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
    handlers=[logging.FileHandler(LOGS / "actions.log", encoding="utf-8"),
              logging.StreamHandler()],
)
log = logging.getLogger("jarvis")

FAKE = os.environ.get("JARVIS_FAKE") == "1"


def config_laden() -> dict:
    datei = WURZEL / "config.json"
    if not datei.exists():
        datei = WURZEL / "config.example.json"
    return json.loads(datei.read_text(encoding="utf-8"))


CONFIG = config_laden()

from llm import Gehirn  # noqa: E402
from tts import Stimme  # noqa: E402

gehirn = Gehirn(CONFIG)
stimme = Stimme(CONFIG)

app = FastAPI(title="Jarvis")


class Frage(BaseModel):
    text: str
    stark: bool = False


class Satz(BaseModel):
    text: str


@app.get("/")
def startseite():
    return FileResponse(FRONTEND / "index.html")


@app.get("/api/status")
def status():
    user = CONFIG.get("user", {})
    return {
        "name": user.get("name", "Christof"),
        "anrede": user.get("anrede", "Sir"),
        "llm": FAKE or gehirn.bereit,
        "tts": FAKE or stimme.bereit,
        "modell": gehirn.modell_schnell,
        "tokens_heute": gehirn.tokens_heute,
        "probebetrieb": FAKE,
    }


@app.post("/api/reset")
def reset():
    gehirn.zuruecksetzen()
    return {"ok": True}


@app.post("/api/chat")
def chat(frage: Frage):
    text = frage.text.strip()
    if not text:
        raise HTTPException(400, "Leere Nachricht")
    log.info("Christof: %s", text)
    if FAKE:
        antwort = {"text": _probe_antwort(text), "modell": "probebetrieb"}
    else:
        antwort = gehirn.antwort(text, stark=frage.stark)
    if "fehler" in antwort:
        log.warning("Fehler: %s", antwort["fehler"])
    else:
        log.info("Jarvis: %s", antwort["text"])
    return antwort


@app.post("/api/tts")
def sprechen(satz: Satz):
    text = satz.text.strip()
    if not text:
        raise HTTPException(400, "Leerer Text")
    if FAKE:
        return StreamingResponse(iter([_probe_ton(text)]), media_type="audio/wav")
    if not stimme.bereit:
        raise HTTPException(503, "Kein ElevenLabs-Schlüssel hinterlegt.")
    try:
        return StreamingResponse(stimme.sprich(text), media_type="audio/mpeg")
    except RuntimeError as e:
        raise HTTPException(502, str(e))


app.mount("/static", StaticFiles(directory=FRONTEND), name="static")


# --- Probebetrieb: erlaubt Tests ohne Schlüssel und ohne Kosten ---------------

def _probe_antwort(text: str) -> str:
    t = text.lower()
    if "wetter" in t:
        return ("Vier Grad und bedeckt, Sir. Für den Weg zum Auto reicht es, "
                "für mehr würde ich eine Jacke empfehlen.")
    if "uhr" in t or "zeit" in t:
        return "Es ist kurz nach neun, Sir. Noch ist der Tag zu retten."
    if "hallo" in t or "guten" in t:
        return "Guten Morgen, Sir. Alle Systeme laufen. Womit beginnen wir?"
    return ("Verstanden, Sir. Im Probebetrieb antworte ich nur beispielhaft, "
            "mit Schlüssel übernimmt das Claude.")


def _probe_ton(text: str) -> bytes:
    """Kurzer Ton statt echter Stimme, damit sich der Kern sichtbar bewegt."""
    rate, dauer = 22050, min(4.0, 0.9 + len(text) * 0.035)
    rahmen = int(rate * dauer)
    daten = bytearray()
    for i in range(rahmen):
        t = i / rate
        silbe = 0.5 + 0.5 * math.sin(t * 11.0)          # Sprechrhythmus
        huelle = min(1.0, t * 6) * min(1.0, (dauer - t) * 4)
        wert = int(12000 * silbe * huelle * math.sin(2 * math.pi * 140 * t))
        daten += struct.pack("<h", max(-32768, min(32767, wert)))
    kopf = b"RIFF" + struct.pack("<I", 36 + len(daten)) + b"WAVEfmt " + \
        struct.pack("<IHHIIHH", 16, 1, 1, rate, rate * 2, 2, 16) + \
        b"data" + struct.pack("<I", len(daten))
    return bytes(kopf + daten)


if __name__ == "__main__":
    import uvicorn

    port = int(CONFIG.get("server", {}).get("port", 8765))
    log.info("Jarvis startet auf http://localhost:%s", port)
    uvicorn.run(app, host="127.0.0.1", port=port, log_level="warning")
