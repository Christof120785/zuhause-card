# Messanleitung: einen Ladevorgang so dokumentieren, dass er zählt

Eine Messung ohne Rahmenbedingungen ist wertlos. Polestar wird jede langsame Ladung mit
„kalter Akku, das ist physikalisch normal“ erklären. Diese Anleitung sorgt dafür, dass
genau diese Antwort nicht mehr trägt.

Der beworbene Wert ist ein **„bis zu“-Wert**. Er lässt sich nur dann als nicht eingehalten
belegen, wenn nachweisbar **beste Bedingungen** herrschten. Deshalb braucht es nicht viele
Ladevorgänge, sondern ein paar **richtig** dokumentierte.

---

## Zwei Arten von Messungen

**Messung A – Bestbedingungen.** Die wichtigste. Sie nimmt Polestar jede Ausrede.
Mindestens zwei davon, besser drei.

**Messung B – Alltag.** Wie du wirklich lädst. Zeigt, was die Zusage im Alltag wert ist.
Läuft nebenbei mit, weil das Werkzeug jeden Ladevorgang aus dem Verlauf holen kann.

---

## Vor der Fahrt

- [ ] Ladesäule aussuchen: **mindestens 150 kW**, besser 300 kW oder mehr.
      Betreiber und Standort notieren.
- [ ] Ladestand so planen, dass du mit **unter 15 Prozent** ankommst und bis
      **mindestens 80 Prozent** lädst. Nur dann ist die Zusage „10 bis 80 Prozent in
      30 Minuten“ überhaupt überprüfbar.
- [ ] Mindestens **30 Minuten Fahrt** direkt davor, damit der Akku Betriebstemperatur hat.
- [ ] Die Ladesäule **im Navi als Ziel setzen**. Nur dann startet die Vorkonditionierung.
      Das ist der entscheidende Punkt: ohne gesetztes Ziel heizt das Auto den Akku nicht vor,
      und dann ist niedrige Ladeleistung tatsächlich normal.

## An der Säule

- [ ] **Nachbarplatz prüfen.** Viele Säulen teilen sich die Leistung zu zweit. Steht dort
      ein Auto, ist die Messung angreifbar – anderen Platz nehmen oder warten.
- [ ] Außentemperatur notieren.
- [ ] **Screenshot vom Display** bei Ladestart.
- [ ] **Screenshot beim höchsten Wert**, den das Auto zeigt.
- [ ] **Screenshot bei 50 und bei 80 Prozent**, mit der angezeigten Restzeit.
- [ ] Ladequittung oder Beleg des Betreibers aufheben. Darauf steht, welche Leistung die
      Säule angeboten hat – der Gegenbeweis zu „die Säule war schwach“.
- [ ] Bis mindestens 80 Prozent durchladen, **nicht vorher abstecken**.

## Nach dem Laden

```bash
python3 ladeprotokoll.py holen \
  --letzte-stunden 6 \
  --ausgabe ladevorgaenge/2026-12-03-ionity.csv \
  --saeule "Ionity Musterstadt Nord, Platz 3" \
  --betreiber Ionity \
  --saeule-kw 350 \
  --navi-ziel ja \
  --fahrt-vorher-min 45

python3 ladeprotokoll.py bericht --csv ladevorgaenge/2026-12-03-ionity.csv
```

Dann die Screenshots zum selben Ordner legen. Fertig.

---

## Was eine Messung unbrauchbar macht

| Problem | Warum es die Messung kippt |
|---|---|
| Nachbarplatz belegt | Die Säule teilt die Leistung, die Zahl sagt nichts über das Auto |
| Ladesäule nicht im Navi gesetzt | Keine Vorkonditionierung, niedrige Leistung ist dann erwartbar |
| Start über 20 Prozent Ladestand | Die Spitzenleistung liegt unten, oben wird sowieso gedrosselt |
| Kurz vor dem Laden nur wenige Minuten gefahren | Akku kalt, Polestar hat recht |
| Vor 80 Prozent abgesteckt | Die zugesagten 30 Minuten gelten für 10 bis 80 Prozent |
| Säule mit weniger als 150 kW | Dann begrenzt die Säule, nicht das Auto |

---

## Wenn auch bei Bestbedingungen zu wenig ankommt

Dann hast du den Fall. Für die Mängelanzeige brauchst du:

1. **Zwei bis drei Protokolle** unter Bestbedingungen, die dasselbe zeigen.
2. Die **Screenshots** vom Display dazu.
3. Die **Ladequittungen** der Säulen.
4. Die **CSV-Dateien**, damit jemand nachrechnen kann.
5. Den **Softwarestand** des Fahrzeugs zum Zeitpunkt der Messungen (steht im Protokoll).

Ein zusätzlicher Punkt, der viel wiegt: eine Messung bei **warmem Wetter** oder nach
langer Autobahnfahrt, bei der der Akku sicher warm war. Bleibt die Leistung auch dann
deutlich unter der Zusage, fällt die Temperatur als Erklärung weg.

## Hinweise zum weiteren Vorgehen

Die Mängelanzeige geht an den **Verkäufer** des Fahrzeugs, bei Direktvertrieb also an die
Polestar-Gesellschaft beziehungsweise den Space, über den gekauft wurde – nicht an
„Polestar“ allgemein. Üblich ist, dem Verkäufer schriftlich den Mangel zu beschreiben und
ihm eine **angemessene Frist zur Nacherfüllung** zu setzen.

Das hier ist keine Rechtsberatung. Für den förmlichen Brief und die Fristen lohnt ein Blick
der Verbraucherzentrale oder einer Anwältin oder eines Anwalts – die Messungen und
Protokolle sind die Arbeit, die ihnen sonst niemand abnimmt.
