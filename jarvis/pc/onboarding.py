"""Fragt die nötigen Angaben ab und schreibt config.json und .env.

Aufruf:  python onboarding.py
Nichts davon landet im Repo: beide Dateien stehen in .gitignore.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parent
sys.path.insert(0, str(WURZEL / "backend"))

CONFIG = WURZEL / "config.json"
VORLAGE = WURZEL / "config.example.json"
ENV = WURZEL / ".env"


def frage(text: str, standard: str = "") -> str:
    zusatz = f" [{standard}]" if standard else ""
    antwort = input(f"{text}{zusatz}: ").strip()
    return antwort or standard


def geheim(text: str) -> str:
    import getpass
    return getpass.getpass(f"{text} (Eingabe bleibt unsichtbar): ").strip()


def env_lesen() -> dict:
    werte = {}
    if ENV.exists():
        for z in ENV.read_text(encoding="utf-8").splitlines():
            if "=" in z and not z.strip().startswith("#"):
                k, _, v = z.partition("=")
                werte[k.strip()] = v.strip()
    return werte


def env_schreiben(werte: dict) -> None:
    zeilen = ["# Schlüssel für Jarvis. Nicht weitergeben, nicht einchecken."]
    zeilen += [f"{k}={v}" for k, v in werte.items() if v]
    ENV.write_text("\n".join(zeilen) + "\n", encoding="utf-8")
    try:
        ENV.chmod(0o600)
    except OSError:
        pass


def anthropic_pruefen(key: str) -> bool:
    try:
        import anthropic
        anthropic.Anthropic(api_key=key).models.list(limit=1)
        return True
    except Exception as e:
        print(f"  Der Schlüssel wird abgelehnt: {e}")
        return False


def stimme_waehlen(key: str, bisher: str) -> str:
    from tts import STIMMEN_VORSCHLAG
    print("\nStimmen im Charakter eines ruhigen Butlers:")
    for i, (name, vid, info) in enumerate(STIMMEN_VORSCHLAG, 1):
        print(f"  {i}. {name} – {info}")
    eigene = []
    try:
        import httpx
        r = httpx.get("https://api.elevenlabs.io/v1/voices",
                      headers={"xi-api-key": key}, timeout=20)
        if r.status_code == 200:
            eigene = [(v["name"], v["voice_id"]) for v in r.json().get("voices", [])]
    except Exception:
        pass
    for i, (name, vid) in enumerate(eigene, len(STIMMEN_VORSCHLAG) + 1):
        print(f"  {i}. {name} – aus deinem Konto")
    wahl = frage("Nummer der Stimme (oder eine Voice-ID einfügen)", "1")
    alle = [(n, v) for n, v, _ in STIMMEN_VORSCHLAG] + eigene
    if wahl.isdigit() and 1 <= int(wahl) <= len(alle):
        name, vid = alle[int(wahl) - 1]
        print(f"  Gewählt: {name}")
        return vid
    return wahl or bisher


def liste(text: str, bisher: list) -> list:
    if bisher:
        print(f"  bisher: {', '.join(bisher)}")
    roh = input(f"{text} (mit Komma trennen, leer lassen zum Überspringen): ").strip()
    return [t.strip() for t in roh.split(",") if t.strip()] if roh else bisher


def main() -> None:
    cfg = json.loads((CONFIG if CONFIG.exists() else VORLAGE).read_text(encoding="utf-8"))
    env = env_lesen()
    print("\n=== Jarvis einrichten ===")
    print("Alles landet nur auf diesem Rechner. Abbrechen mit Strg+C.\n")

    u = cfg.setdefault("user", {})
    u["name"] = frage("Dein Name", u.get("name", "Christof"))
    u["anrede"] = frage("Wie soll Jarvis dich ansprechen", u.get("anrede", "Sir"))

    print("\n--- Claude (Anthropic) ---")
    print("Schlüssel holen: console.anthropic.com → API Keys.")
    print("Achtung: Die API wird nach Verbrauch abgerechnet, getrennt vom Claude-Abo.")
    if env.get("ANTHROPIC_API_KEY") and frage("Schlüssel ist hinterlegt. Behalten? (j/n)", "j").lower() == "j":
        pass
    else:
        key = geheim("Anthropic API Key")
        if key and anthropic_pruefen(key):
            env["ANTHROPIC_API_KEY"] = key
            print("  Schlüssel akzeptiert.")

    print("\n--- Stimme (ElevenLabs) ---")
    print("Schlüssel holen: elevenlabs.io → Profil → API Keys. Der Gratis-Tarif reicht zum Testen.")
    if env.get("ELEVENLABS_API_KEY") and frage("Schlüssel ist hinterlegt. Behalten? (j/n)", "j").lower() == "j":
        key = env["ELEVENLABS_API_KEY"]
    else:
        key = geheim("ElevenLabs API Key")
        if key:
            env["ELEVENLABS_API_KEY"] = key
    if key:
        cfg.setdefault("tts", {})["voice_id"] = stimme_waehlen(key, cfg.get("tts", {}).get("voice_id", ""))

    print("\n--- Alltag ---")
    w = cfg.setdefault("wetter", {})
    w["ort"] = frage("Ort fürs Wetter", w.get("ort", "Klein Schneen"))
    a = cfg.setdefault("autostart", {})
    a["programme"] = liste("Programme, die nach dem Klatschen starten", a.get("programme", []))
    a["webseiten"] = liste("Webseiten, die dann öffnen", a.get("webseiten", []))
    a["spotify"] = frage("Spotify-Link für den Start (optional)", a.get("spotify", ""))
    d = cfg.setdefault("dateien", {})
    d["lesbar"] = liste("Ordner oder Dateien, die Jarvis lesen darf", d.get("lesbar", []))

    print("\nMicrosoft 365, Google und Home Assistant kommen in den späteren Etappen dran.")

    CONFIG.write_text(json.dumps(cfg, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    env_schreiben(env)
    print(f"\nGespeichert: {CONFIG.name} und {ENV.name} (beide bleiben auf diesem Rechner).")
    print("Starten mit:  python backend/main.py   →   http://localhost:"
          f"{cfg.get('server', {}).get('port', 8765)}")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nAbgebrochen. Es wurde nichts geändert.")
