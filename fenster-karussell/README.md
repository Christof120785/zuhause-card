# Fenster-Karussell (AutoHotkey v2)

Fenster-Umschalter als Karussell plus Fenster-Anordnen für Windows.

- `Strg+Alt+Leertaste` – Karussell öffnen (Ansichten: Karussell, Stapel, Übersicht, Bühne)
- `Strg+Alt+A` – alle Fenster anordnen (Layouts: Auto, Spalten, Zeilen, Raster, Fokus, Mitte)
- `Strg+Alt+F` – aktives Fenster groß (Fokus)
- Fensterrand ziehen: deine Größe hat Vorrang, die anderen ordnen sich neu an
- Einstellungen: ⚙ im Karussell oder Rechtsklick aufs Tray-Symbol

Fenster überlappen beim Anordnen nicht und werden nie minimiert. Passen sie nicht
nebeneinander, werden sie übereinander gestapelt.

## Installation
1. AutoHotkey **v2** installieren (autohotkey.com).
2. `FensterKarussell.ahk` z. B. nach `Dokumente\FensterKarussell\` legen und doppelklicken.
3. Autostart: `Win+R` → `shell:startup` → Verknüpfung zur Datei dort ablegen.

## Selbsttest
`AutoHotkey64.exe Selbsttest.ahk anordnen` öffnet drei eigene Testfenster, prüft alle
Layouts auf Überlappung und schreibt `selbsttest.txt`.
