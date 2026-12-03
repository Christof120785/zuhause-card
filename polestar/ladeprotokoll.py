#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Ladeprotokoll für den Polestar 4 (DC-Schnellladen).

Zeichnet Ladevorgänge aus Home Assistant auf und erzeugt daraus ein
Ladeprotokoll als HTML-Seite, die man als PDF ausdrucken und einer
Mängelanzeige beilegen kann.

Braucht nur Python 3.9 oder neuer. Keine Zusatzpakete.

Befehle
  entdecken   Zeigt die Polestar-Entitäten in Home Assistant.
  holen       Holt einen Zeitraum aus dem Verlauf und schreibt eine CSV.
  bericht     Erzeugt aus einer CSV das Ladeprotokoll als HTML.
  beispiel    Schreibt eine erfundene Beispiel-CSV zum Ausprobieren.

Zugang zu Home Assistant (nie ins Repo schreiben):
  export HA_URL=http://homeassistant.local:8123
  export HA_TOKEN=<Langzeit-Token aus dem HA-Benutzerprofil>
"""

from __future__ import annotations

import argparse
import csv
import json
import math
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone

WERKZEUG = "ladeprotokoll.py"
VERSION = "1.0"

# Zusage von Polestar für den Polestar 4 (Quelle: polestar.com, Spezifikationen)
SOLL_SPITZE_KW = 200.0
SOLL_MINUTEN_10_80 = 30.0

# Entitäten der Integration kildahldev/unofficial-polestar-api.
# Schlüssel = Spaltenname in der CSV, Wert = Endung der entity_id.
FELDER = {
    "leistung_w": "charging_power",
    "ladestand_prozent": "battery_level",
    "spannung_v": "charging_voltage",
    "strom_a": "charging_current",
    "ladestatus": "charging_status",
    "ladeart": "charging_type",
    "stecker": "charger_connection",
    "aussentemperatur_c": "outside_temperature",
    "softwarestand": "software_version",
}

# Spalten der CSV. Das ist gleichzeitig das Austauschformat für andere Fahrer.
SPALTEN = [
    "zeit",                 # ISO 8601 mit Zeitzone
    "leistung_kw",          # Ladeleistung in kW
    "ladestand_prozent",    # Ladestand der Antriebsbatterie in %
    "spannung_v",
    "strom_a",
    "aussentemperatur_c",
    "akkutemperatur_c",     # nur mit DoIP-Adapter, sonst leer
    "ladegrenze_kw",        # nur mit DoIP-Adapter (DID 489C), sonst leer
    "ladeart",
    "ladestatus",
]

ZAHLSPALTEN = {
    "leistung_kw", "ladestand_prozent", "spannung_v", "strom_a",
    "aussentemperatur_c", "akkutemperatur_c", "ladegrenze_kw",
}


# ---------------------------------------------------------------- Hilfsmittel

def fehler(text: str) -> "NoReturn":  # type: ignore[valid-type]
    print(f"Fehler: {text}", file=sys.stderr)
    raise SystemExit(1)


def zahl(wert) -> float | None:
    """Macht aus einem HA-Zustand eine Zahl, oder None."""
    if wert is None:
        return None
    if isinstance(wert, (int, float)):
        return float(wert)
    text = str(wert).strip().replace(",", ".")
    if text in ("", "unknown", "unavailable", "none", "None"):
        return None
    try:
        return float(text)
    except ValueError:
        return None


def zeit_lesen(text: str) -> datetime:
    """Liest einen ISO-Zeitstempel, auch mit Z am Ende."""
    text = text.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    wert = datetime.fromisoformat(text)
    if wert.tzinfo is None:
        wert = wert.replace(tzinfo=timezone.utc)
    return wert


def deutsch(wert: float | None, stellen: int = 1) -> str:
    if wert is None:
        return "–"
    return f"{wert:.{stellen}f}".replace(".", ",")


def spanne(klein: float | None, gross: float | None, einheit: str,
           stellen: int = 1, ersatz: str = "– bitte nachtragen –") -> str:
    """Zeigt einen Bereich, oder nur einen Wert, wenn beide gleich sind."""
    if klein is None or gross is None:
        return ersatz
    if abs(gross - klein) < 0.05:
        return f"{deutsch(klein, stellen)} {einheit}"
    return f"{deutsch(klein, stellen)} bis {deutsch(gross, stellen)} {einheit}"


# ------------------------------------------------------- Home Assistant lesen

class HomeAssistant:
    def __init__(self, url: str, token: str, zeitlimit: int = 60) -> None:
        self.url = url.rstrip("/")
        self.token = token
        self.zeitlimit = zeitlimit

    def _abruf(self, pfad: str):
        ziel = f"{self.url}/api/{pfad.lstrip('/')}"
        anfrage = urllib.request.Request(ziel, headers={
            "Authorization": f"Bearer {self.token}",
            "Content-Type": "application/json",
        })
        try:
            with urllib.request.urlopen(anfrage, timeout=self.zeitlimit) as antwort:
                return json.loads(antwort.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            if e.code == 401:
                fehler("Home Assistant lehnt den Token ab (401). HA_TOKEN prüfen.")
            fehler(f"Home Assistant antwortet mit {e.code} auf {pfad}")
        except urllib.error.URLError as e:
            fehler(f"Home Assistant ist nicht erreichbar ({e.reason}). HA_URL prüfen.")

    def zustaende(self) -> list[dict]:
        return self._abruf("states")

    def verlauf(self, entitaeten: list[str], von: datetime, bis: datetime) -> dict[str, list[dict]]:
        frage = urllib.parse.urlencode({
            "filter_entity_id": ",".join(entitaeten),
            "end_time": bis.astimezone(timezone.utc).isoformat(),
            "minimal_response": "",
            "significant_changes_only": "0",
        })
        pfad = f"history/period/{von.astimezone(timezone.utc).isoformat()}?{frage}"
        rohdaten = self._abruf(pfad) or []
        ergebnis: dict[str, list[dict]] = {}
        for reihe in rohdaten:
            if reihe:
                ergebnis[reihe[0].get("entity_id", "")] = reihe
        return ergebnis


def polestar_entitaeten(ha: HomeAssistant) -> dict[str, str]:
    """Sucht die Polestar-Entitäten selbst, damit man kein Kennzeichen eintragen muss."""
    gefunden: dict[str, str] = {}
    alle = ha.zustaende()
    kandidaten = [z["entity_id"] for z in alle if "polestar" in z.get("entity_id", "").lower()]
    if not kandidaten:
        fehler("Keine Entität mit 'polestar' im Namen gefunden. Ist die Integration eingerichtet?")
    for spalte, endung in FELDER.items():
        treffer = [k for k in kandidaten if k.startswith("sensor.") and k.endswith("_" + endung)]
        if treffer:
            gefunden[spalte] = sorted(treffer, key=len)[0]
    return gefunden


# -------------------------------------------------------------- Zeitraster

def auf_raster(verlauf: dict[str, list[dict]], zuordnung: dict[str, str],
               von: datetime, bis: datetime, takt: int) -> list[dict]:
    """Legt alle Entitäten auf ein gemeinsames Zeitraster (Treppenfunktion)."""
    folgen: dict[str, list[tuple[datetime, str]]] = {}
    for spalte, entitaet in zuordnung.items():
        punkte = []
        for eintrag in verlauf.get(entitaet, []):
            stempel = eintrag.get("last_changed") or eintrag.get("last_updated")
            if not stempel:
                continue
            try:
                punkte.append((zeit_lesen(stempel), eintrag.get("state")))
            except ValueError:
                continue
        punkte.sort(key=lambda p: p[0])
        folgen[spalte] = punkte

    zeiger = {spalte: 0 for spalte in folgen}
    letzter = {spalte: None for spalte in folgen}
    zeilen: list[dict] = []
    jetzt = von
    schritt = timedelta(seconds=takt)

    while jetzt <= bis:
        zeile = {"zeit": jetzt.isoformat()}
        for spalte, punkte in folgen.items():
            i = zeiger[spalte]
            while i < len(punkte) and punkte[i][0] <= jetzt:
                letzter[spalte] = punkte[i][1]
                i += 1
            zeiger[spalte] = i
            zeile[spalte] = letzter[spalte]
        zeilen.append(zeile)
        jetzt += schritt
    return zeilen


def zu_csv_zeilen(raster: list[dict]) -> list[dict]:
    """Macht aus den Rasterzeilen die CSV-Spalten (Watt -> kW)."""
    ergebnis = []
    for zeile in raster:
        watt = zahl(zeile.get("leistung_w"))
        ergebnis.append({
            "zeit": zeile["zeit"],
            "leistung_kw": round(watt / 1000.0, 2) if watt is not None else "",
            "ladestand_prozent": zahl(zeile.get("ladestand_prozent")) or "",
            "spannung_v": zahl(zeile.get("spannung_v")) or "",
            "strom_a": zahl(zeile.get("strom_a")) or "",
            "aussentemperatur_c": zahl(zeile.get("aussentemperatur_c")) if zahl(zeile.get("aussentemperatur_c")) is not None else "",
            "akkutemperatur_c": "",
            "ladegrenze_kw": "",
            "ladeart": zeile.get("ladeart") or "",
            "ladestatus": zeile.get("ladestatus") or "",
        })
    return ergebnis


# ----------------------------------------------------------- Ladevorgang finden

def sitzung_schneiden(zeilen: list[dict], mindest_kw: float = 1.0,
                      luecke_sekunden: int = 180) -> list[dict]:
    """Schneidet aus den Zeilen den längsten zusammenhängenden Ladevorgang."""
    bloecke: list[list[dict]] = []
    laufend: list[dict] = []
    letzte_ladezeit: datetime | None = None

    for zeile in zeilen:
        kw = zahl(zeile.get("leistung_kw"))
        zeitpunkt = zeit_lesen(zeile["zeit"])
        laedt = kw is not None and kw >= mindest_kw
        if laedt:
            if (letzte_ladezeit is not None
                    and (zeitpunkt - letzte_ladezeit).total_seconds() > luecke_sekunden):
                bloecke.append(laufend)
                laufend = []
            laufend.append(zeile)
            letzte_ladezeit = zeitpunkt
    if laufend:
        bloecke.append(laufend)
    if not bloecke:
        return []
    return max(bloecke, key=len)


def ist_gleichstrom(sitzung: list[dict]) -> bool:
    """DC erkennen: entweder sagt es die Ladeart, oder die Leistung ist zu hoch für Wechselstrom."""
    for zeile in sitzung:
        art = str(zeile.get("ladeart") or "").upper()
        if "DC" in art:
            return True
        if "AC" in art:
            return False
    spitze = max((zahl(z.get("leistung_kw")) or 0.0) for z in sitzung) if sitzung else 0.0
    return spitze > 25.0


# -------------------------------------------------------------- Kennzahlen

def bei_ladestand(sitzung: list[dict], ziel: float, feld: str) -> float | None:
    """Wert eines Feldes beim gesuchten Ladestand, linear dazwischen gerechnet."""
    paare = []
    for zeile in sitzung:
        soc = zahl(zeile.get("ladestand_prozent"))
        wert = zahl(zeile.get(feld)) if feld != "zeit" else zeit_lesen(zeile["zeit"]).timestamp()
        if soc is not None and wert is not None:
            paare.append((soc, wert))
    if not paare:
        return None
    paare.sort(key=lambda p: p[0])
    if ziel <= paare[0][0]:
        return paare[0][1] if abs(paare[0][0] - ziel) < 2 else None
    if ziel >= paare[-1][0]:
        return paare[-1][1] if abs(paare[-1][0] - ziel) < 2 else None
    for i in range(1, len(paare)):
        links, rechts = paare[i - 1], paare[i]
        if links[0] <= ziel <= rechts[0]:
            spanne = rechts[0] - links[0]
            if spanne <= 0:
                return links[1]
            anteil = (ziel - links[0]) / spanne
            return links[1] + anteil * (rechts[1] - links[1])
    return None


def kennzahlen(sitzung: list[dict]) -> dict:
    if not sitzung:
        return {}
    start = zeit_lesen(sitzung[0]["zeit"])
    ende = zeit_lesen(sitzung[-1]["zeit"])
    leistungen = [(zeit_lesen(z["zeit"]), zahl(z.get("leistung_kw"))) for z in sitzung]
    leistungen = [(t, kw) for t, kw in leistungen if kw is not None]

    spitze_kw = max((kw for _, kw in leistungen), default=None)
    spitze_zeile = None
    if spitze_kw is not None:
        for zeile in sitzung:
            if zahl(zeile.get("leistung_kw")) == spitze_kw:
                spitze_zeile = zeile
                break

    # Energie: Fläche unter der Leistungskurve (Trapez)
    energie_kwh = 0.0
    for i in range(1, len(leistungen)):
        stunden = (leistungen[i][0] - leistungen[i - 1][0]).total_seconds() / 3600.0
        energie_kwh += (leistungen[i][1] + leistungen[i - 1][1]) / 2.0 * stunden

    soc_werte = [zahl(z.get("ladestand_prozent")) for z in sitzung]
    soc_werte = [s for s in soc_werte if s is not None]

    t10 = bei_ladestand(sitzung, 10.0, "zeit")
    t80 = bei_ladestand(sitzung, 80.0, "zeit")
    minuten_10_80 = (t80 - t10) / 60.0 if (t10 is not None and t80 is not None) else None

    im_fenster = [kw for z, kw in
                  ((z, zahl(z.get("leistung_kw"))) for z in sitzung)
                  if kw is not None
                  and (zahl(z.get("ladestand_prozent")) or -1) >= 10
                  and (zahl(z.get("ladestand_prozent")) or 999) <= 80]
    mittel_10_80 = sum(im_fenster) / len(im_fenster) if im_fenster else None

    aussen = [zahl(z.get("aussentemperatur_c")) for z in sitzung]
    aussen = [a for a in aussen if a is not None]
    akku = [zahl(z.get("akkutemperatur_c")) for z in sitzung]
    akku = [a for a in akku if a is not None]
    grenze = [zahl(z.get("ladegrenze_kw")) for z in sitzung]
    grenze = [g for g in grenze if g is not None]

    return {
        "start": start,
        "ende": ende,
        "dauer_minuten": (ende - start).total_seconds() / 60.0,
        "spitze_kw": spitze_kw,
        "spitze_bei_soc": zahl(spitze_zeile.get("ladestand_prozent")) if spitze_zeile else None,
        "energie_kwh": energie_kwh if energie_kwh > 0 else None,
        "soc_start": soc_werte[0] if soc_werte else None,
        "soc_ende": soc_werte[-1] if soc_werte else None,
        "minuten_10_80": minuten_10_80,
        "mittel_10_80": mittel_10_80,
        "aussen_min": min(aussen) if aussen else None,
        "aussen_max": max(aussen) if aussen else None,
        "akku_min": min(akku) if akku else None,
        "akku_max": max(akku) if akku else None,
        "grenze_min": min(grenze) if grenze else None,
        "grenze_max": max(grenze) if grenze else None,
        "messpunkte": len(sitzung),
        "gleichstrom": ist_gleichstrom(sitzung),
    }


# ---------------------------------------------------------------- Diagramme

# Farben aus der geprueften Standard-Palette (Slot 1 blau, Slot 2 orange).
FARBEN_CSS = """
.viz-root {
  color-scheme: light;
  --surface-1: #ffffff;
  --text-primary: #191919;
  --text-secondary: #666666;
  --gitter: #e6e6e6;
  --series-1: #257de0;
  --series-2: #f47230;
}
@media (prefers-color-scheme: dark) {
  :root:where(:not([data-theme="light"])) .viz-root {
    color-scheme: dark;
    --surface-1: #191919;
    --text-primary: #efefef;
    --text-secondary: #9c9c9c;
    --gitter: #333333;
    --series-1: #338ced;
    --series-2: #e76624;
  }
}
"""


def _schoene_schritte(min_wert: float, max_wert: float, anzahl: int = 5) -> list[float]:
    """Achsenteilung in runden Schritten."""
    if max_wert <= min_wert:
        return [min_wert]
    rohschritt = (max_wert - min_wert) / anzahl
    groesse = 10 ** math.floor(math.log10(rohschritt))
    for faktor in (1, 2, 2.5, 5, 10):
        schritt = groesse * faktor
        if rohschritt <= schritt:
            break
    start = math.floor(min_wert / schritt) * schritt
    werte = []
    wert = start
    while wert <= max_wert + schritt * 0.001:
        werte.append(round(wert, 6))
        wert += schritt
    return werte


def svg_linien(reihen: list[dict], x_titel: str, y_titel: str, dom_id: str,
               referenz: float | None = None, referenz_text: str = "",
               x_grenzen: tuple[float, float] | None = None,
               y_max_mindestens: float | None = None) -> str:
    """
    Linien-Diagramm als SVG. Eine Achse je Diagramm, nie zwei Größenordnungen
    auf einer Zeichnung. reihen = [{"name":..., "farbe":..., "punkte":[(x,y),...]}]
    """
    breite, hoehe = 760, 330
    links, rechts, oben, unten = 58, 112, 18, 46
    zeichen_breite = breite - links - rechts
    zeichen_hoehe = hoehe - oben - unten

    alle_x = [p[0] for r in reihen for p in r["punkte"]]
    alle_y = [p[1] for r in reihen for p in r["punkte"]]
    if not alle_x or not alle_y:
        return '<p class="hinweis">Keine Messpunkte vorhanden.</p>'

    x_min, x_max = (x_grenzen if x_grenzen else (min(alle_x), max(alle_x)))
    if x_max <= x_min:
        x_max = x_min + 1
    y_min = 0.0
    y_max = max(alle_y + ([referenz] if referenz else []))
    if y_max_mindestens:
        y_max = max(y_max, y_max_mindestens)
    y_max *= 1.08

    def px(x: float) -> float:
        return links + (x - x_min) / (x_max - x_min) * zeichen_breite

    def py(y: float) -> float:
        return oben + zeichen_hoehe - (y - y_min) / (y_max - y_min) * zeichen_hoehe

    teile = []
    if len(reihen) >= 2:
        marken = "".join(
            f'<span class="legenden-eintrag"><span class="legenden-marke" '
            f'style="background:{r["farbe"]}"></span>{r["name"]}</span>'
            for r in reihen
        )
        teile.append(f'<p class="legende">{marken}</p>')
    teile.append(
        f'<svg class="diagramm" id="{dom_id}" viewBox="0 0 {breite} {hoehe}" '
        f'role="img" preserveAspectRatio="xMidYMid meet">'
    )

    # Gitter und Achsenbeschriftung, zurückhaltend
    for wert in _schoene_schritte(y_min, y_max, 5):
        y = py(wert)
        teile.append(f'<line class="gitter" x1="{links}" y1="{y:.1f}" x2="{links + zeichen_breite}" y2="{y:.1f}"/>')
        teile.append(f'<text class="achse" x="{links - 10}" y="{y + 4:.1f}" text-anchor="end">{deutsch(wert, 0)}</text>')
    for wert in _schoene_schritte(x_min, x_max, 6):
        if wert < x_min - 0.001 or wert > x_max + 0.001:
            continue
        x = px(wert)
        teile.append(f'<line class="gitter" x1="{x:.1f}" y1="{oben}" x2="{x:.1f}" y2="{oben + zeichen_hoehe}"/>')
        teile.append(f'<text class="achse" x="{x:.1f}" y="{oben + zeichen_hoehe + 20}" text-anchor="middle">{deutsch(wert, 0)}</text>')

    teile.append(f'<line class="achsenlinie" x1="{links}" y1="{oben + zeichen_hoehe}" '
                 f'x2="{links + zeichen_breite}" y2="{oben + zeichen_hoehe}"/>')
    teile.append(f'<text class="achstitel" x="{links + zeichen_breite / 2:.0f}" '
                 f'y="{hoehe - 6}" text-anchor="middle">{x_titel}</text>')
    teile.append(f'<text class="achstitel" x="14" y="{oben + zeichen_hoehe / 2:.0f}" '
                 f'text-anchor="middle" transform="rotate(-90 14 {oben + zeichen_hoehe / 2:.0f})">{y_titel}</text>')

    # Referenzlinie (die Zusage des Herstellers) - Anmerkung, keine Datenserie
    if referenz is not None and referenz <= y_max:
        y = py(referenz)
        teile.append(f'<line class="referenz" x1="{links}" y1="{y:.1f}" x2="{links + zeichen_breite}" y2="{y:.1f}"/>')
        teile.append(f'<text class="referenztext" x="{links + 6}" y="{y - 8:.1f}">{referenz_text}</text>')

    # Datenlinien, 2 px, runde Enden, mit Namen direkt am Linienende
    for reihe in reihen:
        punkte = reihe["punkte"]
        if not punkte:
            continue
        pfad = " ".join(
            ("M" if i == 0 else "L") + f"{px(x):.1f},{py(y):.1f}"
            for i, (x, y) in enumerate(punkte)
        )
        teile.append(f'<path class="linie" style="stroke:{reihe["farbe"]}" d="{pfad}"/>')
        letzter = punkte[-1]
        teile.append(f'<circle class="punktring" cx="{px(letzter[0]):.1f}" cy="{py(letzter[1]):.1f}" '
                     f'r="4.5" style="fill:{reihe["farbe"]}"/>')
        teile.append(f'<text class="serienname" x="{px(letzter[0]) + 10:.1f}" '
                     f'y="{py(letzter[1]) + 4:.1f}">{reihe["name"]}</text>')

    # Ebene für das Fadenkreuz beim Darueberfahren
    teile.append(f'<g class="fadenkreuz" id="{dom_id}-kreuz" style="display:none">'
                 f'<line x1="0" y1="{oben}" x2="0" y2="{oben + zeichen_hoehe}"/>'
                 f'<circle r="5"/></g>')
    teile.append(f'<rect id="{dom_id}-feld" x="{links}" y="{oben}" width="{zeichen_breite}" '
                 f'height="{zeichen_hoehe}" fill="transparent"/>')
    teile.append("</svg>")

    geometrie = {
        "links": links, "oben": oben, "breite": zeichen_breite, "hoehe": zeichen_hoehe,
        "xMin": x_min, "xMax": x_max, "yMin": y_min, "yMax": y_max,
        "xTitel": x_titel, "yTitel": y_titel,
        "reihen": [{"name": r["name"], "farbe": r["farbe"], "punkte": r["punkte"]} for r in reihen],
    }
    teile.append(f'<script type="application/json" id="{dom_id}-daten">'
                 f'{json.dumps(geometrie)}</script>')
    return "\n".join(teile)


SKRIPT = """
function zeigeWerte(domId) {
  const svg = document.getElementById(domId);
  const feld = document.getElementById(domId + '-feld');
  const kreuz = document.getElementById(domId + '-kreuz');
  const daten = JSON.parse(document.getElementById(domId + '-daten').textContent);
  const blase = document.getElementById('blase');
  if (!svg || !feld || !daten.reihen.length) return;
  const px = (x) => daten.links + (x - daten.xMin) / (daten.xMax - daten.xMin) * daten.breite;
  const py = (y) => daten.oben + daten.hoehe - (y - daten.yMin) / (daten.yMax - daten.yMin) * daten.hoehe;

  function zeigen(ereignis) {
    const kasten = svg.getBoundingClientRect();
    const skala = daten ? (svg.viewBox.baseVal.width / kasten.width) : 1;
    const zeigerX = (ereignis.clientX - kasten.left) * skala;
    const wertX = daten.xMin + (zeigerX - daten.links) / daten.breite * (daten.xMax - daten.xMin);
    let zeilen = [];
    let ersterPunkt = null;
    daten.reihen.forEach((reihe) => {
      let nah = null, abstand = Infinity;
      reihe.punkte.forEach((p) => {
        const d = Math.abs(p[0] - wertX);
        if (d < abstand) { abstand = d; nah = p; }
      });
      if (nah) {
        if (!ersterPunkt) ersterPunkt = nah;
        zeilen.push('<span class="blase-marke" style="background:' + reihe.farbe + '"></span>' +
          reihe.name + ': <strong>' + nah[1].toLocaleString('de-DE', {maximumFractionDigits: 1}) + '</strong>');
      }
    });
    if (!ersterPunkt) return;
    kreuz.style.display = '';
    kreuz.querySelector('line').setAttribute('x1', px(ersterPunkt[0]));
    kreuz.querySelector('line').setAttribute('x2', px(ersterPunkt[0]));
    kreuz.querySelector('circle').setAttribute('cx', px(ersterPunkt[0]));
    kreuz.querySelector('circle').setAttribute('cy', py(ersterPunkt[1]));
    blase.innerHTML = '<div class="blase-kopf">' + daten.xTitel + ': ' +
      ersterPunkt[0].toLocaleString('de-DE', {maximumFractionDigits: 1}) + '</div>' +
      zeilen.map((z) => '<div>' + z + '</div>').join('');
    blase.style.display = 'block';
    blase.style.left = (ereignis.clientX + 14) + 'px';
    blase.style.top = (ereignis.clientY + 14) + 'px';
  }
  feld.addEventListener('mousemove', zeigen);
  feld.addEventListener('mouseleave', () => {
    kreuz.style.display = 'none';
    blase.style.display = 'none';
  });
}
"""


# ------------------------------------------------------------ Ladeprotokoll

def energie_fenster(sitzung: list[dict], von_soc: float, bis_soc: float) -> float | None:
    """Geladene Energie zwischen zwei Ladestaenden (Fläche unter der Kurve)."""
    punkte = []
    for zeile in sitzung:
        soc = zahl(zeile.get("ladestand_prozent"))
        kw = zahl(zeile.get("leistung_kw"))
        if soc is not None and kw is not None and von_soc <= soc <= bis_soc:
            punkte.append((zeit_lesen(zeile["zeit"]), kw))
    if len(punkte) < 2:
        return None
    summe = 0.0
    for i in range(1, len(punkte)):
        stunden = (punkte[i][0] - punkte[i - 1][0]).total_seconds() / 3600.0
        summe += (punkte[i][1] + punkte[i - 1][1]) / 2.0 * stunden
    return summe if summe > 0 else None


def tabelle_je_schritt(sitzung: list[dict], schritt: int = 5) -> list[tuple[float, float | None, float | None, float | None]]:
    """Ladeleistung, Minute und Akkutemperatur an jedem 5-Prozent-Schritt."""
    soc_werte = [zahl(z.get("ladestand_prozent")) for z in sitzung]
    soc_werte = [s for s in soc_werte if s is not None]
    if not soc_werte:
        return []
    start = int(math.ceil(min(soc_werte) / schritt) * schritt)
    ende = int(math.floor(max(soc_werte) / schritt) * schritt)
    beginn_zeit = zeit_lesen(sitzung[0]["zeit"]).timestamp()
    zeilen = []
    for soc in range(start, ende + 1, schritt):
        kw = bei_ladestand(sitzung, float(soc), "leistung_kw")
        stempel = bei_ladestand(sitzung, float(soc), "zeit")
        minute = (stempel - beginn_zeit) / 60.0 if stempel else None
        akku = bei_ladestand(sitzung, float(soc), "akkutemperatur_c")
        zeilen.append((float(soc), kw, minute, akku))
    return zeilen


def _zeile(bezeichnung: str, soll: str, ist: str, bewertung: str, klasse: str = "") -> str:
    return (f'<tr class="{klasse}"><th scope="row">{bezeichnung}</th>'
            f'<td>{soll}</td><td class="ist">{ist}</td><td>{bewertung}</td></tr>')


def abtastrate(sitzung: list[dict]) -> str:
    """Mittlerer Abstand der Messpunkte, aus den Daten selbst gelesen."""
    if len(sitzung) < 2:
        return "unbekannt"
    abstaende = []
    for i in range(1, len(sitzung)):
        abstaende.append((zeit_lesen(sitzung[i]["zeit"])
                          - zeit_lesen(sitzung[i - 1]["zeit"])).total_seconds())
    abstaende.sort()
    mitte = abstaende[len(abstaende) // 2]
    if mitte <= 0:
        return "unbekannt"
    if mitte < 60:
        return f"ein Messpunkt alle {mitte:.0f} Sekunden"
    return f"ein Messpunkt alle {mitte / 60:.0f} Minuten"


def bericht_html(sitzung: list[dict], kz: dict, meta: dict) -> str:
    start_ort = zeit_lesen(sitzung[0]["zeit"]).astimezone()
    beginn = start_ort.timestamp()

    punkte_leistung = []
    punkte_grenze = []
    punkte_soc = []
    for zeile in sitzung:
        kw = zahl(zeile.get("leistung_kw"))
        soc = zahl(zeile.get("ladestand_prozent"))
        grenze = zahl(zeile.get("ladegrenze_kw"))
        minute = (zeit_lesen(zeile["zeit"]).timestamp() - beginn) / 60.0
        if kw is not None and soc is not None:
            punkte_leistung.append((round(soc, 1), round(kw, 1)))
        if grenze is not None and soc is not None:
            punkte_grenze.append((round(soc, 1), round(grenze, 1)))
        if soc is not None:
            punkte_soc.append((round(minute, 2), round(soc, 1)))

    punkte_leistung.sort(key=lambda p: p[0])
    punkte_grenze.sort(key=lambda p: p[0])

    reihen_a = [{"name": "Gemessen", "farbe": "var(--series-1)", "punkte": punkte_leistung}]
    if punkte_grenze:
        reihen_a.append({"name": "Grenze des Autos", "farbe": "var(--series-2)", "punkte": punkte_grenze})

    diagramm_a = svg_linien(
        reihen_a, "Ladestand in Prozent", "Ladeleistung in kW", "diagramm-a",
        referenz=SOLL_SPITZE_KW, referenz_text="Zusage: bis zu 200 kW",
        x_grenzen=(0, 100), y_max_mindestens=SOLL_SPITZE_KW,
    )
    diagramm_b = svg_linien(
        [{"name": "Ladestand", "farbe": "var(--series-1)", "punkte": punkte_soc}],
        "Minuten seit Ladebeginn", "Ladestand in Prozent", "diagramm-b",
        y_max_mindestens=100,
    )

    # Soll-Ist-Vergleich
    zeilen = []
    if kz.get("spitze_kw") is not None:
        abweichung = (kz["spitze_kw"] - SOLL_SPITZE_KW) / SOLL_SPITZE_KW * 100
        bei = f" (bei {deutsch(kz['spitze_bei_soc'], 0)} % Ladestand)" if kz.get("spitze_bei_soc") is not None else ""
        zeilen.append(_zeile(
            "Spitzenladeleistung",
            "bis zu 200 kW",
            f"{deutsch(kz['spitze_kw'])} kW{bei}",
            f"{deutsch(abweichung, 0)} % – unter der Zusage" if abweichung < 0
            else f"+{deutsch(abweichung, 0)} % – über der Zusage",
            "abweichend" if abweichung < -10 else "",
        ))
    if kz.get("minuten_10_80") is not None:
        abweichung = (kz["minuten_10_80"] - SOLL_MINUTEN_10_80) / SOLL_MINUTEN_10_80 * 100
        zeilen.append(_zeile(
            "Ladedauer 10 bis 80 Prozent",
            "30 Minuten",
            f"{deutsch(kz['minuten_10_80'], 0)} Minuten",
            f"+{deutsch(abweichung, 0)} % – länger als zugesagt" if abweichung > 0
            else f"{deutsch(abweichung, 0)} % – schneller als zugesagt",
            "abweichend" if abweichung > 10 else "",
        ))
    else:
        zeilen.append(_zeile(
            "Ladedauer 10 bis 80 Prozent",
            "30 Minuten",
            "nicht messbar, der Ladevorgang deckt diesen Bereich nicht ab",
            "–",
        ))
    energie_10_80 = energie_fenster(sitzung, 10, 80)
    if energie_10_80:
        nötig = energie_10_80 / (SOLL_MINUTEN_10_80 / 60.0)
        zeilen.append(_zeile(
            "Mittlere Leistung 10 bis 80 Prozent",
            f"{deutsch(nötig, 0)} kW wären für 30 Minuten nötig",
            f"{deutsch(kz.get('mittel_10_80'))} kW",
            "aus der in diesem Fenster geladenen Energie gerechnet",
            "abweichend" if (kz.get("mittel_10_80") or 0) < nötig * 0.9 else "",
        ))
    if kz.get("grenze_max") is not None:
        zeilen.append(_zeile(
            "Vom Auto selbst gesetzte Ladegrenze",
            "bis zu 200 kW",
            f"{deutsch(kz['grenze_min'])} bis {deutsch(kz['grenze_max'])} kW",
            "aus dem Steuergerät der Batterie gelesen (DID 489C)",
            "abweichend" if kz["grenze_max"] < SOLL_SPITZE_KW * 0.9 else "",
        ))

    # Rahmenbedingungen
    rahmen = [
        ("Datum und Uhrzeit", start_ort.strftime("%d.%m.%Y, %H:%M")),
        ("Dauer des Ladevorgangs", f"{deutsch(kz.get('dauer_minuten'), 0)} Minuten"),
        ("Ladestand Start bis Ende", f"{deutsch(kz.get('soc_start'), 0)} % auf {deutsch(kz.get('soc_ende'), 0)} %"),
        ("Geladene Energie", f"{deutsch(kz.get('energie_kwh'))} kWh"),
        ("Stromart", "Gleichstrom (DC)" if kz.get("gleichstrom") else "Wechselstrom (AC)"),
        ("Ladesäule", meta.get("saeule") or "– bitte nachtragen –"),
        ("Betreiber", meta.get("betreiber") or "– bitte nachtragen –"),
        ("Nennleistung der Säule", f"{meta['saeule_kw']} kW" if meta.get("saeule_kw") else "– bitte nachtragen –"),
        ("Ladesäule im Navi als Ziel gesetzt", meta.get("navi_ziel") or "– bitte nachtragen –"),
        ("Fahrtdauer unmittelbar davor", f"{meta['fahrt_vorher_min']} Minuten" if meta.get("fahrt_vorher_min") else "– bitte nachtragen –"),
        ("Außentemperatur", spanne(kz.get("aussen_min"), kz.get("aussen_max"), "°C")),
        ("Temperatur der Antriebsbatterie",
         spanne(kz.get("akku_min"), kz.get("akku_max"), "°C",
                ersatz="nicht gemessen (nur mit OBD-Adapter auslesbar)")),
        ("Softwarestand des Fahrzeugs", meta.get("softwarestand") or "– bitte nachtragen –"),
        ("Fahrzeug", meta.get("fahrzeug") or "Polestar 4"),
    ]
    if meta.get("vin"):
        rahmen.append(("Fahrzeug-Identifizierungsnummer", meta["vin"]))
    if meta.get("notiz"):
        rahmen.append(("Anmerkung", meta["notiz"]))

    tabelle = tabelle_je_schritt(sitzung)

    kopf = f"""<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ladeprotokoll Polestar 4</title>
<style>
{FARBEN_CSS}
* {{ box-sizing: border-box; }}
body {{
  margin: 0; padding: 32px 16px; background: var(--surface-1); color: var(--text-primary);
  font: 15px/1.55 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
}}
.blatt {{ max-width: 840px; margin: 0 auto; }}
h1 {{ font-size: 25px; margin: 0 0 4px; letter-spacing: -0.01em; }}
h2 {{ font-size: 17px; margin: 36px 0 12px; padding-bottom: 7px; border-bottom: 1px solid var(--gitter); }}
.unterzeile {{ color: var(--text-secondary); margin: 0 0 8px; }}
table {{ width: 100%; border-collapse: collapse; margin: 0; font-size: 14px; }}
th, td {{ text-align: left; padding: 9px 10px; border-bottom: 1px solid var(--gitter); vertical-align: top; }}
thead th {{ color: var(--text-secondary); font-weight: 600; font-size: 12.5px;
  text-transform: uppercase; letter-spacing: 0.04em; }}
tbody th {{ font-weight: 600; width: 32%; }}
td.ist {{ font-variant-numeric: tabular-nums; font-weight: 600; }}
tr.abweichend td.ist {{ color: #dc3c3d; }}
table.zahlen td {{ font-variant-numeric: tabular-nums; }}
.diagramm {{ width: 100%; height: auto; display: block; margin: 4px 0 2px; }}
.gitter {{ stroke: var(--gitter); stroke-width: 1; }}
.achsenlinie {{ stroke: var(--gitter); stroke-width: 1; }}
.achse {{ fill: var(--text-secondary); font-size: 11.5px; }}
.achstitel {{ fill: var(--text-secondary); font-size: 12px; }}
.linie {{ fill: none; stroke-width: 2; stroke-linecap: round; stroke-linejoin: round; }}
.punktring {{ stroke: var(--surface-1); stroke-width: 2; }}
.serienname {{ fill: var(--text-primary); font-size: 12.5px; font-weight: 600; }}
.referenz {{ stroke: var(--text-secondary); stroke-width: 1.5; stroke-dasharray: 5 4; }}
.referenztext {{ fill: var(--text-secondary); font-size: 12px; }}
.fadenkreuz line {{ stroke: var(--text-secondary); stroke-width: 1; }}
.fadenkreuz circle {{ fill: none; stroke: var(--text-primary); stroke-width: 2; }}
#blase {{ position: fixed; display: none; z-index: 9; pointer-events: none;
  background: var(--surface-1); color: var(--text-primary); border: 1px solid var(--gitter);
  border-radius: 8px; padding: 8px 11px; font-size: 13px;
  box-shadow: 0 6px 20px rgba(0,0,0,.16); }}
.blase-kopf {{ color: var(--text-secondary); margin-bottom: 3px; }}
.blase-marke {{ display: inline-block; width: 9px; height: 9px; border-radius: 2px; margin-right: 6px; }}
.hinweis {{ color: var(--text-secondary); font-size: 13.5px; }}
.legende {{ margin: 10px 0 0; font-size: 13px; color: var(--text-primary); }}
.legenden-eintrag {{ margin-right: 18px; white-space: nowrap; }}
.legenden-marke {{ display: inline-block; width: 10px; height: 10px;
  border-radius: 2px; margin-right: 6px; vertical-align: -1px; }}
.quelle {{ color: var(--text-secondary); font-size: 12.5px; margin-top: 8px; }}
@media print {{
  :root {{ color-scheme: light; }}
  body {{ padding: 0; background: #fff; color: #191919; }}
  h2 {{ page-break-after: avoid; }}
  table, svg {{ page-break-inside: avoid; }}
  #blase {{ display: none !important; }}
}}
@media (max-width: 560px) {{
  tbody th {{ width: auto; }}
  body {{ padding: 20px 16px; }}
}}
</style>
</head>
<body class="viz-root">
<div class="blatt">
<h1>Ladeprotokoll Polestar 4</h1>
<p class="unterzeile">Aufzeichnung eines Gleichstrom-Ladevorgangs vom
{start_ort.strftime('%d.%m.%Y um %H:%M')} Uhr &middot; {kz.get('messpunkte', 0)} Messpunkte</p>
"""

    teile = [kopf]

    teile.append("<h2>1. Ergebnis im Vergleich zur Zusage</h2>")
    teile.append('<table><thead><tr><th scope="col">Eigenschaft</th><th scope="col">Zugesagt</th>'
                 '<th scope="col">Gemessen</th><th scope="col">Abweichung</th></tr></thead><tbody>')
    teile.extend(zeilen)
    teile.append("</tbody></table>")
    teile.append('<p class="quelle">Zugesagte Werte laut Polestar für den Polestar 4: '
                 'Gleichstromladen bis zu 200 kW, Ladedauer 10 bis 80 Prozent 30 Minuten, '
                 'gemessen an einem Lader mit 200 kW.</p>')

    teile.append("<h2>2. Ladeleistung über Ladestand</h2>")
    teile.append('<p class="hinweis">Die gemessene Ladeleistung im Verlauf des Ladestands. '
                 'Die gestrichelte Linie ist die Zusage von Polestar.</p>')
    teile.append(diagramm_a)

    teile.append("<h2>3. Ladestand über Zeit</h2>")
    teile.append(diagramm_b)

    if tabelle:
        teile.append("<h2>4. Messwerte je 5 Prozent Ladestand</h2>")
        spalte_akku = any(a is not None for _, _, _, a in tabelle)
        kopfzeile = ('<table class="zahlen"><thead><tr><th scope="col">Ladestand</th>'
                     '<th scope="col">Ladeleistung</th><th scope="col">Minute</th>')
        if spalte_akku:
            kopfzeile += '<th scope="col">Akkutemperatur</th>'
        teile.append(kopfzeile + "</tr></thead><tbody>")
        for soc, kw, minute, akku in tabelle:
            reihe = (f'<tr><td>{deutsch(soc, 0)} %</td><td>{deutsch(kw)} kW</td>'
                     f'<td>{deutsch(minute, 0)}</td>')
            if spalte_akku:
                reihe += f'<td>{deutsch(akku)} °C</td>'
            teile.append(reihe + "</tr>")
        teile.append("</tbody></table>")

    teile.append("<h2>5. Rahmenbedingungen</h2>")
    teile.append("<table><tbody>")
    for bezeichnung, wert in rahmen:
        teile.append(f'<tr><th scope="row">{bezeichnung}</th><td colspan="3">{wert}</td></tr>')
    teile.append("</tbody></table>")

    teile.append("<h2>6. Herkunft der Daten</h2>")
    teile.append("<table><tbody>")
    teile.append(f'<tr><th scope="row">Quelle</th><td>{meta.get("quelle", "Home Assistant, Polestar-Integration (Fahrzeugdaten aus der Polestar-Cloud)")}</td></tr>')
    teile.append(f'<tr><th scope="row">Abtastrate</th><td>{meta.get("takt") or abtastrate(sitzung)}</td></tr>')
    teile.append(f'<tr><th scope="row">Zeitraum der Aufzeichnung</th><td>'
                 f'{start_ort.strftime("%d.%m.%Y %H:%M:%S")} bis '
                 f'{kz["ende"].astimezone().strftime("%H:%M:%S")} Uhr</td></tr>')
    teile.append(f'<tr><th scope="row">Werkzeug</th><td>{WERKZEUG} Version {VERSION}</td></tr>')
    teile.append(f'<tr><th scope="row">Erstellt am</th><td>{datetime.now().strftime("%d.%m.%Y %H:%M")}</td></tr>')
    teile.append("</tbody></table>")
    teile.append('<p class="quelle">Die Messwerte stammen unverändert aus der Aufzeichnung. '
                 'Die zugehörige CSV-Datei liegt diesem Protokoll bei und lässt sich nachrechnen.</p>')

    teile.append('<div id="blase" role="status"></div>')
    teile.append(f"<script>{SKRIPT}\nzeigeWerte('diagramm-a');\nzeigeWerte('diagramm-b');</script>")
    teile.append("</div></body></html>")
    return "\n".join(teile)


# ------------------------------------------------------------- Beispieldaten

def beispiel_schreiben(ziel: str, mit_obd: bool = False) -> None:
    """
    Erfundener, aber realistischer Ladevorgang bei kaltem Akku:
    Spitze knapp 118 kW, danach fallende Kurve. Nur zum Ausprobieren.
    """
    start = datetime.now().astimezone().replace(microsecond=0) - timedelta(hours=3)
    zeilen = []
    soc = 8.0
    akku_temp = 6.5
    minute = 0.0
    takt = 10  # Sekunden

    while soc < 86.0 and minute < 120:
        if soc < 12:
            kw = 60 + (soc - 8) * 12
        elif soc < 30:
            kw = 108 + math.sin((soc - 12) / 18 * math.pi) * 10
        elif soc < 55:
            kw = 112 - (soc - 30) * 1.25
        elif soc < 72:
            kw = 81 - (soc - 55) * 1.6
        else:
            kw = 54 - (soc - 72) * 2.3
        kw = max(kw, 18.0)
        # Der Akku wärmt sich im Laden langsam auf, die Grenze steigt mit.
        akku_temp = min(6.5 + minute * 0.16, 24.0)
        grenze = max(min(84.0 + (akku_temp - 7.0) * 3.9, 200.0), 80.0)
        spannung = 395 + soc * 0.42
        strom = kw * 1000 / spannung
        zeilen.append({
            "zeit": (start + timedelta(seconds=int(minute * 60))).isoformat(),
            "leistung_kw": round(kw, 1),
            "ladestand_prozent": round(soc, 1),
            "spannung_v": round(spannung, 1),
            "strom_a": round(strom, 1),
            "aussentemperatur_c": 4.0,
            "akkutemperatur_c": round(akku_temp, 1) if mit_obd else "",
            "ladegrenze_kw": round(grenze, 1) if mit_obd else "",
            "ladeart": "DC",
            "ladestatus": "CHARGING",
        })
        # 94 kWh nutzbar als Annahme nur für die Beispieldaten
        soc += kw * (takt / 3600.0) / 94.0 * 100.0
        minute += takt / 60.0

    csv_schreiben(ziel, zeilen)
    with open(meta_pfad(ziel), "w", encoding="utf-8") as datei:
        json.dump({
            "quelle": "Erfundene Beispieldaten, kein echter Ladevorgang",
            "takt": f"ein Messpunkt alle {takt} Sekunden",
            "fahrzeug": "Polestar 4 (Beispiel)",
        }, datei, ensure_ascii=False, indent=2)
    print(f"Beispiel geschrieben: {ziel} ({len(zeilen)} Messpunkte"
          f"{', mit OBD-Werten' if mit_obd else ''})")


# ------------------------------------------------------------------- Dateien

def csv_schreiben(pfad: str, zeilen: list[dict]) -> None:
    ordner = os.path.dirname(os.path.abspath(pfad))
    if ordner:
        os.makedirs(ordner, exist_ok=True)
    with open(pfad, "w", newline="", encoding="utf-8") as datei:
        schreiber = csv.DictWriter(datei, fieldnames=SPALTEN)
        schreiber.writeheader()
        for zeile in zeilen:
            schreiber.writerow({spalte: zeile.get(spalte, "") for spalte in SPALTEN})


def csv_lesen(pfad: str) -> list[dict]:
    if not os.path.exists(pfad):
        fehler(f"Datei nicht gefunden: {pfad}")
    with open(pfad, newline="", encoding="utf-8") as datei:
        leser = csv.DictReader(datei)
        if not leser.fieldnames or "zeit" not in leser.fieldnames:
            fehler(f"{pfad} sieht nicht wie eine Ladeprotokoll-CSV aus (Spalte 'zeit' fehlt).")
        return [dict(zeile) for zeile in leser]


def meta_pfad(csv_datei: str) -> str:
    return os.path.splitext(csv_datei)[0] + ".meta.json"


def meta_lesen(csv_datei: str) -> dict:
    pfad = meta_pfad(csv_datei)
    if os.path.exists(pfad):
        with open(pfad, encoding="utf-8") as datei:
            return json.load(datei)
    return {}


def meta_aus_argumenten(args) -> dict:
    felder = ("saeule", "betreiber", "saeule_kw", "navi_ziel",
              "fahrt_vorher_min", "vin", "notiz", "fahrzeug")
    return {feld: getattr(args, feld) for feld in felder if getattr(args, feld, None)}


def meta_argumente(unter) -> None:
    unter.add_argument("--saeule", help="Name und Ort der Ladesäule")
    unter.add_argument("--betreiber", help="Betreiber der Ladesäule, zum Beispiel Ionity")
    unter.add_argument("--saeule-kw", help="Nennleistung der Ladesäule in kW")
    unter.add_argument("--navi-ziel", choices=["ja", "nein"],
                       help="War die Ladesäule im Navi als Ziel gesetzt?")
    unter.add_argument("--fahrt-vorher-min", help="Fahrtdauer direkt davor in Minuten")
    unter.add_argument("--vin", help="Fahrzeug-Identifizierungsnummer (optional)")
    unter.add_argument("--fahrzeug", help="Fahrzeugbezeichnung, Vorgabe: Polestar 4")
    unter.add_argument("--notiz", help="Freie Anmerkung")


# --------------------------------------------------------------------- Befehle

def verbindung(args) -> HomeAssistant:
    url = args.ha_url or os.environ.get("HA_URL")
    token = args.ha_token or os.environ.get("HA_TOKEN")
    if not url or not token:
        fehler("HA_URL und HA_TOKEN fehlen. Beispiel:\n"
               "  export HA_URL=http://homeassistant.local:8123\n"
               "  export HA_TOKEN=<Langzeit-Token aus dem HA-Benutzerprofil>")
    return HomeAssistant(url, token)


def befehl_entdecken(args) -> None:
    ha = verbindung(args)
    zuordnung = polestar_entitaeten(ha)
    zustaende = {z["entity_id"]: z for z in ha.zustaende()}
    print("Gefundene Polestar-Entitäten:\n")
    for spalte in FELDER:
        entitaet = zuordnung.get(spalte)
        if entitaet:
            wert = zustaende.get(entitaet, {}).get("state", "?")
            print(f"  {spalte:22s} {entitaet:58s} = {wert}")
        else:
            print(f"  {spalte:22s} NICHT GEFUNDEN (Endung _{FELDER[spalte]})")
    fehlend = [s for s in ("leistung_w", "ladestand_prozent") if s not in zuordnung]
    if fehlend:
        print(f"\nAchtung: {', '.join(fehlend)} fehlt. Ohne diese Werte geht kein Protokoll.")
    else:
        print("\nDie Pflichtwerte sind da. 'holen' kann laufen.")


def befehl_holen(args) -> None:
    ha = verbindung(args)
    zuordnung = polestar_entitaeten(ha)
    for pflicht in ("leistung_w", "ladestand_prozent"):
        if pflicht not in zuordnung:
            fehler(f"Entität für {pflicht} nicht gefunden. Erst 'entdecken' laufen lassen.")

    if args.von:
        von = zeit_lesen(args.von) if "T" in args.von else \
            datetime.strptime(args.von, "%Y-%m-%d %H:%M").astimezone()
    else:
        von = datetime.now().astimezone() - timedelta(hours=args.letzte_stunden)
    bis = (zeit_lesen(args.bis) if args.bis and "T" in args.bis else
           datetime.strptime(args.bis, "%Y-%m-%d %H:%M").astimezone() if args.bis
           else datetime.now().astimezone())

    print(f"Hole Verlauf von {von.strftime('%d.%m.%Y %H:%M')} bis {bis.strftime('%d.%m.%Y %H:%M')} ...")
    verlauf = ha.verlauf(list(zuordnung.values()), von, bis)
    raster = auf_raster(verlauf, zuordnung, von, bis, args.takt)
    zeilen = zu_csv_zeilen(raster)

    if not args.ganzer_zeitraum:
        sitzung = sitzung_schneiden(zeilen)
        if not sitzung:
            fehler("In diesem Zeitraum wurde kein Ladevorgang gefunden "
                   "(keine Leistung über 1 kW). Zeitraum vergrößern oder "
                   "--ganzer-zeitraum verwenden.")
        zeilen = sitzung

    csv_schreiben(args.ausgabe, zeilen)

    softwarestand = ""
    if "softwarestand" in zuordnung:
        for eintrag in verlauf.get(zuordnung["softwarestand"], []):
            if eintrag.get("state") not in (None, "unknown", "unavailable"):
                softwarestand = eintrag["state"]
    meta = {
        "quelle": "Home Assistant, Polestar-Integration (Fahrzeugdaten aus der Polestar-Cloud)",
        "takt": f"ein Messpunkt alle {args.takt} Sekunden",
        "entitaeten": zuordnung,
    }
    if softwarestand:
        meta["softwarestand"] = softwarestand
    meta.update(meta_aus_argumenten(args))
    with open(meta_pfad(args.ausgabe), "w", encoding="utf-8") as datei:
        json.dump(meta, datei, ensure_ascii=False, indent=2)

    erste = zeit_lesen(zeilen[0]["zeit"]).astimezone()
    letzte = zeit_lesen(zeilen[-1]["zeit"]).astimezone()
    print(f"Geschrieben: {args.ausgabe} ({len(zeilen)} Messpunkte, "
          f"{erste.strftime('%H:%M')} bis {letzte.strftime('%H:%M')} Uhr)")
    print(f"Rahmendaten: {meta_pfad(args.ausgabe)}")


def befehl_bericht(args) -> None:
    zeilen = csv_lesen(args.csv)
    sitzung = zeilen if args.ganzer_zeitraum else (sitzung_schneiden(zeilen) or zeilen)
    if len(sitzung) < 3:
        fehler("Zu wenige Messpunkte für ein Protokoll.")
    kz = kennzahlen(sitzung)
    if not kz.get("gleichstrom"):
        print("Hinweis: Dieser Ladevorgang sieht nach Wechselstrom aus. "
              "Der Vergleich mit den 200 kW gilt nur für Gleichstrom.", file=sys.stderr)

    meta = meta_lesen(args.csv)
    meta.update(meta_aus_argumenten(args))
    ziel = args.ausgabe or os.path.splitext(args.csv)[0] + ".html"
    with open(ziel, "w", encoding="utf-8") as datei:
        datei.write(bericht_html(sitzung, kz, meta))

    print(f"Ladeprotokoll geschrieben: {ziel}")
    print(f"  Spitzenladeleistung      {deutsch(kz.get('spitze_kw'))} kW "
          f"(Zusage bis zu {deutsch(SOLL_SPITZE_KW, 0)} kW)")
    if kz.get("minuten_10_80") is not None:
        print(f"  Dauer 10 bis 80 Prozent  {deutsch(kz['minuten_10_80'], 0)} Minuten "
              f"(Zusage {deutsch(SOLL_MINUTEN_10_80, 0)} Minuten)")
    else:
        print("  Dauer 10 bis 80 Prozent  nicht messbar, Bereich nicht abgedeckt")
    print(f"  Geladene Energie         {deutsch(kz.get('energie_kwh'))} kWh")
    print("\nZum Anhängen an eine E-Mail: Datei im Browser öffnen und "
          "als PDF drucken (Strg+P). Die CSV mitschicken.")


def main(argv: list[str] | None = None) -> int:
    leser = argparse.ArgumentParser(
        prog="ladeprotokoll.py",
        description="Zeichnet Ladevorgänge des Polestar 4 auf und erzeugt ein Ladeprotokoll.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="Zugang: export HA_URL=... und export HA_TOKEN=... (nie ins Repo schreiben)",
    )
    leser.add_argument("--ha-url", help="Adresse von Home Assistant, sonst aus HA_URL")
    leser.add_argument("--ha-token", help="Langzeit-Token, sonst aus HA_TOKEN")
    unterbefehle = leser.add_subparsers(dest="befehl", required=True)

    u1 = unterbefehle.add_parser("entdecken", help="Zeigt die Polestar-Entitäten in Home Assistant")
    u1.set_defaults(funktion=befehl_entdecken)

    u2 = unterbefehle.add_parser("holen", help="Holt einen Ladevorgang aus dem Verlauf in eine CSV")
    u2.add_argument("--von", help="Startzeit, Format 2026-12-03 14:30")
    u2.add_argument("--bis", help="Endzeit, Format 2026-12-03 15:30")
    u2.add_argument("--letzte-stunden", type=int, default=12,
                    help="statt --von: so viele Stunden zurück (Vorgabe 12)")
    u2.add_argument("--takt", type=int, default=10, help="Abstand der Messpunkte in Sekunden (Vorgabe 10)")
    u2.add_argument("--ausgabe", default="ladevorgang.csv", help="Zieldatei (Vorgabe ladevorgang.csv)")
    u2.add_argument("--ganzer-zeitraum", action="store_true",
                    help="nicht auf den Ladevorgang zuschneiden")
    meta_argumente(u2)
    u2.set_defaults(funktion=befehl_holen)

    u3 = unterbefehle.add_parser("bericht", help="Erzeugt aus einer CSV das Ladeprotokoll als HTML")
    u3.add_argument("--csv", required=True, help="CSV-Datei mit den Messwerten")
    u3.add_argument("--ausgabe", help="Zieldatei, Vorgabe: wie die CSV, aber .html")
    u3.add_argument("--ganzer-zeitraum", action="store_true",
                    help="nicht auf den Ladevorgang zuschneiden")
    meta_argumente(u3)
    u3.set_defaults(funktion=befehl_bericht)

    u4 = unterbefehle.add_parser("beispiel", help="Schreibt eine erfundene Beispiel-CSV")
    u4.add_argument("--ausgabe", default="beispiel/ladevorgang-beispiel.csv", help="Zieldatei")
    u4.add_argument("--mit-obd", action="store_true",
                    help="auch Akkutemperatur und Ladegrenze erfinden (wie mit OBD-Adapter)")
    u4.set_defaults(funktion=lambda a: beispiel_schreiben(a.ausgabe, a.mit_obd))

    args = leser.parse_args(argv)
    args.funktion(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
