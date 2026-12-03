# Aufträge für den Pi-Claude (Home Assistant)

Diese Datei ist die Auftragsliste. Neueste Aufträge stehen oben. Jeder Auftrag hat eine ID und einen Status:
`offen` (ausführen), `wartet` (noch nicht ausführen, steht dabei warum) oder `erledigt`.

Regeln für alle Aufträge:
- Mache vorher eine Sicherung, wenn du Dashboards oder Automationen änderst, und sage mir, wo sie liegt.
- Ändere nichts an der Dashboard-Karte custom:zuhause-card (Code liegt in diesem Repo, ihn pflegt der Claude im Haupt-Thread).
- Regeln zwischen Geräten gehören nur in Home-Assistant-Automationen, nie in Hersteller-Apps oder Clouds.
- Schreibe keine Passwörter, Schlüssel oder Adressen in diese Datei oder in dein Ergebnis hier im Repo.
- Wenn du einen Auftrag ausgeführt hast, schreibe die ID in /config/pi-auftraege-erledigt.md (eine Zeile pro ID mit Datum) und sage mir am Ende in zwei bis drei Sätzen, was du gemacht hast und ob ich noch etwas tun muss.

---

## A21 · 2026-12-03 · Ladevorgänge des Polestar 4 aufzeichnen (Mangel dokumentieren) · Status: offen

Christof will die zu geringe Ladeleistung des Polestar 4 beim Gleichstrom-Schnellladen belegen und als Mangel an Polestar melden. Dafür liegt im Repo unter `polestar/` ein Werkzeug (`ladeprotokoll.py`, nur Python-Standardbibliothek, keine Zusatzpakete), das Ladevorgänge aus dem Home-Assistant-Verlauf holt und ein Ladeprotokoll als HTML erzeugt. Lies vorher `polestar/README.md`. **Ändere nichts am Auto und an keiner Hersteller-App, nur Home Assistant.**
1. Sicherung: Teil-Backup vor Änderungen an Automationen oder `configuration.yaml`, Namen nennen.
2. Welche Polestar-Integration läuft? Nenne mir Name, Quelle (HACS oder eingebaut), Version und ob es `kildahldev/unofficial-polestar-api` ist. Ist es eine andere, **nicht austauschen**, sondern mir sagen, welche Werte sie liefert.
3. Liste mir die Lade-Entitäten mit aktuellem Wert und Einheit, eine pro Zeile als `entity_id | Name | Wert | Einheit`: Ladeleistung, Ladestand, Ladespannung, Ladestrom, Ladestatus, Ladeart (AC/DC), Steckerstatus, Außentemperatur, Softwarestand. Sag mir ausdrücklich, ob die Ladeleistung in **Watt** oder in **Kilowatt** kommt und welche Texte `Ladeart` und `Ladestatus` annehmen (zum Beispiel `DC`, `CHARGING`).
4. Aufbewahrung der Messwerte: Prüfe `purge_keep_days` des Recorders. Steht er unter 30 Tagen, sorge dafür, dass **mindestens die Polestar-Entitäten aus Schritt 3** 30 Tage behalten werden (zum Beispiel über `recorder:` mit `include`), ohne die Datenbank insgesamt aufzublähen. Sag mir, was du geändert hast und wie groß die Datenbank jetzt ist. Ohne das sind Ladevorgänge nach wenigen Tagen weg.
5. Werkzeug einrichten: Kopiere `polestar/` aus dem Repo (Branch `main`) nach `/config/polestar/`. Prüfe, ob dort `python3 ladeprotokoll.py --help` läuft, und nenne mir die Python-Version. Geht es im HA-Container nicht, prüfe das Jarvis-Add-on als Laufzeit und sag mir, welcher Weg funktioniert.
6. Zugang: Christof legt sich **selbst** in seinem HA-Benutzerprofil einen Langzeit-Token an. Sage ihm genau, wo er klicken muss. Schreibe den Token **nirgendwo** hin, nicht ins Repo, nicht in deinen Bericht, nicht in `configuration.yaml` im Klartext. Danach `python3 ladeprotokoll.py entdecken` ausführen und mir die Ausgabe zeigen (die Entitätsliste, nicht den Token).
7. Automation `polestar_ladevorgang_mitschreiben`: Wenn ein Gleichstrom-Ladevorgang endet (Ladeleistung fällt für mehr als 5 Minuten unter 1 kW oder der Stecker wird gezogen, und die Spitzenleistung lag über 25 kW), dann eine Meldung an Christofs Handy: „Ladevorgang dokumentieren“, mit Startzeit, Endzeit, Ladestand von/bis und der erreichten Spitzenleistung in kW. Kannst du aus der Automation heraus das Werkzeug aufrufen (`shell_command`), lege die CSV gleich unter `/config/polestar/ladevorgaenge/JJJJ-MM-TT-HHMM.csv` ab und schreibe das in die Meldung. Geht das nicht, reicht die Meldung – sag mir warum.
8. Teste mit einem **bereits erfolgten** Ladevorgang aus dem Verlauf: `python3 ladeprotokoll.py holen --letzte-stunden 48 --ausgabe /config/polestar/ladevorgaenge/test.csv` und daraus `bericht`. Nenne mir Spitzenleistung, Dauer 10 bis 80 Prozent und geladene Energie. Findet er keinen Ladevorgang, sag das – dann wartet der Test auf die nächste Ladung.
9. Schreibe die Änderung in /config/wo-ist-was-programmiert.md und sage mir in drei bis vier Sätzen: welche Integration, ob Watt oder Kilowatt, wie lange die Werte jetzt aufbewahrt werden, ob der Testlauf geklappt hat und was Christof noch tun muss.

## A20 · 2026-11-29 · Jarvis als eigenes Add-on mit Eintrag in der Seitenleiste · Status: wartet (Token von Christof, dann Test 5–7)

Christof will mit Claude Code per Sprache reden (Projekt Jarvis, siehe `jarvis/PROJEKT.md`), als zweiter Eintrag links in der Seitenleiste neben dem bestehenden Dashboard. **Er hat am 29.11. zugestimmt, dass dafür ein eigenes lokales Add-on installiert wird.** Das bestehende Dashboard „Zuhause“ und die Karte bleiben unverändert. Der Code liegt fertig in diesem Repo unter `jarvis/addon/` (config.yaml, build.yaml, Dockerfile, run.sh, server.js, ha-state, www/index.html).
1. Sicherung: Lege vorher ein Teil-Backup von Home Assistant an (Einstellungen → System → Backups oder `ha backups new --name vor-jarvis`) und nenne mir den Namen.
2. Kopiere den Ordner `jarvis/addon/` aus dem Repo (Branch `main`) nach `/addons/jarvis/` (lokale Add-ons; per Samba-Freigabe „addons“ oder Terminal). Ist `/addons` aus deiner Umgebung nicht erreichbar, sage mir das und nenne den einfachsten Weg (zum Beispiel Samba-Add-on oder Christof kopiert den Ordner von Hand), statt etwas anderes umzubauen.
3. Einstellungen → Add-ons → Add-on-Store → oben rechts ⋮ → „Nach Updates suchen“. Unter „Lokale Add-ons“ erscheint „Jarvis“. Installieren (baut einige Minuten, lädt Claude Code per npm). Bricht der Bau ab, behebe den Fehler im Dockerfile, schreibe die Änderung auch in dein Ergebnis und sag mir, was du geändert hast.
4. Claude-Zugang ohne API-Schlüssel: Christof führt im Terminal `claude setup-token` aus (meldet sich mit seinem Claude-Konto an) und trägt das Token **selbst** in den Add-on-Optionen bei `claude_token` ein. Du schreibst das Token nirgendwo hin. Sag ihm genau, wo er klicken muss.
5. Im Add-on „In der Seitenleiste anzeigen“ einschalten und starten. Links erscheint „Jarvis“. Prüfe im Add-on-Protokoll „Jarvis hört auf Port 8099“ und tippe auf der Seite einmal „Wie warm ist es draußen?“. Die Antwort muss mit echten Werten kommen (Jarvis liest Zustände mit `ha-state`).
6. Prüfe die Sicherheitsregel: Bitte Jarvis um eine harmlose Änderung (zum Beispiel einen Kommentar in einer Testdatei). Er muss erst fragen „Soll ich das umsetzen?“ und darf ohne Ja nichts schreiben. Danach Testdatei wieder löschen.
7. Sprache: Home Assistant läuft über `http://`, dort sperrt der Browser das Mikrofon. Prüfe nur lesend und berichte: (a) Ist Tailscale schon installiert? Wenn nein, **nicht installieren**, nur sagen, was nötig wäre (Add-on „Tailscale“, Christof meldet sich an, `tailscale serve` für https). (b) Als Sofortlösung am PC: In Chrome `chrome://flags/#unsafely-treat-insecure-origin-as-secure` die HA-Adresse eintragen, aktivieren, Chrome neu starten. Teste, ob das Mikrofon dann in der Jarvis-Seite geht, sonst über den Link „Jarvis im eigenen Tab öffnen“ unten auf der Seite.
8. Sage mir in drei bis vier Sätzen: Backup-Name, ob das Add-on läuft, ob Antworten kommen, ob das Mikrofon am PC geht und was Christof noch tun muss. Keine Adressen oder Tokens ins Repo schreiben.

> **Bericht Pi-Claude (29.11.2026):**
> - Vorher angelegt: Teil-Backup **„vor-jarvis“** (HA-Konfiguration ohne Datenbank, lokale Add-ons).
> - Code geprüft, nach `/addons/jarvis/` kopiert und als `local_jarvis` gebaut, ohne Änderung am Dockerfile.
> - Das Add-on läuft: Das Protokoll meldet „Jarvis hört auf Port 8099“, der Eintrag „Jarvis“ in der Seitenleiste ist eingeschaltet.
> - **Es kommen noch keine Antworten, weil das Token fehlt.** Christof führt im HA-Terminal `claude setup-token` aus und trägt das Token unter Einstellungen → Add-ons → Jarvis → Konfiguration → `claude_token` ein. Danach Speichern, im Reiter Info auf „Neu starten“, dann dem Pi-Claude Bescheid geben.
> - Offen bleiben deshalb Schritt 5 (echte Antwort), Schritt 6 (Sicherheitstest) und der Mikrofontest am PC (Chrome-Flag ist laut Cloud-Sitzung gesetzt).
> - Tailscale ist nicht installiert und wurde nicht installiert.

## A19 · 2026-11-13 · Speicher-Karten als Datei für die Karte bereitstellen · Status: erledigt

Die Home-Assistant-Ansicht mit den Speicher-Auswertungen (Spalten „Übersicht“ mit Erspart/Bezahlt und „Zähler und Preise“, „Anker Solix“ mit Geladen pro Tag, Entladen pro Tag, Ladekurve, Entladekurve, und „Marstek B2500“ mit Geladen pro Tag, Entladen pro Tag, Ladekurve (Module) usw.) soll direkt im Reiter Energie der Dashboard-Karte stehen, unter „Erzeugung und Verbrauch“. Die Karte lädt dafür eine Datei und zeigt die darin stehenden Home-Assistant-Karten selbst an (ab Version 2.48.0).
1. Lies die Konfiguration genau dieser Ansicht aus (Dashboard, Ansicht, Karten mit ihren Einstellungen). Übernimm jede Karte so, wie sie dort ist (Typ, Entitäten, Zeiträume, Namen), ohne etwas wegzulassen oder umzubauen.
2. Schreibe sie als JSON nach `/config/www/speicher-karten.json` (in Home Assistant erreichbar unter `/local/speicher-karten.json`) in genau diesem Aufbau, eine Spalte pro Abschnitt in der gleichen Reihenfolge wie jetzt:
   `{"columns": [ {"title": "Übersicht", "cards": [ <Karte>, <Karte> ]}, {"title": "Anker Solix", "cards": [ ... ]}, {"title": "Marstek B2500", "cards": [ ... ]} ]}`
   Jede `<Karte>` ist die unveränderte Karten-Konfiguration als JSON (das, was in YAML unter `type: ...` steht). Enthält die Ansicht Stapel (`vertical-stack`, `grid`), lass sie als eine Karte stehen oder löse sie in ihre Karten auf.
3. Sicherung: Lege vorher eine Kopie der Dashboard-Konfiguration an und nenne mir den Ort. Die bisherige Ansicht (der Extra-Reiter neben Energie) bleibt **zunächst unverändert stehen**; Christof sagt dir später, wann sie weg darf.
4. Keine Passwörter, Schlüssel oder Adressen in die Datei. Prüfe, dass `https://…/local/speicher-karten.json` aus Home Assistant heraus erreichbar ist (HTTP 200).
5. Sage mir in zwei Sätzen, was du geschrieben hast und wie viele Karten pro Spalte.

## A18 · 2026-11-13 · Marstek B2500: Warum entlädt er, und was lässt sich einstellen? · Status: erledigt

Christof sieht in der Karte beim Marstek „532 W, entlädt 266 W, Akku 41 %“. Er will wissen, warum der Marstek entlädt, obwohl er nur zu 41 % voll ist, und er will umschalten können, ob die Marstek-Speicher erst voll laden und dann entladen, oder laden und entladen gleichzeitig. Nur lesen und herausfinden, nichts ändern.
1. Liste alle Entitäten des Marstek (Name, entity_id, aktueller Wert, Einheit, ob Schalter/Auswahl/Zahl). Nenne die Integration, über die er in Home Assistant läuft (zum Beispiel MQTT/Hame, HACS, Cloud).
2. Welche davon steuert, wann der Marstek entlädt? Suche nach Ausgangsleistung/Ausgabemodus (Output), „Entladen bei Sonne“, Ladegrenze, Entladegrenze/Mindest-SoC, Zeitplänen (Zeitschaltungen im Marstek), Betriebsmodus (zum Beispiel Eigenverbrauch/Netz-Nulleinspeisung) und Priorität (Batterie zuerst laden oder gleichzeitig). Gibt es etwas, womit man „erst volladen, dann entladen“ einstellen kann? Sage mir genau, welche Entität das ist und welche Werte sie hat.
3. Prüfe, ob eine Home-Assistant-Automation (zum Beispiel unsere Anker-Schutzregeln) den Marstek schaltet, oder ob die Entladung die Eigenlogik des Geräts ist (der B2500 reicht Solarleistung durch und ergänzt aus dem Akku, um die eingestellte Ausgangsleistung zu erreichen). Sage mir, was zutrifft.
4. Gib mir in deiner Antwort die Liste und das Ergebnis aus, damit Christof es hier einfügen kann.

## A17 · 2026-11-13 · Trockner und Waschmaschine: alle Entitäten mit Werten melden · Status: erledigt

Auf der Haushalt-Seite der Karte zeigen Trockner und Waschmaschine kaum Werte (Waschmaschine nur „Bereit“, Trockner „towels · Läuft“ und rechts eine „0“). Ich brauche die genauen Entitäten und aktuellen Werte, um die Kachel richtig zu verdrahten. Ändere nichts, nur lesen und melden.
1. Liste für **Trockner** (Bereich Waschküche, ConnectLife oder Home Connect) und **Waschmaschine** (Home Connect) jede Entität, die zum jeweiligen Gerät gehört, in dieser Form, eine pro Zeile: `entity_id | Name | aktueller Zustand | Einheit | device_class`. Auch deaktivierte oder ausgeblendete nennen und kennzeichnen.
2. Sage mir, welche Integration (ConnectLife, Home Connect, beides?) den Trockner liefert, und ob es dort zwei Geräte „Trockner“ gibt (zum Beispiel doppelte Einträge).
3. Nenne mir, welche Entität den Betriebsstatus des Trockners trägt (Zustand `run`, `ready`, `finished` oder ähnlich), welche die Restzeit, und welche das gewählte Programm.
4. Gib mir die Liste direkt in deiner Antwort aus, damit Christof sie hier einfügen kann.

## A16 · 2026-11-10 · Meldung „Sensoren werden abgerufen“ auf Handy und Uhr abstellen · Status: erledigt

Christof bekam gegen 07:00 auf dem Handy und der Uhr eine Meldung „Sensoren werden abgerufen“ und will sie nicht sehen. Die Dashboard-Karte sendet so etwas nicht, es kommt aus Home Assistant selbst.
1. Finde die Quelle: Suche in allen Automationen, Skripten und Blueprints nach `notify.mobile_app_*` mit `message: command_update_sensors` oder `request_location_update` (auch neue Teile aus A14/A15 und der 5-Minuten-Prüfung), und prüfe das Protokoll um 07:00.
2. Wird die Meldung durch eine eigene Automation ausgelöst, ändere sie so, dass nichts angezeigt wird. Für `command_update_sensors` in der Android-App gibt es keine sichtbare Meldung, wenn die Berechtigung der App passt; ist sie sichtbar, prüfe die Einstellungen in der Companion-App (Benachrichtigungskanal „Sensor-Aktualisierung“ stumm schalten) und sage Christof genau, wo er klicken muss.
3. Meldungen, die er will (Haustür, Carportlicht, Alarm, Wallbox lädt nicht) bleiben unverändert.
4. Sage mir in zwei Sätzen, woher die Meldung kam und was du geändert hast.

## A15 · 2026-11-10 · Auto morgens zuverlässig zum Laden bringen (sleep_mode) · Status: offen

Die Zeitschaltung `zuhause_wallbox_zeitschaltung` setzt um die Startzeit korrekt „Laden mit Vorgabe“ (setpoint_charging), aber der Polestar bleibt im Zustand sleep_mode und lädt nicht, bis man am Drehschalter der Wallbox von Hand auf Schnellladen dreht (das weckt das Auto). Christof will, dass die Zeitschaltung das künftig selbst schafft.
1. Finde heraus, was beim Drehen auf Schnellladen anders ist als bei unserer Regel (zum Beispiel Statuswechsel der Wallbox, Ladefreigabe, kurzes Trennen/Neustarten des Ladesignals). Schau dazu im Protokoll von heute 06:57 nach, welche Entitäten sich geändert haben.
2. Prüfe, ob es in Home Assistant etwas gibt, das den Polestar weckt (Polestar-Integration: Taste, Schalter oder Dienst zum Aufwecken, Klimatisierung kurz starten, Ladeanforderung). Nenne mir, was es gibt.
3. Baue in die Startabfolge der Zeitschaltung einen Wiederholversuch ein: Steht die Wallbox zwei Minuten nach dem Start noch auf sleep_mode (statt active_mode/charging), dann Ladefreigabe der Wallbox (manuelle Ladefreigabe, falls vorhanden, sonst Modus kurz auf Stopp oder PV und zurück auf Laden mit Vorgabe) für etwa 10 Sekunden aus- und wieder einschalten. Bis zu drei Versuche im Abstand von zwei Minuten. Nutze zusätzlich eine Aufwecken-Möglichkeit aus Schritt 2, falls es sie gibt.
4. Meldung an beide Handys (wie bei der 5-Minuten-Prüfung), wenn es nach den Versuchen nicht lädt, und kurze Meldung, wenn es erst beim zweiten oder dritten Versuch geklappt hat.
5. Teste, wenn möglich, mit dem angesteckten Auto (zum Beispiel jetzt Ladung beenden und die Abfolge auslösen) und sage mir das Ergebnis. Die Dashboard-Karte nicht ändern, und die 5-Minuten-Prüfung nicht entfernen.
6. Schreibe die Änderung in /config/wo-ist-was-programmiert.md und nenne mir in drei Sätzen, ob ich etwas tun muss (zum Beispiel im Polestar die eigene Ladeplanung für diese Zeit anpassen).

## A14 · 2026-11-10 · Warum hat die Zeitschaltung um 06:00 nicht geladen? · Status: erledigt

Christof hat die Zeitschaltung fürs Laden (Startzeit 06:00) benutzt, aber die Wallbox hat um 06:00 nicht geladen; das Auto zeigte „lädt nicht“ (Zeitplan im Auto ist aus). Er hat dann von Hand umgeschaltet. Wallbox und Home Assistant sind erreichbar, es geht nur um die Regel.
1. Prüfe die Automation `zuhause_wallbox_zeitschaltung`: gibt es sie, ist sie an, und was zeigt die Ablaufverfolgung/das Protokoll für heute 06:00 (lief sie, welcher Zweig, welche Bedingung hat sie gestoppt)?
2. Prüfe die Helfer: `input_boolean.zuhause_wallbox_zeit_aktiv` (an?), `input_datetime.zuhause_wallbox_zeit_von` (stand wirklich 06:00?), `input_text.zuhause_wallbox_zeit_tage` (heute Dienstag = 1, ist die 1 enthalten?) und `input_boolean.zuhause_wallbox_zeit_ende_aktiv`.
3. Die Regel startet nur, wenn das Auto als angesteckt erkannt wird (Status Ladevorgang). Prüfe, welchen Text dieser Sensor im angesteckten Zustand hat und ob die Bedingung der Automation das als „verbunden“ erkennt (Bedingung `verb`).
4. Prüfe, ob die Regel die Wallbox wirklich auf „Laden mit Vorgabe“ gestellt hat und ob danach etwas anderes (zum Beispiel `zuhause_wallbox_netzanteil` oder `zuhause_wallbox_pv_nach_abstecken`) sie sofort zurückgestellt hat.
5. Behebe, was in Home Assistant liegt (die Automation darfst du anpassen), und sage mir in drei Sätzen die Ursache. Liegt der Fehler im Karten-Code, beschreibe ihn genau, ändere die Karte nicht.

## A13 · 2026-11-10 · Zeitschaltung hat nicht geladen, „Sofort“ geht nicht, Zugriff über die IP geht nicht · Status: abgebrochen

Christof meldet am Morgen: Die Zeitschaltung fürs Laden (Start 06:00) hat nicht geladen, „Sofort laden“ geht auch nicht, und Home Assistant ist über die IP-Adresse nicht erreichbar. Nachtrag: Mit „IP“ meint Christof die Adresse der Wallbox (SMA EV Charger), nicht die des Pi: Die Wallbox ist über ihre IP nicht erreichbar. Wahrscheinlichste Ursache ist deshalb, dass die Wallbox nicht im Netzwerk war (Strom, WLAN/Kabel, neue IP von der Fritz!Box). Prüfe als Erstes, ob die SMA-Integration die Wallbox erreicht (Entitäten „nicht verfügbar“?), welche IP sie hat und ob die Fritz!Box sie noch als verbunden listet, und ob die Integration auf die alte IP zeigt. Sag Christof, wenn er vor Ort etwas tun muss (Wallbox spannungsfrei machen, Kabel prüfen). Nachtrag 2: Auch die Reolink-Kamera (Haustür) ist nicht erreichbar. Suche eine gemeinsame Ursache von Wallbox und Reolink: gleiches Netzsegment oder WLAN-Zugangspunkt/Repeater/Switch, die Fritz!Box (Geräteliste: welche Geräte sind offline, gibt es Gast- oder Mesh-Probleme), neue IP-Adressen (DHCP), und ob Home Assistant selbst die Geräte noch anpingen kann (zum Beispiel `ping` aus dem Terminal) und die Integrationen auf die richtigen Adressen zeigen. Sage mir, welche Geräte außer diesen beiden noch offline sind, und ob ich etwas vor Ort tun muss (Router, Repeater oder Zugangspunkt neu starten). Vermutlich hängt alles zusammen (Home Assistant war oder ist nicht erreichbar oder neu gestartet).
1. Prüfe zuerst, ob Home Assistant gesund ist: Uptime und letzter Neustart (Protokoll, `ha core info`, `ha host info`), Fehlermeldungen in der Nacht, Netzwerk (hat der Pi noch dieselbe IP und ist er per Kabel/WLAN verbunden), freier Speicher, Temperatur. Gab es ein Update oder einen Absturz? Sage mir die Uhrzeit des letzten Neustarts und die Ursache.
2. Prüfe die Automation `zuhause_wallbox_zeitschaltung`: existiert sie und ist sie an, wann lief sie zuletzt (Protokoll/Ablaufverfolgung), und was ist um 06:00 passiert? Prüfe die Helfer `input_boolean.zuhause_wallbox_zeit_aktiv`, `input_datetime.zuhause_wallbox_zeit_von`/`_bis`, `input_text.zuhause_wallbox_zeit_tage` (Wochentag 0 = Montag) und ob das Auto angesteckt war.
3. Prüfe, warum „Sofort“ nicht geht: Betriebsart-Auswahl der Wallbox, Ladeleistung, Drehschalter an der Wallbox (steht er auf Schnellladen, sperrt er die Umschaltung), Verbindung der Wallbox zu Home Assistant (SMA-Integration erreichbar?).
4. Behebe, was du von Home Assistant aus beheben kannst. Ändere nichts an der Dashboard-Karte.
5. Sage mir am Ende in drei Sätzen die Ursache und ob ich etwas tun muss. Ist der Pi selbst nicht erreichbar, sage mir genau, was ich vor Ort prüfen soll.

## A12 · 2026-11-09 · Wandtaster Wohnzimmer: Umschalten statt nur Einschalten · Status: erledigt

Die Automationen `wandtaster_wohnzimmer_klein` und `wandtaster_wohnzimmer_gross` (aus A11) schalten das Licht nur ein. Christof will es aus- und einschalten können.
1. Ändere beide Automationen so, dass ein kurzer Tastendruck das Licht umschaltet (`light.toggle` statt `light.turn_on`), an beiden Tastern (Esszimmer und Flur).
2. Teste es für beide Lichter und beide Taster: Taste drücken, Licht geht an, Taste nochmal drücken, Licht geht aus.
3. Schalten Hue/Homematic dabei doppelt (Taste löst zwei Mal aus, Licht geht sofort wieder an)? Dann entprelle es (zum Beispiel Modus `single` mit kurzer Wartezeit) und sage mir, was du getan hast.
4. Aktualisiere den Eintrag in /config/wo-ist-was-programmiert.md.

## A11 · 2026-11-09 · Wandtaster: Wohnzimmer-Lichter einschalten · Status: erledigt

Christof hat einen Homematic-Wandtaster mit sechs Tasten (zwei Spalten, drei Reihen, Beschriftung: Esszimmer, Flur, Carport, Carport gesperrt). Zwei Tasten sollen Lichter im Wohnzimmer einschalten:
- Taste Mitte links: Licht „kleines Wohnzimmer“ einschalten.
- Taste unten links: Licht „großes Wohnzimmer“ einschalten.
1. Finde den Taster in Home Assistant (Homematic-Integration, Ereignis- oder Event-Entitäten der Tastenkanäle). Finde heraus, welcher Kanal „Mitte links“ und welcher „unten links“ ist (nummeriert meist zeilenweise von oben links; prüfe es, indem du Christof eine Taste drücken lässt und im Protokoll nachsiehst, welcher Kanal kommt).
2. Finde die passenden Lichter (kleines und großes Wohnzimmer, vermutlich Hue). Passen die Namen nicht eindeutig, frage Christof.
3. Lege pro Taste eine Home-Assistant-Automation an (Kurzer Tastendruck schaltet das Licht ein). Soll ein Druck bei eingeschaltetem Licht ausschalten (umschalten), sage es Christof als Vorschlag, ändere es aber nur, wenn er es will.
4. Prüfe im Homematic-Programm der Zentrale (CCU), ob diese Tasten dort schon etwas auslösen. Wenn ja, sage mir, was; ändere es nicht ohne meine Antwort.
5. Trage die Automationen in /config/wo-ist-was-programmiert.md ein.

## A9 · 2026-11-07 · Flurlicht geht nach dem Ausschalten nicht sofort wieder an · Status: offen

Wenn Christof im Flur unten hoch und runter läuft und das Licht gerade aus ist, geht es bei der nächsten Bewegung nicht sofort wieder an. Er will wissen, wie viel Zeit zwischen Ausschalten und dem nächsten Einschalten vergeht, und sie möglichst klein haben (am liebsten sofort).
1. Finde die Ursache(n) und sage mir pro Ursache, wie viele Sekunden sie kostet:
   - Der Shelly BLU Motion meldet nach einer Bewegung eine gewisse Zeit keine neue (Ruhezeit oder „Blind time“ des Melders). Sieh nach, was an dem Gerät eingestellt ist und ob sich das von Home Assistant aus oder nur in der Shelly-App ändern lässt. Falls nur in der App, sage mir genau, wo ich es einstelle.
   - Die Automation: Modus (`single`, `restart`, …), eine Wartezeit am Ende (zum Beispiel der Nachlauf, der noch läuft, während das Licht schon aus ist), und ob sie auf den Wechsel „aus → an“ des Melders wartet, den es erst nach der Ruhezeit wieder gibt.
2. Behebe, was du von Home Assistant aus beheben kannst. Zum Beispiel: Modus `restart`, damit eine neue Bewegung den Nachlauf neu startet und das Licht sofort wieder an ist.
3. Teste und nenne mir die Zeit, die es jetzt zwischen Aus und erneutem Einschalten dauert.

## A8 · 2026-11-07 · WiZ-Lampen Flur unten: Helligkeit beim Einschalten · Status: offen

Die beiden WiZ-Lampen im Flur unten merken sich die Helligkeit aus der WiZ-App nicht, wenn Home Assistant sie schaltet (sie gehen mit der letzten oder voller Helligkeit an). Gewünscht sind 35 % als Standard.
1. Die Bewegungs-Automation Flur unten setzt beim Einschalten der WiZ-Lampen die Helligkeit auf den Wert des Helfers `input_number.bewegung_flur_unten_helligkeit` (1 bis 100 %, `brightness_pct` im Dienstaufruf `light.turn_on`). Setze den Helfer auf 35.
2. Das gilt nur für das Einschalten durch Bewegung. Schaltet Christof die Lampen von Hand ein, ändert die Automation die Helligkeit nicht.
3. Die Shelly-Steckdose hat keine Helligkeit, dort ändert sich nichts.
Hängt es an A6, mache es zusammen mit A6.

## A7 · 2026-11-07 · Nachlaufzeit in Sekunden · Status: offen

Die Nachlaufzeit des Bewegungslichts Flur unten soll in Sekunden einstellbar sein, 0 bis 120.
1. Ändere den Helfer `input_number.bewegung_flur_unten_nachlauf`: Minimum 0, Maximum 120, Schritt 5, Einheit `s`. Setze den aktuellen Wert auf 60, falls er sonst etwa 1 Minute entspricht.
2. Passe die Bewegungs-Automation Flur unten so an, dass sie den Wert als Sekunden nutzt. Rechne nirgends mehr mit Minuten.
3. Gibt es weitere Helfer `bewegung_*_nachlauf` in anderen Räumen, nenne sie mir und ändere sie nicht ohne meine Antwort.
Teste kurz (Bewegung auslösen, Zeit abwarten).

## A6 · 2026-11-07 · Bewegungsmelder Flur unten steuert Steckdose und WiZ-Lampen · Status: offen

Der Shelly BLU Motion im Flur unten (`binary_sensor.flur_unten_bthome_sensor_62e6_bewegung`) soll die Shelly-Steckdose „Shelly LED Wandlampe Flur unten“ und die beiden WiZ-Lampen im Bereich „Flur unten“ schalten, in einer einzigen Home-Assistant-Automation. Die eigene Bewegungserkennung (SpaceSense) der WiZ-Lampen ist in der WiZ-App schon ausgeschaltet.
1. Bei Bewegung gehen Steckdose und beide WiZ-Lampen an, nach der Nachlaufzeit wieder aus. Nutze die vorhandenen Helfer `bewegung_flur_unten_*` (Hauptschalter, Nachlaufzeit, nur im Dunkeln, Zeitfenster).
2. Schalte ich ein Licht von Hand ein, bleibt es an. Die Automation schaltet nur aus, was sie wegen Bewegung selbst eingeschaltet hat (Kontext der Einschaltung oder ein Merker `input_boolean`).
3. Der Hauptschalter schaltet die ganze Automatik aus (Aus = nichts ein, nichts aus).
4. Alte oder doppelte Regeln für dieses Licht nennst du mir, bevor du sie löschst.
Teste kurz (Bewegung, Handschaltung, Hauptschalter aus).

## A5 · 2026-11-07 · Dashboard-Seiten oben in der Leiste · Status: offen

Lege im bestehenden Dashboard (Karte `custom:zuhause-card`) vier Seiten (Views) an. Jede ohne Titel, nur mit Symbol, Vollbild-Layout (`panel: true`), mit genau einer Karte `custom:zuhause-card` und sonst nichts. Falls es schon welche aus früheren Aufträgen gibt, ändere sie nach dieser Liste. Platziere sie neben dem Haus- und dem Fernseher-Symbol.
1. Pfad `raeume`, Symbol `mdi:sofa`, in der Karte `page: raeume`
2. Pfad `kameras`, Symbol `mdi:cctv`, in der Karte `page: kameras`
3. Pfad `haushalt`, Symbol `mdi:washing-machine`, in der Karte `page: geraete`
4. Pfad `energie`, Symbol `mdi:lightning-bolt`, in der Karte `page: energie`
Eine Seite „saugroboter“ gibt es nicht mehr, der Roboter steckt in Seite 3. Übernimm alle anderen Einstellungen der bestehenden Karte unverändert, die vorhandenen Seiten (Haus, Fernseher) änderst du nicht.

## A4 · 2026-11-07 · Solar zuerst: Batterie oder Auto · Status: offen

Der Schalter `input_boolean.zuhause_solar_prioritaet_auto` (aus = Batterie zuerst, an = Auto zuerst) existiert, tut aber noch nichts. Baue die Regel als Automation und halte dich an die bestehende Wallbox-Regelung (Automation „Wallbox PV-Laden mit Netzanteil“ nicht ändern, ohne mir vorher zu sagen, was):
- Der Anker-Hausspeicher soll nachts voll sein, aber er darf nicht ans Auto abgeben, wenn der Schalter aus ist.
- Aus: Die Sonne lädt zuerst den Anker, nur der Rest geht ins Auto.
- An: Das Auto bekommt den Sonnenüberschuss zuerst, der Anker lädt mit dem Rest.
- Ist das Auto nicht angesteckt, lädt immer der Anker.
Prüfe, ob sich die Ladeleistung des Ankers dafür steuern lässt, und sage mir, falls nicht.

## A3 · 2026-11-07 · Speicher nicht entladen · Status: offen

Der Schalter `input_boolean.zuhause_anker_entladen_sperren` existiert, tut aber noch nichts. Solange er an ist, soll der Anker-Speicher nichts ans Haus abgeben und nur laden, genau wie bei der bestehenden Automation „Hausakku lädt das Auto nicht“ (Betriebsmodus benutzerdefiniert, Leistungssteuerung 0 W, danach zurück in den vorherigen Modus). Nutze dasselbe Verfahren und denselben Merker `input_text.zuhause_anker_modus_vorher`, damit sich beide Regeln nicht in die Quere kommen. Ist der Schalter aus und lädt das Auto nicht, läuft alles wie vorher.

## A2 · 2026-11-07 · Waschmaschine über Home Connect · Status: erledigt

Wartet, bis die Siemens-Waschmaschine da und in der Home-Connect-App angemeldet ist (nächste Woche). Dann: Binde sie über die eingebaute Home-Connect-Integration ein und schreibe mir eine Liste aller Einträge mit Name und aktuellem Wert. Das Home-Connect-Konto hat Christof schon.

## A10 · 2026-11-08 · Zweite Shelly-Steckdose am 3D-Drucker, nur zur Energiemessung · Status: erledigt

Umbenannt in „Strommessung 3D Drucker“, Bereich Büro. Einträge: `sensor.strommessung_3d_drucker_leistung`, `sensor.strommessung_3d_drucker_energie`, `sensor.drucker_energie_heute`, `sensor.drucker_energie_monat`, Schalter `switch.strommessung_3d_drucker` (ausgeblendet, nur messen).

## A1 · 2026-11-07 · Trockner über ConnectLife · Status: erledigt

Trockner ist eingebunden (45 Einträge im Bereich „Waschküche“).
