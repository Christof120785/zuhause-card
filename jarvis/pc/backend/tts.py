"""Text zu Sprache über ElevenLabs. Gibt MP3-Stücke zurück, sobald sie da sind."""
from __future__ import annotations

import logging
import os
from typing import Iterator

import httpx

log = logging.getLogger("jarvis.tts")

BASIS = "https://api.elevenlabs.io/v1"
# Ein paar ruhige, kultivierte Stimmen aus der ElevenLabs-Bibliothek.
STIMMEN_VORSCHLAG = [
    ("George", "JBFqnCBsd6RMkjVDRZzb", "warm, erzählend, britisch"),
    ("Daniel", "onwK4e9ZLuTAKqWW03F9", "ruhig, Nachrichtensprecher, britisch"),
    ("Brian", "nPczCjzI2devNBz1zQrb", "tief, gelassen, amerikanisch"),
    ("Charlie", "IKne3meq5aSn9XLyUdCD", "locker, etwas jünger, australisch"),
]


class Stimme:
    def __init__(self, config: dict):
        tts = config.get("tts", {})
        self.voice_id = tts.get("voice_id", "") or STIMMEN_VORSCHLAG[0][1]
        self.modell = tts.get("modell", "eleven_flash_v2_5")
        self.key = os.environ.get("ELEVENLABS_API_KEY", "").strip()

    @property
    def bereit(self) -> bool:
        return bool(self.key)

    def sprich(self, text: str) -> Iterator[bytes]:
        """Liefert das Audio als MP3-Stücke, sobald ElevenLabs sie schickt."""
        if not self.key:
            raise RuntimeError("Kein ElevenLabs-Schlüssel hinterlegt.")
        url = f"{BASIS}/text-to-speech/{self.voice_id}/stream"
        daten = {
            "text": text,
            "model_id": self.modell,
            "voice_settings": {"stability": 0.45, "similarity_boost": 0.75, "speed": 1.05},
        }
        kopf = {"xi-api-key": self.key, "accept": "audio/mpeg"}
        with httpx.stream("POST", url, json=daten, headers=kopf, timeout=60) as r:
            if r.status_code != 200:
                r.read()
                raise RuntimeError(f"ElevenLabs antwortet mit {r.status_code}.")
            for stueck in r.iter_bytes():
                if stueck:
                    yield stueck

    def stimmen(self) -> list[dict]:
        """Listet die Stimmen des Kontos, für die Auswahl im Onboarding."""
        if not self.key:
            return []
        r = httpx.get(f"{BASIS}/voices", headers={"xi-api-key": self.key}, timeout=30)
        r.raise_for_status()
        return [
            {"name": v["name"], "voice_id": v["voice_id"], "labels": v.get("labels", {})}
            for v in r.json().get("voices", [])
        ]
