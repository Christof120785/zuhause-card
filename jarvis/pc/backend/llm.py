"""Gespräch mit Claude. Hält den Verlauf und ruft die Anthropic-API auf."""
from __future__ import annotations

import logging
import os
from pathlib import Path

import anthropic

log = logging.getLogger("jarvis.llm")

HIER = Path(__file__).resolve().parent
SYSTEM_DATEI = HIER / "prompts" / "system.md"

# Wie viele Nachrichten (Benutzer + Jarvis) im Kurzzeitgedächtnis bleiben.
VERLAUF_MAX = 24


class Gehirn:
    def __init__(self, config: dict):
        self.config = config
        llm = config.get("llm", {})
        self.modell_schnell = llm.get("modell_schnell", "claude-haiku-5-5")
        self.modell_stark = llm.get("modell_stark", "claude-sonnet-5-5")
        self.max_tokens = int(llm.get("max_tokens", 1024))
        self.verlauf: list[dict] = []
        self.tokens_heute = {"ein": 0, "aus": 0}

        user = config.get("user", {})
        vorlage = SYSTEM_DATEI.read_text(encoding="utf-8")
        self.system = vorlage.format(
            name=user.get("name", "Christof"),
            anrede=user.get("anrede", "Sir"),
        )

        self.key = os.environ.get("ANTHROPIC_API_KEY", "").strip()
        self.client = anthropic.Anthropic(api_key=self.key) if self.key else None

    @property
    def bereit(self) -> bool:
        return self.client is not None

    def zuruecksetzen(self) -> None:
        self.verlauf = []

    def _kuerzen(self) -> None:
        if len(self.verlauf) > VERLAUF_MAX:
            self.verlauf = self.verlauf[-VERLAUF_MAX:]

    def antwort(self, text: str, stark: bool = False) -> dict:
        """Schickt den Text an Claude und gibt {'text': ..., 'modell': ...} zurück."""
        if not self.client:
            return {
                "fehler": "Kein Anthropic-Schlüssel hinterlegt. Trage ihn in die .env ein "
                "(ANTHROPIC_API_KEY) und starte Jarvis neu."
            }

        self.verlauf.append({"role": "user", "content": text})
        self._kuerzen()
        modell = self.modell_stark if stark else self.modell_schnell

        anfrage = dict(
            model=modell,
            max_tokens=self.max_tokens,
            system=self.system,
            messages=self.verlauf,
        )
        # Für kurze Sprachantworten ist Nachdenken unnötig und kostet nur Zeit.
        ohne_denken = dict(anfrage, thinking={"type": "disabled"},
                           output_config={"effort": "low"})

        try:
            try:
                res = self.client.messages.create(**ohne_denken)
            except anthropic.BadRequestError:
                # Manche Modelle lassen das Abschalten nicht zu.
                res = self.client.messages.create(**anfrage)
        except anthropic.APIStatusError as e:
            log.warning("API-Fehler %s", e)
            return {"fehler": f"Die Anthropic-API antwortet nicht ({e.status_code})."}
        except anthropic.APIConnectionError:
            return {"fehler": "Keine Verbindung zur Anthropic-API."}

        if res.stop_reason == "refusal":
            self.verlauf.pop()
            return {"fehler": "Diese Anfrage möchte ich nicht beantworten."}

        antwort = "".join(b.text for b in res.content if b.type == "text").strip()
        self.verlauf.append({"role": "assistant", "content": antwort})
        self.tokens_heute["ein"] += res.usage.input_tokens
        self.tokens_heute["aus"] += res.usage.output_tokens
        log.info("Tokens heute: ein %(ein)s, aus %(aus)s", self.tokens_heute)
        return {"text": antwort, "modell": modell}
