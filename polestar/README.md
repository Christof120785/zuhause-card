# Ladeleistung Polestar 4 dokumentieren

Werkzeug, um Gleichstrom-Ladevorgänge des Polestar 4 aufzuzeichnen und daraus ein
**Ladeprotokoll** zu erzeugen, das man einer Mängelanzeige an Polestar beilegen kann.

Hintergrund: Polestar gibt für den Polestar 4 **bis zu 200 kW** Gleichstromladung an und
**10 bis 80 Prozent in 30 Minuten**, gemessen an einem Lader mit 200 kW
(Quelle: polestar.com, Spezifikationen Polestar 4). Wer das in der Praxis nicht erreicht,
braucht für eine Beschwerde Zahlen statt Eindrücke. Genau die erzeugt dieses Werkzeug.

## Was gebraucht wird

- Home Assistant mit der Integration
  [kildahldev/unofficial-polestar-api](https://github.com/kildahldev/unofficial-polestar-api)
  (über HACS als benutzerdefiniertes Repository vom Typ „Integration“).
- Python 3.9 oder neuer. **Keine Zusatzpakete** – das Werkzeug kommt mit der
  Standardbibliothek aus und läuft auf dem Pi genauso wie auf dem PC.
- Ein Langzeit-Token aus dem eigenen Home-Assistant-Benutzerprofil.

Die Integration liefert Ladeleistung, Ladestand, Spannung, Strom, Ladeart, Außentemperatur
und Softwarestand. Was sie **nicht** liefert, ist die **Temperatur der Antriebsbatterie** –
dafür braucht es den OBD-Weg, siehe unten.

## Benutzung

```bash
export HA_URL=http://homeassistant.local:8123
export HA_TOKEN=<Langzeit-Token>     # niemals in eine Datei im Repo schreiben

# 1. Prüfen, ob die Entitäten gefunden werden
python3 ladeprotokoll.py entdecken

# 2. Nach dem Laden: den Ladevorgang aus dem Verlauf holen
python3 ladeprotokoll.py holen \
  --letzte-stunden 6 \
  --ausgabe ladevorgaenge/2026-12-03-ionity.csv \
  --saeule "Ionity Musterstadt Nord, Platz 3" \
  --betreiber Ionity --saeule-kw 350 --navi-ziel ja --fahrt-vorher-min 45

# 3. Daraus das Protokoll bauen
python3 ladeprotokoll.py bericht --csv ladevorgaenge/2026-12-03-ionity.csv
```

Das Ergebnis ist eine HTML-Datei. Im Browser öffnen, mit Strg+P als PDF drucken, PDF und
CSV an die E-Mail hängen. Die CSV gehört dazu: sie macht das Protokoll nachrechenbar, und
genau das unterscheidet eine Messung von einer Behauptung.

Zum Ausprobieren ohne Auto:

```bash
python3 ladeprotokoll.py beispiel --mit-obd
python3 ladeprotokoll.py bericht --csv beispiel/ladevorgang-beispiel.csv
```

Das Beispiel in `beispiel/` ist **erfunden** und zeigt nur, wie ein Protokoll aussieht.

## Was im Protokoll steht

1. **Ergebnis im Vergleich zur Zusage** – Spitzenleistung, Dauer 10 bis 80 Prozent und
   die mittlere Leistung, jeweils gegen die Herstellerangabe gerechnet.
2. **Ladeleistung über Ladestand** – die eigentliche Ladekurve, mit der 200-kW-Linie.
3. **Ladestand über Zeit.**
4. **Messwerte je 5 Prozent Ladestand** als Tabelle.
5. **Rahmenbedingungen** – Säule, Betreiber, Nennleistung, Außentemperatur, Navi-Ziel.
   Ohne sie ist jede Messung angreifbar, siehe `MESSANLEITUNG.md`.
6. **Herkunft der Daten** – Quelle, Abtastrate, Zeitraum, Werkzeug.

Die mittlere Leistung wird aus der **eigenen Messung** hergeleitet: aus der zwischen
10 und 80 Prozent tatsächlich geladenen Energie ergibt sich, welche Durchschnittsleistung
nötig gewesen wäre, um die zugesagten 30 Minuten zu halten. Dafür braucht es keine
Annahme über die Akkugröße.

## Der OBD-Weg (später, mit Zusatzhardware)

Der Polestar 4 spricht am OBD-Stecker **nicht** das klassische Protokoll, mit dem
ELM327-Adapter und Apps wie Car Scanner arbeiten, sondern **DoIP** (Diagnose über
Ethernet, ISO 13400). Ein Bluetooth-ELM327 bringt hier nichts.

Mit einem USB-Ethernet-Adapter und dem rein lesenden Projekt
[kylegordon/polestar4-doip](https://github.com/kylegordon/polestar4-doip) sind unter
anderem auslesbar:

| Wert | Modul und DID | Umrechnung |
|---|---|---|
| Temperaturen im Akkupack (28 Fühler) | `1635 EE83` | Rohwert × 0,01 − 50 °C |
| **Ladeleistungsgrenze, die das Auto sich selbst setzt** | `1635 489C` | in 0,001 W |
| Packspannung und Packstrom | `1635 F49A` | Spannung Bytes 2–3 / 64 |
| Ladestand (roh) | `1635 4801` | Rohwert / 500 |
| Softwarestand | `1001 D0D0` | Text |

Diese zwei Werte sind der Kern einer Mängelanzeige: Steigt die Packtemperatur trotz
gesetzter Ladesäule im Navi nicht, arbeitet die **Vorkonditionierung** nicht. Bleibt die
Grenze `489C` auch bei warmem Akku deutlich unter 200 kW, widerspricht das Auto der
Werbeaussage – mit einer Zahl aus dem eigenen Steuergerät.

**Warnung aus dem Projekt:** niemals `EE13` oder `EE14` am Modul `1301` (Mobileye) lesen.
Das hat dort das Fahrassistenz-Steuergerät lahmgelegt und eine Airbag-Warnleuchte
ausgelöst. Nur im Stand auslesen, nie während der Fahrt.

Die CSV hat für diesen Fall schon die Spalten `akkutemperatur_c` und `ladegrenze_kw`.
Sind sie gefüllt, zeichnet das Protokoll die Grenze als zweite Linie mit ein.

## Austauschformat für andere Fahrer

Die CSV ist bewusst einfach gehalten, damit andere Polestar-Fahrer mitmachen können,
egal womit sie aufzeichnen. Eine Zeile je Messpunkt, Spalten in dieser Reihenfolge:

```
zeit,leistung_kw,ladestand_prozent,spannung_v,strom_a,
aussentemperatur_c,akkutemperatur_c,ladegrenze_kw,ladeart,ladestatus
```

- `zeit` als ISO 8601 mit Zeitzone, zum Beispiel `2026-12-03T14:05:00+01:00`
- Leere Felder sind erlaubt; Pflicht sind nur `zeit`, `leistung_kw` und `ladestand_prozent`
- Daneben liegt eine Datei `<name>.meta.json` mit den Rahmenbedingungen

Die CSV enthält **keine** Fahrzeug-Identifizierungsnummer, keinen Standort und keine
Kontodaten. Wer sein Protokoll teilt, sollte vorher trotzdem kurz hineinschauen: ein
Säulenname verrät einen Ort.

Je mehr Autos dieselbe Kurve zeigen, desto klarer wird aus einem Einzelfall ein Serienmangel.
