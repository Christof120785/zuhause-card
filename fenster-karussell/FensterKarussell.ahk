; ===================================================================
;  FensterKarussell.ahk  –  Fenster-Karussell für Windows (AutoHotkey v2)
;
;  Öffnen:   Strg+Alt+Leertaste  oder  Klick aufs Tray-Symbol
;  Maus:     Mausrad = drehen · Klick auf Seitenfenster = dorthin drehen
;            Klick auf Mitte = Fenster öffnen · Buttons unten
;  Tasten:   ←/→ drehen · Enter öffnen · Entf schließen · Tippen = filtern
;            Strg+M andere minimieren · Strg+D Duplikate schließen · Esc
;
;  EINSTELLUNGEN: ⚙-Button im Karussell oder Rechtsklick aufs Tray-Symbol
;  (Ansicht: Karussell / Stapel / Übersicht / Bühne, Layout, Abstand, …)
;
;  ANORDNEN (Kacheln) – Layouts: Auto · Spalten · Zeilen · Raster · Fokus · Mitte
;  Strg+Alt+A        alle offenen Fenster anordnen (Standard-Layout)
;  Strg+Alt+F        Fokus-Layout: aktives Fenster groß links, Rest rechts
;  Strg+Alt+←/→/↑/↓  aktives Fenster schmaler/breiter/niedriger/höher
;  Maus: Fensterrand ziehen  -> Nachbarfenster passen sich automatisch an
;        Fenster an der Titelleiste auf ein anderes ziehen -> Plätze tauschen
;        Fenster auf einen Bildschirm ohne Raster ziehen -> aus Raster lösen
;  Fenster schließen -> die anderen füllen die Lücke automatisch
;
;  Version 6 · Fenster überlappen nie und werden nie minimiert;
;  deine gezogene Größe hat Vorrang; neues Einstellungsfenster
; ===================================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")   ; exakte Pixel auf allen Monitoren

global G := 0, BD := 0, SearchBox := 0, TitleText := 0, SubText := 0
global Wins := [], Shown := []
global Pos := 0.0, Target := 0, AnimFrom := 0.0, AnimT0 := 0
global ThumbMap := Map(), IconPool := [], CardRects := []
global Buttons := Map(), HoverBtn := 0
global GW := 1500, GH := 570, S := 1.0, CY := 240

; Farben (dunkles, modernes Design)
global C_BG := "1C1C1E", C_PILL := "2C2C2E", C_PILL_H := "3A3A3C"
global C_ACC := "0A84FF", C_ACC_H := "409CFF"
global FrameCtl := [], SG := 0

; Einstellungen (werden in FensterKarussell.ini neben dem Skript gespeichert)
global IniFile := A_ScriptDir "\FensterKarussell.ini"
global Cfg := LoadCfg()
global STYLES := ["karussell", "stapel", "uebersicht", "buehne"]
global STYLE_NAMES := ["Karussell", "Stapel (3D-Look)", "Übersicht (Raster)", "Bühne (Seitenleiste)"]
global LAYOUT_NAMES := ["Auto", "Spalten", "Zeilen", "Raster", "Fokus", "Mitte"]
global LAYOUT_ICONS := ["▦", "▥", "▤", "▩", "◧", "◫"]
global STYLE_DESC := ["Mitte groß, Nachbarn links und rechts – dreht sich weich weiter"
    , "Fenster schräg hintereinander, vorne das gewählte"
    , "Alle Fenster gleichzeitig als Kacheln"
    , "Ein Fenster groß, die anderen in einer Leiste links"]
global SGS := 0, SGC := 0, SGWB := 0

; ---------- Tray-Symbol: ein Klick öffnet das Karussell ----------
A_IconTip := "Fenster-Karussell (Strg+Alt+Leertaste)"
A_TrayMenu.Insert("1&", "Fenster-Karussell öffnen", (*) => ShowSwitcher())
A_TrayMenu.Insert("2&", "Fenster anordnen", (*) => ArrangeVisible(Cfg.layout))
A_TrayMenu.Insert("3&", "Einstellungen …", ShowSettings)
A_TrayMenu.Insert("4&", "Mit Windows starten", ToggleAutostart)
A_TrayMenu.Insert("5&")
global StartupLnk := A_Startup "\FensterKarussell.lnk"
if FileExist(StartupLnk)
    A_TrayMenu.Check("Mit Windows starten")
if IniRead(IniFile, "Allgemein", "Eingerichtet", 0) = 0 {      ; erster Start (z. B. bei Kollegen)
    IniWrite(1, IniFile, "Allgemein", "Eingerichtet")
    if !FileExist(StartupLnk)
        && MsgBox("Das Fenster-Karussell läuft jetzt (grünes H unten rechts).`n`n"
            . "Strg+Alt+Leertaste  öffnet das Karussell`nStrg+Alt+A  ordnet alle Fenster an`n`n"
            . "Soll es automatisch mit Windows starten?", "Fenster-Karussell", "YesNo Iconi") = "Yes"
        ToggleAutostart()
}
A_TrayMenu.Default := "Fenster-Karussell öffnen"
A_TrayMenu.ClickCount := 1

^!Space::ShowSwitcher()
^!a::ArrangeVisible(Cfg.layout)
^!f::ArrangeFocus(WinExist("A"))
^!Left::GrowActive("x", -0.05)
^!Right::GrowActive("x", 0.05)
^!Up::GrowActive("y", -0.05)
^!Down::GrowActive("y", 0.05)

#HotIf SwitcherActive()
Left::Move(-1)
Up::Move(-1)
+Tab::Move(-1)
Right::Move(1)
Down::Move(1)
Tab::Move(1)
Enter::ActivateSel()
Delete::CloseSel()
^m::MinimizeOthers()
^d::CloseDuplicates()
Esc::HideSwitcher()
#HotIf

; Autostart-Verknüpfung an/aus (Tray-Menü). Läuft das Skript als umbenannte
; FensterKarussell.exe, findet AutoHotkey die gleichnamige .ahk von selbst.
ToggleAutostart(*) {
    if FileExist(StartupLnk) {
        FileDelete(StartupLnk)
        A_TrayMenu.Uncheck("Mit Windows starten")
        return
    }
    same := A_ScriptFullPath = RegExReplace(A_AhkPath, "i)\.exe$", ".ahk")
    FileCreateShortcut(A_AhkPath, StartupLnk, A_ScriptDir, same ? "" : '"' A_ScriptFullPath '"', "Fenster-Karussell")
    A_TrayMenu.Check("Mit Windows starten")
}

SwitcherActive() {
    return IsObject(G) && WinActive("ahk_id " G.Hwnd)
}

Fs(pt) => Max(8, Round(pt * S))
Px(v) => Round(v * S)

; ===================================================================
;  Oberfläche
; ===================================================================
ShowSwitcher() {
    global G, BD, SearchBox, Wins, Canvas, CanvasTop, BtnRects, HoverIdx, SearchRect
    global GW, GH, S, CY, Pos, AnimFrom, AnimT0
    if IsObject(G) {                     ; schon offen -> weiterdrehen
        Move(1)
        return
    }
    Wins := CollectWindows()
    GdipInit()

    ; Größe passend zum Bildschirm unter der Maus
    MonitorGetWorkArea(MonitorOfMouse(), &ml, &mt, &mr, &mb)
    GW := Min(Max(1500, Round((mr - ml) * 0.68)), 2300, mr - ml - 60)   ; auf großen Monitoren größer
    S := GW / 1500
    GH := Px(600)
    CY := Px(250)

    ; abgedunkelter Hintergrund über allen Bildschirmen
    BD := Gui("-Caption +ToolWindow +AlwaysOnTop -DPIScale +E0x80000 +E0x20", "FensterKarussell-Hintergrund")
    BD.BackColor := "000000"
    DllCall("SetLayeredWindowAttributes", "ptr", BD.Hwnd, "uint", 0, "uchar", 1, "uint", 2)
    BD.Show("x" SysGet(76) " y" SysGet(77) " w" SysGet(78) " h" SysGet(79) " NoActivate")

    ; Panel
    G := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +Owner" BD.Hwnd, "FensterKarussell")
    G.BackColor := C_BG
    G.MarginX := 0, G.MarginY := 0

    ; Zeichenfläche: Karten, Suchfeld-Pille, Titel und Buttons werden mit GDI+ weich gezeichnet
    CanvasTop := 0
    Canvas := G.AddPicture("x0 y0 w" GW " h" GH " 0xE +0x4000000")

    ; Suchfeld: randloses Eingabefeld in einer gezeichneten Pille mit Lupe
    sw := Px(560), sh := Px(46)
    SearchRect := {l: (GW - sw) / 2, t: Px(22), w: sw, h: sh}
    G.SetFont("s" Fs(12) " cWhite", "Segoe UI")
    SearchBox := G.AddEdit("x" Round(SearchRect.l + Px(50)) " y0 w" (sw - Px(72)) " r1 -E0x200 Background" C_PILL)
    SearchBox.GetPos(, , , &eh)
    SearchBox.Move(, Round(SearchRect.t + (sh - eh) / 2))
    SearchBox.OnEvent("Change", (*) => Fill(false))
    SendMessage(0x1501, 1, StrPtr("Fenster suchen …"), SearchBox)         ; Platzhalter
    DllCall("SetWindowPos", "ptr", SearchBox.Hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)  ; über die Zeichenfläche
    SceneInit(GW, GH - CanvasTop)

    ; Funktions-Buttons (Pillen); Layout-Buttons blau mit gezeichnetem Layout-Symbol
    btns := [
        {txt: "", ico: "prev", w: 52, fn: (*) => Move(-1)},
        {txt: "Öffnen", w: 104, fn: (*) => ActivateSel()},
        {txt: "Schließen", w: 112, fn: (*) => CloseSel()},
        {txt: "Andere minimieren", w: 168, fn: (*) => MinimizeOthers()},
        {txt: "Duplikate weg", w: 138, fn: (*) => CloseDuplicates()},
        {txt: "Alle minimieren", w: 148, fn: (*) => MinimizeAll()}]
    for i, name in LAYOUT_NAMES
        if InStr("," Cfg.buttons ",", "," name ",")
            btns.Push({txt: name, lay: name, w: 116, fn: ArrangeFromSwitcher.Bind(name), acc: 1})
    btns.Push({txt: "", ico: "gear", w: 52, fn: ShowSettings})
    btns.Push({txt: "", ico: "next", w: 52, fn: (*) => Move(1)})
    total := -10
    for b in btns
        total += b.w + 10
    sc := Min(1, (GW - Px(40)) / Px(total))          ; passt nicht? Buttons etwas schmaler
    bx := (GW - Px(total) * sc) / 2, by := GH - CanvasTop - Px(64), bh := Px(42)
    BtnRects := [], HoverIdx := 0
    for b in btns {
        bw := Px(b.w) * sc
        b.l := bx, b.t := by, b.r := bx + bw, b.b := by + bh
        BtnRects.Push(b)
        bx += Px(b.w + 10) * sc
    }

    G.Show("x" (ml + (mr - ml - GW) // 2) " y" (mt + (mb - mt - GH) // 2) " w" GW " h" GH)
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", G.Hwnd, "uint", 33, "int*", 2, "uint", 4)        ; runde Ecken (Win11)
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", G.Hwnd, "uint", 34, "uint*", 0x3A3A3A, "uint", 4) ; feiner Rand

    Fill(true)
    SearchBox.Focus()
    ; Einflug-Animation + Hintergrund sanft abdunkeln
    Pos := Target - 1.5, AnimFrom := Pos, AnimT0 := A_TickCount
    SetTimer(Animate, 10)
    if Cfg.dim
        for a in [50, 95, 135, 160] {
            DllCall("SetLayeredWindowAttributes", "ptr", BD.Hwnd, "uint", 0, "uchar", a, "uint", 2)
            Sleep 12
        }
}

RoundCtrl(ctrl, r) {
    ctrl.GetPos(, , &w, &h)
    rgn := DllCall("CreateRoundRectRgn", "int", 0, "int", 0, "int", w + 1, "int", h + 1, "int", r, "int", r, "ptr")
    DllCall("SetWindowRgn", "ptr", ctrl.Hwnd, "ptr", rgn, "int", 1)
}

HideSwitcher(*) {
    global G, BD, Canvas, BtnRects, HoverIdx
    SetTimer(Animate, 0)
    if IsObject(G) {
        ClearThumbs()
        try {
            old := SendMessage(0x172, 0, 0, Canvas)   ; Bild vom Steuerelement lösen
            if old
                DllCall("DeleteObject", "ptr", old)
        }
        SceneFree()
        g2 := G, b2 := BD
        G := 0, BD := 0, Canvas := 0
        BtnRects := [], HoverIdx := 0
        g2.Destroy()
        try b2.Destroy()
    }
}

; Klick daneben -> Karussell schließt sich
OnMessage(0x6, WM_ACTIVATE)
WM_ACTIVATE(wParam, lParam, msg, hwnd) {
    if IsObject(G) && hwnd = G.Hwnd && (wParam & 0xFFFF) = 0
        SetTimer(HideSwitcher, -1)
}

; Mausrad dreht das Karussell
OnMessage(0x20A, WM_MOUSEWHEEL)
WM_MOUSEWHEEL(wParam, lParam, msg, hwnd) {
    if !SwitcherActive()
        return
    delta := (wParam >> 16) & 0xFFFF
    Move(delta > 0x7FFF ? 1 : -1)
    return 0
}

; Klick: Button ausführen, Mitte = öffnen, Seitenkarte = dorthin drehen
OnMessage(0x201, WM_LBUTTONDOWN)
WM_LBUTTONDOWN(wParam, lParam, msg, hwnd) {
    if !IsObject(G) || hwnd != G.Hwnd
        return
    x := lParam & 0xFFFF, y := (lParam >> 16) & 0xFFFF
    if b := BtnAt(x, y) {
        SetTimer(b.fn, -1)
        return 0
    }
    best := 0
    for c in CardRects
        if x >= c.l && x <= c.r && y >= c.t && y <= c.b && (!best || Abs(c.k) < Abs(best.k))
            best := c
    if !best
        return
    if Abs(best.k) < 0.3
        ActivateSel()
    else
        Move(Round(best.k))
}

BtnAt(x, y) {
    y -= CanvasTop
    for b in BtnRects
        if x >= b.l && x <= b.r && y >= b.t && y <= b.b
            return b
    return 0
}

; Hover-Effekt für die Buttons
OnMessage(0x200, WM_MOUSEMOVE)
WM_MOUSEMOVE(wParam, lParam, msg, hwnd) {
    global HoverIdx
    if !IsObject(G) || hwnd != G.Hwnd
        return
    b := BtnAt(lParam & 0xFFFF, (lParam >> 16) & 0xFFFF)
    if b != HoverIdx {
        HoverIdx := b
        Paint()
    }
}

SetBg(b, color) {
    try {
        b.ctrl.Opt("Background" color)
        b.ctrl.Redraw()
    }
}

; ===================================================================
;  Fenster einsammeln (wie Alt+Tab), nach Programm gruppiert
; ===================================================================
CollectWindows() {
    groups := Map(), order := [], z := 0
    for hwnd in WinGetList() {
        try {
            if !IsAltTabWindow(hwnd)
                continue
            z++
            exe := WinGetProcessName(hwnd)
            path := ""
            try path := WinGetProcessPath(hwnd)
            w := {hwnd: hwnd, title: WinGetTitle(hwnd), exe: exe, path: path
                , min: WinGetMinMax(hwnd) = -1, count: 0, z: z}
            if !groups.Has(exe) {
                groups[exe] := []
                order.Push(exe)
            }
            groups[exe].Push(w)
        }
    }
    result := []
    for exe in order
        for w in groups[exe] {
            w.count := groups[exe].Length
            result.Push(w)
        }
    return result
}

IsAltTabWindow(hwnd) {
    if !DllCall("IsWindowVisible", "ptr", hwnd)
        return false
    if WinGetTitle(hwnd) = ""
        return false
    ex := WinGetExStyle(hwnd)
    if ex & 0x80                                         ; Tool-Fenster
        return false
    if DllCall("GetWindow", "ptr", hwnd, "uint", 4, "ptr") && !(ex & 0x40000)
        return false                                     ; Dialog/Unterfenster
    cloaked := 0
    DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "uint", 14, "int*", &cloaked, "uint", 4)
    if cloaked                                           ; unsichtbare UWP-Geister
        return false
    if WinGetClass(hwnd) ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd)$"
        return false
    return true
}


; ===================================================================
;  Karussell-Darstellung + Animation
; ===================================================================
Fill(initial) {
    global Shown, Target, Pos
    q := StrLower(Trim(SearchBox.Value))
    Shown := []
    for w in Wins
        if q = "" || InStr(StrLower(w.title " " w.exe), q)
            Shown.Push(w)
    Target := 0
    if initial                           ; wie Alt+Tab: das vorherige Fenster
        for i, w in Shown
            if w.z = 2
                Target := i - 1
    Pos := Target
    Render()
    UpdateText()
}

CurIdx() {
    n := Shown.Length
    return n ? Mod(Mod(Target, n) + n, n) + 1 : 0
}

Selected() {
    i := CurIdx()
    return i ? Shown[i] : 0
}

UpdateText() {
    global TitleStr, InfoStr
    w := Selected()
    if !w {
        TitleStr := "Keine passenden Fenster", InfoStr := ""
    } else {
        TitleStr := w.title
        InfoStr := w.exe "   ·   " CurIdx() " / " Shown.Length
            . (w.count > 1 ? "   ·   " w.count "× offen" : "") (w.min ? "   ·   minimiert" : "")
    }
    Paint()
}

Move(step) {
    global Target, AnimFrom, AnimT0
    if !IsObject(G) || !Shown.Length
        return
    AnimFrom := Pos
    Target += step
    AnimT0 := A_TickCount
    SetTimer(Animate, 10)
    UpdateText()
}

Animate() {
    global Pos
    if !IsObject(G) {
        SetTimer(Animate, 0)
        return
    }
    t := Min((A_TickCount - AnimT0) / (Cfg.anim ? 300 : 1), 1)
    e := 1 - (1 - t) ** 3                ; weiches Abbremsen
    Pos := AnimFrom + (Target - AnimFrom) * e
    if t >= 1 {
        Pos := Target
        SetTimer(Animate, 0)
    }
    Render()
}

; Jede Karte bekommt aus ihrem Abstand k zur Auswahl Größe, Lage und Deckkraft
Render() {
    global CardRects
    n := Shown.Length
    CardRects := []
    vis := []
    chrome := Cfg.style != "stapel"      ; Stapel: Karten liegen übereinander -> ohne Kopfzeile
    loop n {
        i := A_Index
        k := Mod(Mod(i - 1 - Pos, n) + n, n)
        if Cfg.style = "stapel" {
            if k > n - 1
                k -= n
        } else if k > n / 2
            k -= n
        if !(gm := Geo(k, i, n))
            continue
        wi := Shown[i]
        ; Karte genau so groß wie die Vorschau (+ Kopfzeile mit Symbol und Name)
        bw := gm.w, bh := gm.h
        hh := chrome ? Max(Px(16), bw * 0.075) : 0
        pad := chrome ? Max(Px(5), bw * 0.022) : 0
        sw := 16, sh := 10
        if !wi.min && ThumbMap.Has(wi.hwnd)
            sw := ThumbMap[wi.hwnd].sw, sh := ThumbMap[wi.hwnd].sh
        else if !wi.min {
            try {
                WinGetPos(, , &ww, &wh, wi.hwnd)
                if ww > 0 && wh > 0
                    sw := ww, sh := wh
            }
        }
        f := Min((bw - 2 * pad) / sw, (bh - hh - pad) / sh)
        dw := sw * f, dh := sh * f
        cw := dw + 2 * pad, ch := dh + hh + pad
        l := gm.cx - cw / 2, t := gm.cy - ch / 2
        c := {l: l, t: t, r: l + cw, b: t + ch, k: k, a: gm.z, w: wi, hh: hh, pad: pad
            , op: Round(Max(0, Min(255, gm.op)))}
        c.body := {l: l + pad, t: t + hh, r: l + pad + dw, b: t + hh + dh}
        CardRects.Push(c)
        vis.Push(c)
    }

    ; Vorschauen neu anmelden, wenn eine neue Karte dazukommt (hinten -> vorne)
    rebuild := false
    for c in vis
        if !c.w.min && !ThumbMap.Has(c.w.hwnd)
            rebuild := true
    if rebuild {
        ClearThumbs()
        sorted := vis.Clone()
        SortByA(sorted)
        for c in sorted
            if !c.w.min
                RegisterThumb(c.w.hwnd)
    }
    used := Map()
    for c in vis
        if !c.w.min && ThumbMap.Has(c.w.hwnd) {
            used[c.w.hwnd] := true
            PlaceThumb(ThumbMap[c.w.hwnd], c.body, c.op)
        }
    for h, t in ThumbMap.Clone()
        if !used.Has(h) {
            DllCall("dwmapi\DwmUnregisterThumbnail", "ptr", t.id)
            ThumbMap.Delete(h)
        }
    Paint()
}

; Geometrie der vier Ansichten. k = Abstand zur Auswahl (kann Kommazahl sein)
Geo(k, i, n) {
    a := Abs(k)
    switch Cfg.style {
    case "stapel":                       ; schräg nach hinten gestapelt
        if k < 0 {                       ; vorderste Karte fliegt nach links raus
            if k <= -1
                return 0
            t := -k, sc := 1 + 0.15 * t
            return {cx: GW * 0.40 - 260 * t * S, cy: CY + 10 * S + 40 * t * S
                , w: 460 * sc * S, h: 290 * sc * S, op: 255 * (1 - t), z: k}
        }
        if k > 4.5
            return 0
        sc := 1 - 0.12 * k
        return {cx: GW * 0.40 + 130 * k * S, cy: CY + 10 * S - 35 * k * S
            , w: 460 * sc * S, h: 290 * sc * S, op: (255 - 38 * k) * (k > 4 ? (4.5 - k) * 2 : 1), z: k}

    case "uebersicht":                   ; alle Fenster als Raster
        cols := Ceil(Sqrt(n * 1.7)), rows := Ceil(n / cols)
        aL := 40 * S, aR := GW - 40 * S, aT := 80 * S, aB := CY + 150 * S
        cw := (aR - aL) / cols, ch := (aB - aT) / rows
        r := (i - 1) // cols, c := Mod(i - 1, cols)
        hl := Max(0, 1 - a)
        sc := 0.84 + 0.08 * hl
        return {cx: aL + cw * (c + 0.5), cy: aT + ch * (r + 0.5), w: cw * sc, h: ch * sc
            , op: 165 + 90 * hl, z: a}

    case "buehne":                       ; großes Fenster + Leiste links
        if a > 3.5
            return 0
        t := Min(a, 1)
        sc := 1 - 0.72 * t
        bx := GW * 0.58 + (125 * S - GW * 0.58) * t
        by := CY + k * 62 * S * t
        op := (230 + 25 * (1 - t)) * (a > 3 ? (3.5 - a) * 2 : 1)
        return {cx: bx, cy: by, w: 500 * sc * S, h: 315 * sc * S, op: op, z: a}

    default:                             ; Karussell (Karten berühren sich nie)
        if a >= 2.9
            return 0
        sc := a <= 1 ? 1 - 0.42 * a : 0.58 - 0.2 * (a - 1)
        dx := a <= 1 ? 420 * a : 420 + 230 * (a - 1)
        op := a <= 1 ? 255 - 55 * a : Max(0, 200 - 110 * (a - 1))
        return {cx: GW / 2 + (k < 0 ? -dx : dx) * S, cy: CY, w: 460 * sc * S, h: 290 * sc * S, op: op, z: a}
    }
}

SortByA(arr) {                           ; weit entfernte Karten zuerst
    loop arr.Length - 1 {
        i := A_Index
        loop arr.Length - i
            if arr[A_Index].a < arr[A_Index + 1].a {
                tmp := arr[A_Index], arr[A_Index] := arr[A_Index + 1], arr[A_Index + 1] := tmp
            }
    }
}

RegisterThumb(hwnd) {
    id := 0
    if DllCall("dwmapi\DwmRegisterThumbnail", "ptr", G.Hwnd, "ptr", hwnd, "ptr*", &id) != 0
        return
    sz := Buffer(8, 0)
    DllCall("dwmapi\DwmQueryThumbnailSourceSize", "ptr", id, "ptr", sz)
    sw := NumGet(sz, 0, "int"), sh := NumGet(sz, 4, "int")
    if sw <= 0 || sh <= 0 {
        DllCall("dwmapi\DwmUnregisterThumbnail", "ptr", id)
        return
    }
    ThumbMap[hwnd] := {id: id, sw: sw, sh: sh}
}

PlaceThumb(t, rc, op) {
    bw := rc.r - rc.l, bh := rc.b - rc.t
    sc := Min(bw / t.sw, bh / t.sh)
    dw := Round(t.sw * sc), dh := Round(t.sh * sc)
    l := Round(rc.l + (bw - dw) / 2), tp := Round(rc.t + (bh - dh) / 2)
    p := Buffer(48, 0)                   ; DWM_THUMBNAIL_PROPERTIES
    NumPut("uint", 0x1 | 0x4 | 0x8, p, 0) ; Lage | Deckkraft | sichtbar
    NumPut("int", l, "int", tp, "int", l + dw, "int", tp + dh, p, 4)
    NumPut("uchar", op, p, 36)
    NumPut("int", 1, p, 40)
    DllCall("dwmapi\DwmUpdateThumbnailProperties", "ptr", t.id, "ptr", p)
}

; ===================================================================
;  Zeichnen mit GDI+ (weiche, runde Karten, Schatten, Buttons)
; ===================================================================
global GdipToken := 0, SceneBmp := 0, SceneGfx := 0, SceneW := 0, SceneH := 0
global FontCache := Map(), IconCache := Map(), TitleStr := "", InfoStr := ""
global Canvas := 0, CanvasTop := 0, BtnRects := [], HoverIdx := 0, SearchRect := 0

GdipInit() {
    global GdipToken
    if GdipToken
        return
    DllCall("LoadLibrary", "str", "gdiplus", "ptr")
    si := Buffer(24, 0)
    NumPut("uint", 1, si)
    tok := 0
    DllCall("gdiplus\GdiplusStartup", "ptr*", &tok, "ptr", si, "ptr", 0)
    GdipToken := tok
}

SceneInit(w, h) {
    global SceneBmp, SceneGfx, SceneW, SceneH
    SceneFree()
    SceneW := w, SceneH := h
    bmp := 0, gfx := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bmp, "ptr*", &gfx)
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gfx, "int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gfx, "int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", gfx, "int", 4)
    DllCall("gdiplus\GdipSetInterpolationMode", "ptr", gfx, "int", 7)
    SceneBmp := bmp, SceneGfx := gfx
}

SceneFree() {
    global SceneBmp, SceneGfx
    if SceneGfx
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", SceneGfx)
    if SceneBmp
        DllCall("gdiplus\GdipDisposeImage", "ptr", SceneBmp)
    SceneBmp := 0, SceneGfx := 0
}

; ARGB aus "RRGGBB" und Deckkraft 0..255
Argb(rgb, al := 255) => (Round(al) << 24) | Integer("0x" rgb)

RRectPath(x, y, w, h, r) {
    path := 0
    DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &path)
    r := Max(0.5, Min(r, w / 2, h / 2)), d := 2 * r
    DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", x, "float", y, "float", d, "float", d, "float", 180, "float", 90)
    DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", x + w - d, "float", y, "float", d, "float", d, "float", 270, "float", 90)
    DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", x + w - d, "float", y + h - d, "float", d, "float", d, "float", 0, "float", 90)
    DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", x, "float", y + h - d, "float", d, "float", d, "float", 90, "float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "ptr", path)
    return path
}

FillRR(x, y, w, h, r, argb) {
    if w <= 0 || h <= 0
        return
    br := 0
    DllCall("gdiplus\GdipCreateSolidFill", "uint", argb, "ptr*", &br)
    path := RRectPath(x, y, w, h, r)
    DllCall("gdiplus\GdipFillPath", "ptr", SceneGfx, "ptr", br, "ptr", path)
    DllCall("gdiplus\GdipDeletePath", "ptr", path)
    DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
}

StrokeRR(x, y, w, h, r, argb, width) {
    pen := 0
    DllCall("gdiplus\GdipCreatePen1", "uint", argb, "float", width, "int", 2, "ptr*", &pen)
    path := RRectPath(x, y, w, h, r)
    DllCall("gdiplus\GdipDrawPath", "ptr", SceneGfx, "ptr", pen, "ptr", path)
    DllCall("gdiplus\GdipDeletePath", "ptr", path)
    DllCall("gdiplus\GdipDeletePen", "ptr", pen)
}

Shadow(x, y, w, h, r, strength) {        ; weicher Schatten aus mehreren Schichten
    loop 6 {
        e := A_Index * Px(3)
        FillRR(x - e, y - e + Px(8), w + 2 * e, h + 2 * e, r + e, Argb("000000", strength * (7 - A_Index) / 21 * 0.5))
    }
}

GetFont(size, bold := false, face := "Segoe UI") {
    size := Max(7, Round(size))
    key := face "|" size "|" bold
    if FontCache.Has(key)
        return FontCache[key]
    fam := 0, fnt := 0
    if DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", face, "ptr", 0, "ptr*", &fam) != 0
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI", "ptr", 0, "ptr*", &fam)
    DllCall("gdiplus\GdipCreateFont", "ptr", fam, "float", size, "int", bold ? 1 : 0, "int", 2, "ptr*", &fnt)
    FontCache[key] := fnt
    return fnt
}

; Text in ein Rechteck; align 0 = links, 1 = Mitte
DrawText(txt, x, y, w, h, size, argb, bold := false, align := 1, face := "Segoe UI") {
    if txt = "" || w <= 4
        return
    fmt := 0, br := 0
    DllCall("gdiplus\GdipCreateStringFormat", "int", 0x1000, "int", 0, "ptr*", &fmt)
    DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", fmt, "int", align)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", fmt, "int", 1)
    DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", fmt, "int", 3)
    DllCall("gdiplus\GdipCreateSolidFill", "uint", argb, "ptr*", &br)
    rc := Buffer(16)
    NumPut("float", x, "float", y, "float", w, "float", h, rc)
    DllCall("gdiplus\GdipDrawString", "ptr", SceneGfx, "wstr", txt, "int", -1, "ptr", GetFont(size, bold, face), "ptr", rc, "ptr", fmt, "ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
    DllCall("gdiplus\GdipDeleteStringFormat", "ptr", fmt)
}

AppIcon(path, size) {
    bucket := size <= 16 ? 16 : size <= 24 ? 24 : size <= 32 ? 32 : size <= 48 ? 48 : size <= 64 ? 64 : 128
    key := path "|" bucket
    if IconCache.Has(key)
        return IconCache[key]
    h := 0, typ := 0
    try h := LoadPicture(path != "" ? path : "shell32.dll", "Icon1 w" bucket " h" bucket, &typ)
    if !h
        try h := LoadPicture("shell32.dll", "Icon3 w" bucket " h" bucket, &typ)
    IconCache[key] := h
    return h
}

DrawIcon(path, x, y, size) {
    if !(h := AppIcon(path, size))
        return
    hdc := 0
    DllCall("gdiplus\GdipGetDC", "ptr", SceneGfx, "ptr*", &hdc)
    DllCall("DrawIconEx", "ptr", hdc, "int", Round(x), "int", Round(y), "ptr", h, "int", Round(size), "int", Round(size), "uint", 0, "ptr", 0, "uint", 3)
    DllCall("gdiplus\GdipReleaseDC", "ptr", SceneGfx, "ptr", hdc)
}

; kleines Layout-Symbol aus Rechtecken (wie in den Einstellungen)
DrawLayoutIcon(name, x, y, w, h, argb) {
    static R := Map(
        "Auto",    [[0, 0, .47, 1], [.53, 0, 1, .46], [.53, .54, 1, 1]],
        "Spalten", [[0, 0, .22, 1], [.26, 0, .48, 1], [.52, 0, .74, 1], [.78, 0, 1, 1]],
        "Zeilen",  [[0, 0, 1, .3], [0, .35, 1, .65], [0, .7, 1, 1]],
        "Raster",  [[0, 0, .47, .46], [.53, 0, 1, .46], [0, .54, .47, 1], [.53, .54, 1, 1]],
        "Fokus",   [[0, 0, .6, 1], [.66, 0, 1, .3], [.66, .35, 1, .65], [.66, .7, 1, 1]],
        "Mitte",   [[0, 0, .2, .46], [0, .54, .2, 1], [.26, 0, .74, 1], [.8, 0, 1, .46], [.8, .54, 1, 1]])
    if !R.Has(name)
        return
    for q in R[name]
        FillRR(x + q[1] * w, y + q[2] * h, (q[3] - q[1]) * w, (q[4] - q[2]) * h, Px(1.5), argb)
}

; Die ganze Szene neu zeichnen und ins Fenster bringen
Paint() {
    if !IsObject(G) || !SceneGfx
        return
    gx := SceneGfx, oy := CanvasTop
    ; Hintergrund mit leichtem Verlauf
    DllCall("gdiplus\GdipGraphicsClear", "ptr", gx, "uint", Argb(C_BG))
    p1 := Buffer(8), p2 := Buffer(8), lb := 0
    NumPut("int", 0, "int", 0, p1), NumPut("int", 0, "int", SceneH, p2)
    DllCall("gdiplus\GdipCreateLineBrushI", "ptr", p1, "ptr", p2, "uint", Argb(C_BG), "uint", Argb("111113"), "int", 0, "ptr*", &lb)
    DllCall("gdiplus\GdipFillRectangleI", "ptr", gx, "ptr", lb, "int", 0, "int", 0, "int", SceneW, "int", SceneH)
    DllCall("gdiplus\GdipDeleteBrush", "ptr", lb)

    ; Suchfeld-Pille mit Lupe
    if IsObject(SearchRect) {
        q := SearchRect
        FillRR(q.l, q.t - oy, q.w, q.h, q.h / 2, Argb(C_PILL))
        StrokeRR(q.l + 0.5, q.t - oy + 0.5, q.w - 1, q.h - 1, q.h / 2, Argb("FFFFFF", 28), 1)
        DrawText(Chr(0xE721), q.l + Px(16), q.t - oy, Px(24), q.h, Px(16), Argb("8E8E93"), false, 1, "Segoe MDL2 Assets")
    }

    ; Karten von hinten nach vorne
    cards := CardRects.Clone()
    SortByA(cards)
    sel := 0
    for c in cards
        if !sel || Abs(c.k) < Abs(sel.k)
            sel := c
    rad := Px(14)
    for c in cards {
        l := c.l, t := c.t - oy, w := c.r - c.l, h := c.b - c.t
        o := c.op
        Shadow(l, t, w, h, rad, o * 0.9)
        FillRR(l, t, w, h, rad, Argb("2C2C2E", o))
        StrokeRR(l + 0.5, t + 0.5, w - 1, h - 1, rad, Argb("FFFFFF", o * 0.08), 1)
        if c.hh {                        ; Kopfzeile: Symbol + Programmname
            isz := c.hh * 0.58
            DrawIcon(c.w.path, l + c.pad + 2, t + (c.hh - isz) / 2, isz)
            DrawText(c.w.title, l + c.pad + isz + c.hh * 0.35, t, w - 2 * c.pad - isz - c.hh * 0.35, c.hh
                , c.hh * 0.42, Argb("F2F2F7", o), false, 0)
        }
        bod := c.body
        bl := bod.l, bt := bod.t - oy, bw2 := bod.r - bod.l, bh2 := bod.b - bod.t
        FillRR(bl, bt, bw2, bh2, Px(6), Argb("1C1C1E", o))
        if c.w.min || !ThumbMap.Has(c.w.hwnd) {   ; minimiert: großes Symbol statt Vorschau
            isz := Min(bw2, bh2) * 0.42
            DrawIcon(c.w.path, bl + (bw2 - isz) / 2, bt + (bh2 - isz) / 2 - isz * 0.12, isz)
            DrawText("minimiert", bl, bt + (bh2 + isz) / 2, bw2, isz * 0.4, Max(Px(9), isz * 0.17), Argb("8E8E93", o))
        }
    }
    ; Auswahl: leuchtender blauer Rahmen
    if sel && Abs(sel.k) < 0.5 {
        e := Px(5), l := sel.l - e, t := sel.t - oy - e, w := sel.r - sel.l + 2 * e, h := sel.b - sel.t + 2 * e
        StrokeRR(l - Px(3), t - Px(3), w + Px(6), h + Px(6), rad + e + Px(3), Argb(C_ACC, 50), Px(6))
        StrokeRR(l, t, w, h, rad + e, Argb(C_ACC), Px(3))
    }

    ; Titel und Info unter der Mitte
    ty := CY + Px(175) - oy
    DrawText(TitleStr, Px(80), ty, GW - Px(160), Px(38), Px(24), Argb("FFFFFF"), true)
    DrawText(InfoStr, Px(80), ty + Px(38), GW - Px(160), Px(26), Px(14), Argb("8E8E93"))

    ; Buttons
    for b in BtnRects {
        hov := HoverIdx = b
        col := b.HasOwnProp("acc") ? (hov ? C_ACC_H : C_ACC) : (hov ? "48484A" : C_PILL)
        bw := b.r - b.l, bh := b.b - b.t
        FillRR(b.l, b.t, bw, bh, bh / 2, Argb(col))
        StrokeRR(b.l + 0.5, b.t + 0.5, bw - 1, bh - 1, bh / 2, Argb("FFFFFF", 22), 1)
        if b.HasOwnProp("ico") {
            glyph := b.ico = "prev" ? Chr(0xE76B) : b.ico = "next" ? Chr(0xE76C) : Chr(0xE713)
            DrawText(glyph, b.l, b.t, bw, bh, Px(15), Argb("FFFFFF"), false, 1, "Segoe MDL2 Assets")
        } else if b.HasOwnProp("lay") {
            iw := Px(18), ih := Px(13), tw := bw - iw - Px(26)
            DrawLayoutIcon(b.lay, b.l + Px(14), b.t + (bh - ih) / 2, iw, ih, Argb("FFFFFF", 235))
            DrawText(b.txt, b.l + iw + Px(20), b.t, tw, bh, Px(14), Argb("FFFFFF"), true, 0)
        } else
            DrawText(b.txt, b.l, b.t, bw, bh, Px(14), Argb("FFFFFF"))
    }

    ; ins Fenster
    hbm := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", SceneBmp, "ptr*", &hbm, "uint", Argb(C_BG))
    old := SendMessage(0x172, 0, hbm, Canvas)      ; STM_SETIMAGE
    if old && old != hbm
        DllCall("DeleteObject", "ptr", old)
    cur := SendMessage(0x173, 0, 0, Canvas)        ; STM_GETIMAGE
    if cur != hbm
        DllCall("DeleteObject", "ptr", hbm)
}

ClearThumbs() {
    global ThumbMap
    for h, t in ThumbMap
        DllCall("dwmapi\DwmUnregisterThumbnail", "ptr", t.id)
    ThumbMap := Map()
}

; ===================================================================
;  Einstellungen
; ===================================================================
LoadCfg() {
    rd(sec, key, def) => IniRead(IniFile, sec, key, def)
    return {style: rd("Optik", "Stil", "karussell")
        , dim: rd("Optik", "Abdunkeln", 1) + 0
        , anim: rd("Optik", "Animation", 1) + 0
        , layout: rd("Anordnen", "Layout", "Auto")
        , gap: rd("Anordnen", "Abstand", 6) + 0
        , linked: rd("Anordnen", "Verbunden", 1) + 0
        , autofill: rd("Anordnen", "LueckenFuellen", 1) + 0
        , nooverlap: rd("Anordnen", "KeineUeberlappung", 1) + 0
        , buttons: rd("Anordnen", "Buttons", "Auto,Spalten,Raster,Fokus")}
}

SaveCfg() {
    global GAP
    IniWrite(Cfg.style, IniFile, "Optik", "Stil")
    IniWrite(Cfg.dim, IniFile, "Optik", "Abdunkeln")
    IniWrite(Cfg.anim, IniFile, "Optik", "Animation")
    IniWrite(Cfg.layout, IniFile, "Anordnen", "Layout")
    IniWrite(Cfg.gap, IniFile, "Anordnen", "Abstand")
    IniWrite(Cfg.linked, IniFile, "Anordnen", "Verbunden")
    IniWrite(Cfg.autofill, IniFile, "Anordnen", "LueckenFuellen")
    IniWrite(Cfg.nooverlap, IniFile, "Anordnen", "KeineUeberlappung")
    IniWrite(Cfg.buttons, IniFile, "Anordnen", "Buttons")
    GAP := Cfg.gap
}

IndexOf(arr, v) {
    for i, a in arr
        if a = v
            return i
    return 1
}

ShowSettings(*) {
    HideSwitcher()
    CloseSettings()
    try
        ShowSettingsHtml()
    catch {
        CloseSettings()
        ShowSettingsClassic()
    }
}

; Großes, modernes Einstellungsfenster (HTML im eingebauten Windows-Browser-Steuerelement)
ShowSettingsHtml() {
    global SG, SGWB
    try RegWrite(11001, "REG_DWORD", "HKCU\Software\Microsoft\Internet Explorer\Main\FeatureControl\FEATURE_BROWSER_EMULATION"
        , StrSplit(A_AhkPath, "\").Pop())
    D := A_ScreenDPI / 96
    MonitorGetWorkArea(MonitorOfMouse(), &ml, &mt, &mr, &mb)
    W := Min(Round(1000 * D), mr - ml - 40)
    H := Min(Round(940 * D), mb - mt - 40)
    file := A_Temp "\FensterKarussell-Einstellungen.html"
    try FileDelete(file)
    js := "{style:'" Cfg.style "',layout:'" Cfg.layout "',gap:" Cfg.gap ",dim:" Cfg.dim ",anim:" Cfg.anim
        . ",linked:" Cfg.linked ",autofill:" Cfg.autofill ",nooverlap:" Cfg.nooverlap
        . ",buttons:'" Cfg.buttons "',dpi:" Round(D, 3) "}"
    FileAppend(StrReplace(SettingsHtml(), "__CFG__", js), file, "UTF-8")
    SG := Gui("+AlwaysOnTop -MinimizeBox -DPIScale", "Fenster-Karussell – Einstellungen")
    SG.BackColor := "151517"
    SG.MarginX := 0, SG.MarginY := 0
    SG.OnEvent("Close", CloseSettings)
    SG.OnEvent("Escape", CloseSettings)
    SGWB := SG.Add("ActiveX", "x0 y0 w" W " h" H, "Shell.Explorer").Value
    SGWB.Silent := true
    ComObjConnect(SGWB, SettingsEvents)
    SGWB.Navigate(file)
    t0 := A_TickCount
    while SGWB.ReadyState != 4 && A_TickCount - t0 < 4000
        Sleep 20
    SG.Show("x" (ml + (mr - ml - W) // 2) " y" (mt + (mb - mt - H) // 2) " w" W " h" H)
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", SG.Hwnd, "uint", 20, "int*", 1, "uint", 4)   ; dunkle Titelleiste
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", SG.Hwnd, "uint", 33, "int*", 2, "uint", 4)   ; runde Ecken
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", SG.Hwnd, "uint", 35, "uint*", 0x171515, "uint", 4) ; Titelleiste in Fensterfarbe
}

CloseSettings(*) {
    global SG, SGWB
    if IsObject(SGWB)
        try ComObjConnect(SGWB)
    SGWB := 0
    if IsObject(SG) {
        s := SG, SG := 0
        try s.Destroy()
    }
}

; Die Seite meldet sich über ihren Titel: "AHK|Zähler|save|schlüssel=wert;…" oder "AHK|Zähler|close"
class SettingsEvents {
    static TitleChange(text, *) {
        if SubStr(text, 1, 4) != "AHK|"
            return
        parts := StrSplit(text, "|", , 4)
        if parts.Length >= 4 && parts[3] = "save"
            SetTimer(ApplySettings.Bind(parts[4]), -1)
        else
            SetTimer(CloseSettings, -1)
    }
}

ApplySettings(str) {
    for pair in StrSplit(str, ";") {
        kv := StrSplit(pair, "=", , 2)
        if kv.Length != 2
            continue
        k := kv[1], v := kv[2]
        switch k {
        case "style":
            if HasVal(STYLES, v)
                Cfg.style := v
        case "layout":
            if HasVal(LAYOUT_NAMES, v)
                Cfg.layout := v
        case "buttons":
            Cfg.buttons := StrReplace(v, "+", ",")
        case "gap", "dim", "anim", "linked", "autofill", "nooverlap":
            if IsInteger(v)
                Cfg.%k% := Integer(v)
        }
    }
    SaveCfg()
    CloseSettings()
    ToolTip("✔ Einstellungen gespeichert")
    SetTimer(() => ToolTip(), -1500)
}

; Notlösung, falls das Browser-Steuerelement fehlt
ShowSettingsClassic(*) {
    global SG, SGS, SGC
    D := A_ScreenDPI / 96
    Dp(v) => Round(v * D)
    SGS := {style: Cfg.style, layout: Cfg.layout, gap: Cfg.gap, dim: Cfg.dim, anim: Cfg.anim
        , linked: Cfg.linked, autofill: Cfg.autofill, nooverlap: Cfg.nooverlap}
    SGC := Map()
    SG := Gui("+AlwaysOnTop -MinimizeBox -DPIScale", "Fenster-Karussell – Einstellungen")
    SG.BackColor := C_BG
    SG.OnEvent("Escape", (*) => SG.Destroy())
    X := Dp(40), CW := Dp(620), Y := Dp(30)

    Section(title) {
        SG.AddText("x" X " y" Y " w" CW " h1 Background3A3A3C")
        Y += Dp(18)
        SG.SetFont("s10 bold c8E8E93", "Segoe UI")
        SG.AddText("x" X " y" Y " w" CW, title)
        Y += Dp(32)
    }
    Label(txt) {
        SG.SetFont("s11 norm cAEAEB2", "Segoe UI")
        SG.AddText("x" X " y" Y " w" CW, txt)
        Y += Dp(30)
    }
    Pill(grp, val, label, x, y, w, h, font) {
        SG.SetFont(font " cWhite", "Segoe UI")
        t := SG.AddText("x" x " y" y " w" w " h" h " Center +0x200 Background" (SGS.%grp% = val ? C_ACC : C_PILL), label)
        RoundCtrl(t, Dp(18))
        if !SGC.Has(grp)
            SGC[grp] := []
        SGC[grp].Push({ctrl: t, val: val})
        t.OnEvent("Click", (*) => PickPill(grp, val))
    }
    Toggle(key, label) {
        SG.SetFont("s12 norm cWhite", "Segoe UI")
        SG.AddText("x" X " y" (Y + Dp(5)) " w" (CW - Dp(100)), label)
        SG.SetFont("s14 norm cWhite", "Segoe UI")
        t := SG.AddText("x" (X + CW - Dp(68)) " y" Y " w" Dp(68) " h" Dp(36) " +0x200")
        RoundCtrl(t, Dp(36))
        t.OnEvent("Click", (*) => FlipSwitch(t, key))
        DrawSwitch(t, SGS.%key%)
        Y += Dp(50)
    }

    SG.SetFont("s22 bold cWhite", "Segoe UI")
    SG.AddText("x" X " y" Y " w" CW, "Einstellungen")
    Y += Dp(50)
    SG.SetFont("s11 norm c8E8E93", "Segoe UI")
    SG.AddText("x" X " y" Y " w" CW, "Wie der Umschalter aussieht und wie Fenster angeordnet werden.")
    Y += Dp(46)

    Section("ANSICHT BEIM DURCHBLÄTTERN")
    tw := (CW - Dp(16)) // 2
    loop 4 {
        i := A_Index
        tx := X + Mod(i - 1, 2) * (tw + Dp(16))
        if i = 3
            Y += Dp(108)
        Pill("style", STYLES[i], STYLE_NAMES[i], tx, Y, tw, Dp(56), "s13 bold")
        SG.SetFont("s10 norm c8E8E93", "Segoe UI")
        SG.AddText("x" (tx + Dp(6)) " y" (Y + Dp(64)) " w" (tw - Dp(12)) " h" Dp(40), STYLE_DESC[i])
    }
    Y += Dp(118)
    Toggle("dim", "Hintergrund abdunkeln")
    Toggle("anim", "Weiche Animationen")

    Y += Dp(10)
    Section("ANORDNEN")
    Label("Layout für Strg+Alt+A")
    nl := LAYOUT_NAMES.Length
    pw := (CW - (nl - 1) * Dp(8)) // nl
    for i, l in LAYOUT_NAMES
        Pill("layout", l, LAYOUT_ICONS[i] " " l, X + (i - 1) * (pw + Dp(8)), Y, pw, Dp(48), "s11 norm")
    Y += Dp(66)
    Label("Abstand zwischen den Fenstern")
    gaps := [0, 4, 6, 8, 12, 16]
    gw := (CW - 5 * Dp(12)) // 6
    for i, g in gaps
        Pill("gap", g, g " px", X + (i - 1) * (gw + Dp(12)), Y, gw, Dp(44), "s12 norm")
    Y += Dp(64)
    Toggle("linked", "Rand ziehen – Nachbarfenster passen sich an")
    Toggle("autofill", "Fenster geschlossen – Lücke automatisch füllen")
    Toggle("nooverlap", "Überlappung verhindern (Mindestgrößen beachten)")

    Y += Dp(18)
    bw := (CW - Dp(16)) // 2
    SG.SetFont("s12 norm cWhite", "Segoe UI")
    b1 := SG.AddText("x" X " y" Y " w" bw " h" Dp(52) " Center +0x200 Background" C_PILL, "Abbrechen")
    b1.OnEvent("Click", (*) => SG.Destroy())
    RoundCtrl(b1, Dp(52))
    SG.SetFont("s12 bold cWhite", "Segoe UI")
    b2 := SG.AddText("x" (X + bw + Dp(16)) " y" Y " w" bw " h" Dp(52) " Center +0x200 Background" C_ACC, "Speichern")
    b2.OnEvent("Click", SaveSettings)
    RoundCtrl(b2, Dp(52))
    Y += Dp(52 + 36)

    SG.Show("w" (CW + 2 * X) " h" Y)
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", SG.Hwnd, "uint", 20, "int*", 1, "uint", 4)   ; dunkle Titelleiste
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", SG.Hwnd, "uint", 33, "int*", 2, "uint", 4)   ; runde Ecken
}

PickPill(grp, val) {
    SGS.%grp% := val
    for p in SGC[grp] {
        p.ctrl.Opt("Background" (p.val = val ? C_ACC : C_PILL))
        p.ctrl.Redraw()
    }
}

FlipSwitch(t, key) {
    SGS.%key% := SGS.%key% ? 0 : 1
    DrawSwitch(t, SGS.%key%)
}

DrawSwitch(t, on) {                     ; Schalter: blau = an, grau = aus
    t.Opt("Background" (on ? C_ACC : "48484A") (on ? " +0x2" : " -0x2"))
    t.Text := on ? "●  " : "  ●"
    t.Redraw()
}

SaveSettings(*) {
    global SG
    for k in ["style", "layout", "gap", "dim", "anim", "linked", "autofill", "nooverlap"]
        Cfg.%k% := SGS.%k%
    SaveCfg()
    SG.Destroy(), SG := 0
    ToolTip("✔ Einstellungen gespeichert")
    SetTimer(() => ToolTip(), -1500)
}

; ===================================================================
;  Aktionen
; ===================================================================
ActivateSel() {
    w := Selected()
    if !w
        return
    HideSwitcher()
    try {
        if WinGetMinMax(w.hwnd) = -1
            WinRestore(w.hwnd)
        WinActivate(w.hwnd)
    }
}

Refresh() {
    global Wins, Target, Pos
    keep := CurIdx()
    Sleep 250
    if !IsObject(G)
        return
    Wins := CollectWindows()
    Fill(false)
    Target := Max(Min(keep, Shown.Length) - 1, 0)
    Pos := Target
    Render()
    UpdateText()
    SearchBox.Focus()
}

CloseSel() {
    w := Selected()
    if !w
        return
    try WinClose(w.hwnd)
    Refresh()
}

MinimizeOthers() {
    w := Selected()
    if !w
        return
    for o in Wins
        if o.hwnd != w.hwnd
            try WinMinimize(o.hwnd)
    ActivateSel()
}

MinimizeAll() {
    list := Wins
    HideSwitcher()
    for o in list
        try WinMinimize(o.hwnd)
}

CloseDuplicates() {
    seen := Map(), closed := 0
    for w in Wins {
        key := w.exe "|" w.title
        if seen.Has(key) {
            try WinClose(w.hwnd)
            closed++
        } else
            seen[key] := true
    }
    ToolTip(closed " doppelte Fenster geschlossen")
    SetTimer(() => ToolTip(), -1500)
    Refresh()
}

; ===================================================================
;  ANORDNEN: Kachel-Layouts mit verbundenen Rändern
; ===================================================================
global GAP := Cfg.gap           ; Abstand zwischen Fenstern in Pixel
global Layouts := []            ; je Monitor: {area, cols:[{f, rows:[{f, hwnd}]}]}

; Fenster-Größenänderungen per Maus mitbekommen (EVENT_SYSTEM_MOVESIZEEND)
global MoveSizeCB := CallbackCreate(OnMoveSizeEnd, , 7)
DllCall("SetWinEventHook", "uint", 0x0B, "uint", 0x0B, "ptr", 0, "ptr", MoveSizeCB
    , "uint", 0, "uint", 0, "uint", 0, "ptr")

ArrangeFromSwitcher(mode, *) {
    filtered := Trim(SearchBox.Value) != ""
    sel := Selected()
    list := []
    for w in Shown                      ; mit Filter: alle Treffer (auch minimierte)
        if filtered || !w.min
            list.Push(w)
    HideSwitcher()
    if (mode = "Fokus" || mode = "Mitte") && sel {
        if !HasHwnd(list, sel.hwnd)
            list.Push(sel)
        ArrangeList(SortByZ(list), sel.hwnd, mode)
    } else
        ArrangeList(SortByZ(list), 0, mode)
}

HasHwnd(list, hwnd) {
    for w in list
        if w.hwnd = hwnd
            return true
    return false
}

ArrangeVisible(mode := "Auto") {
    if mode = "Fokus" || mode = "Mitte"
        return ArrangeFocus(WinExist("A"), mode)
    list := []
    for w in CollectWindows()
        if !w.min
            list.Push(w)
    ArrangeList(SortByZ(list), 0, mode)
}

ArrangeFocus(hwnd, mode := "Fokus") {
    list := []
    for w in CollectWindows()
        if !w.min || w.hwnd = hwnd
            list.Push(w)
    ArrangeList(SortByZ(list), hwnd, mode)
}

SortByZ(list) {
    m := Map(), out := []
    for w in list
        m[w.z] := w
    for z, w in m                       ; Map läuft sortiert nach Schlüssel
        out.Push(w)
    return out
}

ArrangeList(list, focusHwnd, mode := "Auto") {
    global Layouts
    if !list.Length
        return
    dead := []                          ; Mindestgrößen geschlossener Fenster vergessen
    for h in MinSize
        if !WinExist("ahk_id " h)
            dead.Push(h)
    for h in dead
        MinSize.Delete(h)
    for w in list
        if WinGetMinMax(w.hwnd) != 0
            try WinRestore(w.hwnd)
    perMon := Map()
    for w in list {
        m := w.hwnd = focusHwnd ? MonitorOfMouseOrWin(w.hwnd) : MonitorOfWin(w.hwnd)
        if !perMon.Has(m)
            perMon[m] := []
        perMon[m].Push(w.hwnd)
    }
    Layouts := []
    for m, hwnds in perMon {
        MonitorGetWorkArea(m, &l, &t, &r, &b)
        L := {area: {l: l + GAP / 2, t: t + GAP / 2, r: r - GAP / 2, b: b - GAP / 2}, cols: []}
        if mode = "Fokus" && focusHwnd && HasVal(hwnds, focusHwnd)
            BuildFocus(L, hwnds, focusHwnd)
        else if mode = "Mitte" && focusHwnd && HasVal(hwnds, focusHwnd)
            BuildCenter(L, hwnds, focusHwnd)
        else if mode = "Spalten"
            BuildColumns(L, hwnds)
        else if mode = "Zeilen"
            BuildRows(L, hwnds)
        else
            BuildGrid(L, hwnds, mode = "Raster")
        Layouts.Push(L)
        Apply(L)
    }
    ; Reihenfolge: das wichtigste Fenster liegt oben
    loop list.Length
        try WinActivate(list[list.Length - A_Index + 1].hwnd)
    if focusHwnd
        try WinActivate(focusHwnd)
    if Cfg.autofill
        SetTimer(CheckLayouts, 800)
    ToolTip("▦ " list.Length " Fenster angeordnet  ·  Ränder ziehen = Größe ändern")
    SetTimer(() => ToolTip(), -1800)
}

BuildColumns(L, hwnds) {
    for h in hwnds
        L.cols.Push({f: 1 / hwnds.Length, rows: [{f: 1, hwnd: h}]})
}

BuildRows(L, hwnds) {
    col := {f: 1, rows: []}
    for h in hwnds
        col.rows.Push({f: 1 / hwnds.Length, hwnd: h})
    L.cols.Push(col)
}

BuildCenter(L, hwnds, main) {           ; Hauptfenster in der Mitte, Rest links und rechts
    others := []
    for h in hwnds
        if h != main
            others.Push(h)
    if others.Length < 2
        return BuildFocus(L, hwnds, main)
    nl := others.Length // 2
    left := {f: 0.25, rows: []}, right := {f: 0.25, rows: []}
    for i, h in others {
        if i <= nl
            left.rows.Push({f: 1, hwnd: h})
        else
            right.rows.Push({f: 1, hwnd: h})
    }
    EqualRows(left), EqualRows(right)
    L.cols.Push(left)
    L.cols.Push({f: 0.5, rows: [{f: 1, hwnd: main}]})
    L.cols.Push(right)
}

BuildGrid(L, hwnds, square := false) {
    n := hwnds.Length
    if square
        cols := Ceil(Sqrt(n))
    else
        cols := n <= 3 ? n : n <= 4 ? 2 : n <= 6 ? 3 : n <= 8 ? 4 : Ceil(Sqrt(n * 1.5))
    base := n // cols, extra := Mod(n, cols)
    i := 1
    loop cols {
        k := base + (A_Index > cols - extra ? 1 : 0)   ; vordere Spalten = größere Fenster
        col := {f: 1 / cols, rows: []}
        loop k
            col.rows.Push({f: 1 / k, hwnd: hwnds[i++]})
        L.cols.Push(col)
    }
}

BuildFocus(L, hwnds, main) {
    others := []
    for h in hwnds
        if h != main
            others.Push(h)
    if !others.Length {
        L.cols.Push({f: 1, rows: [{f: 1, hwnd: main}]})
        return
    }
    L.cols.Push({f: 0.62, rows: [{f: 1, hwnd: main}]})
    col := {f: 0.38, rows: []}
    for h in others
        col.rows.Push({f: 1 / others.Length, hwnd: h})
    L.cols.Push(col)
}

; ---------- Layout auf den Bildschirm bringen (ohne Überlappung) ----------
global MinSize := Map()                 ; Mindestgrößen je Fenster

Apply(L) {
    Prune(L)
    loop 5 {
        if !L.cols.Length
            return
        Fit(L)
        Place(L)
        if !Cfg.nooverlap || !Verify(L)
            break
    }
}

; Nachmessen: Ist ein Fenster größer geblieben als sein Platz, kennt es eine
; Mindestgröße -> merken und neu verteilen. Fenster, die sich gar nicht bewegen
; lassen (z. B. als Administrator gestartet), fliegen aus dem Layout.
Verify(L) {
    Sleep 40
    again := false, stuck := []
    for ci, col in L.cols
        for ri, row in col.rows {
            if !(fb := FrameBounds(row.hwnd))
                continue
            sl := SlotRect(L, ci, ri)
            wl := sl.l + GAP / 2, wt := sl.t + GAP / 2, ww := sl.r - sl.l - GAP, wh := sl.b - sl.t - GAP
            if Abs(fb.l - wl) > 40 && Abs(fb.t - wt) > 40 {
                stuck.Push(row)
                continue
            }
            m := MinSize.Has(row.hwnd) ? MinSize[row.hwnd] : {w: 0, h: 0}
            aw := fb.r - fb.l, ah := fb.b - fb.t
            if aw > ww + 4 && aw > m.w + 2 {
                m.w := aw, again := true
            }
            if ah > wh + 4 && ah > m.h + 2 {
                m.h := ah, again := true
            }
            MinSize[row.hwnd] := m
        }
    if stuck.Length {
        for row in stuck
            for col in L.cols
                RemoveVal(col.rows, row)
        Prune(L)
        again := true
    }
    return again
}

Place(L) {
    for ci, col in L.cols
        for ri, row in col.rows {
            s := SlotRect(L, ci, ri)
            MoveExact(row.hwnd, s.l + GAP / 2, s.t + GAP / 2, s.r - s.l - GAP, s.b - s.t - GAP)
        }
}

MinW(h) => Cfg.nooverlap && MinSize.Has(h) ? MinSize[h].w : 0
MinH(h) => Cfg.nooverlap && MinSize.Has(h) ? MinSize[h].h : 0

ColNeedH(col, H) {
    n := 0
    for row in col.rows
        n += (MinH(row.hwnd) + GAP) / H
    return n
}

ColMinW(col, W) {
    m := 0
    for row in col.rows
        m := Max(m, (MinW(row.hwnd) + GAP) / W)
    return m
}

; Platz verteilen: dein gezogenes Fenster behält seine Größe (soweit möglich),
; alle anderen bekommen mindestens ihre Mindestgröße. Nichts wird versteckt.
Fit(L) {
    W := L.area.r - L.area.l, H := L.area.b - L.area.t
    lock := L.HasOwnProp("lock") ? L.lock : 0
    ; 1) Fenster passen übereinander nicht -> Spalte teilen
    ci := 1
    while ci <= L.cols.Length {
        col := L.cols[ci]
        while col.rows.Length > 1 && ColNeedH(col, H) > 1 {
            idx := col.rows.Length
            if col.rows[idx].hwnd = lock
                idx--
            moved := col.rows.RemoveAt(idx)
            L.cols.InsertAt(ci + 1, {f: col.f / 2, rows: [{f: 1, hwnd: moved.hwnd}]})
            col.f := col.f / 2
            EqualRows(col)
        }
        ci++
    }
    ; 2) Breiten – reicht der Platz nicht (oder willst du dein Fenster breiter),
    ;    werden andere Fenster übereinander gelegt, statt zu verschwinden
    wanted := 0, got := 0, lc := 0, mins := []
    loop 30 {
        lc := 0, mins := [], other := 0
        for i, col in L.cols {
            if ColHas(col, lock)
                lc := i
            mins.Push(ColMinW(col, W))
        }
        for i, m in mins
            if i != lc
                other += m
        need := lc ? Max(mins[lc], L.cols[lc].f) : 0
        if other + need <= 1.001 || !MergeColumns(L, lock, H)
            break
    }
    if lc {
        wanted := L.cols[lc].f
        mins[lc] := Max(mins[lc], Min(wanted, 1 - other))
        got := mins[lc]
    }
    EnforceMins(L.cols, mins)
    if lc && got < wanted - 0.02 {
        ToolTip("Breiter geht nicht – die anderen Fenster brauchen ihren Mindestplatz")
        SetTimer(() => ToolTip(), -2000)
    }
    ; 3) Höhen je Spalte
    for col in L.cols {
        mins := [], other := 0, lr := 0
        for i, row in col.rows {
            mins.Push((MinH(row.hwnd) + GAP) / H)
            if row.hwnd = lock
                lr := i
            else
                other += mins[i]
        }
        if lr
            mins[lr] := Max(mins[lr], Min(col.rows[lr].f, 1 - other))
        EnforceMins(col.rows, mins)
    }
}

; Zwei freie Spalten, deren Fenster übereinander passen, zusammenlegen
MergeColumns(L, lock, H) {
    best := 0
    for i, a in L.cols {
        if ColHas(a, lock)
            continue
        for j, b in L.cols {
            if j <= i || ColHas(b, lock)
                continue
            if ColNeedH(a, H) + ColNeedH(b, H) <= 1
                && (!best || a.rows.Length + b.rows.Length < best[3])
                best := [i, j, a.rows.Length + b.rows.Length]
        }
    }
    if !best
        return false
    a := L.cols[best[1]], b := L.cols.RemoveAt(best[2])
    for row in b.rows
        a.rows.Push(row)
    a.f += b.f
    EqualRows(a)
    return true
}

EqualRows(col) {
    for row in col.rows
        row.f := 1 / col.rows.Length
}

EnforceMins(arr, mins) {
    tot := 0
    for m in mins
        tot += m
    if tot > 1.001 {                    ; passt nicht ganz: so gut es geht
        for i, a in arr
            a.f := mins[i] / tot
        return false
    }
    fixed := Map()
    loop arr.Length {
        free := 1, flex := 0
        for i, a in arr
            if fixed.Has(i)
                free -= mins[i]
            else
                flex += a.f
        changed := false
        for i, a in arr
            if !fixed.Has(i) && (flex <= 0 || a.f / flex * free < mins[i]) {
                fixed[i] := true
                changed := true
            }
        if !changed
            break
    }
    free := 1, flex := 0
    for i, a in arr
        if fixed.Has(i)
            free -= mins[i]
        else
            flex += a.f
    for i, a in arr
        a.f := fixed.Has(i) ? mins[i] : a.f / flex * free
    Normalize(arr)
    return true
}

ColHas(col, hwnd) {
    if !hwnd
        return false
    for row in col.rows
        if row.hwnd = hwnd
            return true
    return false
}

Prune(L) {                              ; geschlossene Fenster entfernen, Platz verteilen
    for col in L.cols.Clone() {
        for row in col.rows.Clone()
            if !WinExist("ahk_id " row.hwnd)
                RemoveVal(col.rows, row)
        if !col.rows.Length
            RemoveVal(L.cols, col)
    }
    Normalize(L.cols)
    for col in L.cols
        Normalize(col.rows)
}

Normalize(arr) {
    sum := 0
    for a in arr
        sum += a.f
    if sum > 0
        for a in arr
            a.f := a.f / sum
}

SlotRect(L, ci, ri) {
    W := L.area.r - L.area.l, H := L.area.b - L.area.t
    x := L.area.l
    loop ci - 1
        x += L.cols[A_Index].f * W
    col := L.cols[ci]
    y := L.area.t
    loop ri - 1
        y += col.rows[A_Index].f * H
    return {l: Round(x), t: Round(y), r: Round(x + col.f * W), b: Round(y + col.rows[ri].f * H)}
}

MoveExact(hwnd, x, y, w, h) {           ; gleicht die unsichtbaren Win10/11-Ränder aus
    try {
        if WinGetMinMax(hwnd) != 0
            WinRestore(hwnd)
        WinMove(x, y, w, h, hwnd)
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        if fb := FrameBounds(hwnd) {
            dl := fb.l - wx, dt := fb.t - wy, dr := wx + ww - fb.r, db := wy + wh - fb.b
            WinMove(x - dl, y - dt, w + dl + dr, h + dt + db, hwnd)
        }
    }
}

FrameBounds(hwnd) {
    rc := Buffer(16, 0)
    if DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "uint", 9, "ptr", rc, "uint", 16) != 0
        return 0
    return {l: NumGet(rc, 0, "int"), t: NumGet(rc, 4, "int"), r: NumGet(rc, 8, "int"), b: NumGet(rc, 12, "int")}
}

CheckLayouts() {                        ; Fenster geschlossen? -> Lücke füllen
    if !Layouts.Length {
        SetTimer(CheckLayouts, 0)
        return
    }
    for L in Layouts.Clone() {
        dead := false
        for col in L.cols
            for row in col.rows
                if !WinExist("ahk_id " row.hwnd)
                    dead := true
        if dead {
            Apply(L)
            if !L.cols.Length
                RemoveVal(Layouts, L)
        }
    }
}

; ---------- Maus: Rand gezogen oder Fenster verschoben ----------
OnMoveSizeEnd(hHook, event, hwnd, idObject, idChild, thread, time) {
    if idObject = 0 && Layouts.Length
        SetTimer(HandleMoveSize.Bind(hwnd), -60)
}

HandleMoveSize(hwnd) {
    if !Cfg.linked
        return
    f := FindSlot(hwnd)
    if !f
        return
    L := f[1], ci := f[2], ri := f[3]
    if WinGetMinMax(hwnd) != 0 {        ; maximiert/minimiert -> nicht mehr im Raster
        RemoveVal(L.cols[ci].rows, L.cols[ci].rows[ri])
        Apply(L)
        return
    }
    fb := FrameBounds(hwnd)
    if !fb
        return
    s := SlotRect(L, ci, ri)
    ex := {l: s.l + GAP / 2, t: s.t + GAP / 2, r: s.r - GAP / 2, b: s.b - GAP / 2}
    sameSize := Abs((fb.r - fb.l) - (ex.r - ex.l)) < 6 && Abs((fb.b - fb.t) - (ex.b - ex.t)) < 6

    if sameSize {                       ; verschoben -> Platz tauschen / lösen
        cx := (fb.l + fb.r) // 2, cy := (fb.t + fb.b) // 2
        if t := SlotAt(cx, cy) {
            if t[1] != L || t[2] != ci || t[3] != ri {
                other := t[1].cols[t[2]].rows[t[3]]
                L.cols[ci].rows[ri].hwnd := other.hwnd
                other.hwnd := hwnd
            }
        } else if MonitorOfPoint(cx, cy) != MonitorOfPoint((ex.l + ex.r) // 2, (ex.t + ex.b) // 2) {
            RemoveVal(L.cols[ci].rows, L.cols[ci].rows[ri])   ; auf freien Monitor gezogen
            Apply(L)
            return
        }
        for X in Layouts
            Apply(X)
        return
    }

    W := L.area.r - L.area.l, H := L.area.b - L.area.t
    col := L.cols[ci]
    nw := (fb.r - fb.l + GAP) / W, nh := (fb.b - fb.t + GAP) / H
    if Abs(fb.r - ex.r) > 3 && ci < L.cols.Length
        Resize(L.cols, ci, nw, true)
    else if Abs(fb.l - ex.l) > 3 && ci > 1
        Resize(L.cols, ci, nw, false)
    if Abs(fb.b - ex.b) > 3 && ri < col.rows.Length
        Resize(col.rows, ri, nh, true)
    else if Abs(fb.t - ex.t) > 3 && ri > 1
        Resize(col.rows, ri, nh, false)
    L.lock := hwnd                      ; deine Größe gewinnt, der Rest passt sich an
    Apply(L)
}

; Element i bekommt den Anteil nf. Rechter/unterer Rand gezogen (atEnd): alles davor
; bleibt, die Fenster dahinter teilen sich den Rest – und umgekehrt. Reicht das nicht,
; geben alle anderen etwas ab; Mindestgrößen regelt danach Fit().
Resize(arr, i, nf, atEnd) {
    nf := Min(Max(nf, 0.05), 0.95)
    keep := 0, rest := []
    for j, a in arr
        if j != i {
            if (atEnd ? j < i : j > i)
                keep += a.f
            else
                rest.Push(a)
        }
    avail := 1 - keep - nf
    if !rest.Length || avail < 0.04 * rest.Length {
        rest := [], keep := 0
        for j, a in arr
            if j != i
                rest.Push(a)
        avail := 1 - nf
    }
    sum := 0
    for a in rest
        sum += a.f
    for a in rest
        a.f := sum > 0 ? a.f / sum * avail : avail / rest.Length
    arr[i].f := nf
    Normalize(arr)
}

; Grenze nach Element i auf Position pos (0..1) setzen
SetBoundary(arr, i, pos) {
    start := Cum(arr, i - 1)
    pair := arr[i].f + arr[i + 1].f
    nf := Min(Max(pos - start, 0.05), pair - 0.05)
    arr[i].f := nf
    arr[i + 1].f := pair - nf
}

Cum(arr, j) {
    s := 0
    loop j
        s += arr[A_Index].f
    return s
}

; ---------- Tastatur: Strg+Alt+Pfeile ----------
GrowActive(axis, delta) {
    hwnd := WinExist("A")
    f := FindSlot(hwnd)
    if !f {
        ToolTip("Fenster ist nicht angeordnet – erst Strg+Alt+A")
        SetTimer(() => ToolTip(), -1500)
        return
    }
    L := f[1], arr := axis = "x" ? L.cols : L.cols[f[2]].rows, i := axis = "x" ? f[2] : f[3]
    if arr.Length < 2
        return
    if i < arr.Length
        SetBoundary(arr, i, Cum(arr, i) + delta)
    else
        SetBoundary(arr, i - 1, Cum(arr, i - 1) - delta)
    L.lock := hwnd
    Apply(L)
}

; ---------- Hilfsfunktionen ----------
FindSlot(hwnd) {
    for L in Layouts
        for ci, col in L.cols
            for ri, row in col.rows
                if row.hwnd = hwnd
                    return [L, ci, ri]
    return 0
}

SlotAt(x, y) {
    for L in Layouts
        for ci, col in L.cols
            for ri, row in col.rows {
                s := SlotRect(L, ci, ri)
                if x >= s.l && x < s.r && y >= s.t && y < s.b
                    return [L, ci, ri]
            }
    return 0
}

MonitorOfPoint(x, y) {
    loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if x >= l && x < r && y >= t && y < b
            return A_Index
    }
    return MonitorGetPrimary()
}

MonitorOfWin(hwnd) {
    try {
        WinGetPos(&x, &y, &w, &h, hwnd)
        return MonitorOfPoint(x + w // 2, y + h // 2)
    }
    return MonitorGetPrimary()
}

MonitorOfMouseOrWin(hwnd) {
    return WinGetMinMax(hwnd) = -1 ? MonitorOfMouse() : MonitorOfWin(hwnd)
}

MonitorOfMouse() {
    CoordMode("Mouse", "Screen")
    MouseGetPos(&x, &y)
    return MonitorOfPoint(x, y)
}

HasVal(arr, v) {
    for a in arr
        if a = v
            return true
    return false
}

RemoveVal(arr, v) {
    for i, a in arr
        if a = v {
            arr.RemoveAt(i)
            return
        }
}

; ===================================================================
;  Seite für das Einstellungsfenster
; ===================================================================
SettingsHtml() {
    return "
(
<!DOCTYPE html>
<html><head>
<meta http-equiv='X-UA-Compatible' content='IE=edge'>
<meta charset='utf-8'>
<title>Einstellungen</title>
<style>
html,body{margin:0;padding:0;background:#151517;color:#F2F2F7;font-family:'Segoe UI Variable Text','Segoe UI',sans-serif;font-size:14px;overflow-x:hidden;
 scrollbar-face-color:#3A3A3C;scrollbar-track-color:#151517;scrollbar-arrow-color:#8E8E93;scrollbar-shadow-color:#151517;scrollbar-highlight-color:#151517;scrollbar-3dlight-color:#151517;scrollbar-darkshadow-color:#151517;
 -ms-user-select:none;user-select:none;cursor:default}
*{box-sizing:border-box}
.wrap{padding:34px 40px 120px 40px}
.head{display:-ms-flexbox;display:flex;-ms-flex-align:center;align-items:center;margin-bottom:30px}
.logo{width:56px;height:56px;border-radius:16px;background:#0A84FF;background:linear-gradient(135deg,#5E5CE6 0%,#0A84FF 100%);box-shadow:0 8px 24px rgba(10,132,255,.35);margin-right:18px;-ms-flex-negative:0;flex-shrink:0}
.logo svg{display:block}
.h1{font-size:28px;font-weight:600;letter-spacing:-.3px;line-height:1.15}
.sub{color:#8E8E93;font-size:14px;margin-top:4px}
.sec{margin-top:34px}
.sec h2{font-size:12px;font-weight:600;color:#8E8E93;letter-spacing:1.2px;text-transform:uppercase;margin:0 0 6px 2px}
.sec .hint{color:#8E8E93;font-size:13px;margin:0 0 14px 2px}
.grid{display:-ms-flexbox;display:flex;-ms-flex-wrap:wrap;flex-wrap:wrap;margin-right:-14px}
.card{position:relative;background:#232325;border:2px solid #2E2E31;border-radius:16px;padding:14px 14px 14px 14px;margin:0 14px 14px 0;cursor:pointer;transition:border-color .18s,background .18s,box-shadow .18s,transform .18s}
.card:hover{background:#2A2A2D;border-color:#48484A}
.card.on{border-color:#0A84FF;background:#1B2533;box-shadow:0 0 0 4px rgba(10,132,255,.18)}
.c4{width:calc(25% - 14px)}
.c3{width:calc(33.333% - 14px)}
.prev{background:#151517;border-radius:10px;padding:8px;margin-bottom:12px}
.prev svg{display:block;width:100%;height:96px}
.c3 .prev svg{height:118px}
.name{font-size:15px;font-weight:600}
.desc{color:#8E8E93;font-size:12.5px;line-height:1.4;margin-top:4px;min-height:36px}
.badge{position:absolute;top:10px;right:10px;background:#0A84FF;color:#fff;font-size:11px;font-weight:600;border-radius:20px;padding:3px 10px;display:none}
.card.on .badge{display:block}
.chip{display:inline-block;margin-top:12px;border-radius:20px;padding:6px 12px 6px 10px;font-size:12.5px;background:#2E2E31;color:#AEAEB2;border:1px solid #3A3A3C;transition:background .15s,color .15s,border-color .15s}
.chip:hover{border-color:#636366;color:#fff}
.chip .box{display:inline-block;width:14px;height:14px;border-radius:4px;border:1.5px solid #8E8E93;vertical-align:-2px;margin-right:7px;text-align:center;line-height:11px;font-size:11px;color:transparent}
.chip.on{background:rgba(10,132,255,.16);color:#64B5FF;border-color:rgba(10,132,255,.55)}
.chip.on .box{background:#0A84FF;border-color:#0A84FF;color:#fff}
.list{background:#232325;border:1px solid #2E2E31;border-radius:16px;overflow:hidden}
.row{display:-ms-flexbox;display:flex;-ms-flex-align:center;align-items:center;padding:16px 18px;border-top:1px solid #2E2E31;cursor:pointer;transition:background .15s}
.row:first-child{border-top:0}
.row:hover{background:#2A2A2D}
.row .txt{-ms-flex:1;flex:1;padding-right:16px}
.row .t{font-size:15px}
.row .d{color:#8E8E93;font-size:12.5px;margin-top:3px}
.sw{position:relative;width:52px;height:30px;border-radius:15px;background:#48484A;transition:background .2s;-ms-flex-negative:0;flex-shrink:0}
.sw i{position:absolute;top:3px;left:3px;width:24px;height:24px;border-radius:12px;background:#fff;box-shadow:0 2px 5px rgba(0,0,0,.35);transition:left .2s}
.row.on .sw{background:#30D158}
.row.on .sw i{left:25px}
.seg{display:-ms-flexbox;display:flex;background:#232325;border:1px solid #2E2E31;border-radius:14px;padding:5px}
.seg div{-ms-flex:1;flex:1;text-align:center;padding:11px 0;border-radius:10px;font-size:14px;color:#AEAEB2;cursor:pointer;transition:background .15s,color .15s}
.seg div:hover{color:#fff;background:#2E2E31}
.seg div.on{background:#0A84FF;color:#fff;font-weight:600}
.keys{background:#232325;border:1px solid #2E2E31;border-radius:16px;padding:6px 18px}
.k{display:-ms-flexbox;display:flex;-ms-flex-align:center;align-items:center;padding:10px 0;border-top:1px solid #2E2E31}
.k:first-child{border-top:0}
.k .l{-ms-flex:1;flex:1;color:#D1D1D6}
kbd{display:inline-block;font-family:'Segoe UI',sans-serif;font-size:12px;background:#2E2E31;border:1px solid #48484A;border-bottom-width:2px;border-radius:6px;padding:2px 8px;margin-left:5px;color:#fff}
.foot{position:fixed;left:0;right:0;bottom:0;background:#1C1C1E;border-top:1px solid #2E2E31;padding:16px 40px;display:-ms-flexbox;display:flex;-ms-flex-align:center;align-items:center}
.foot .info{-ms-flex:1;flex:1;color:#8E8E93;font-size:13px}
.btn{display:inline-block;border-radius:12px;padding:12px 26px;font-size:15px;cursor:pointer;margin-left:12px;transition:background .15s,transform .1s}
.btn:active{transform:scale(.97)}
.b1{background:#2E2E31;color:#fff}
.b1:hover{background:#3A3A3C}
.b2{background:#0A84FF;color:#fff;font-weight:600;box-shadow:0 6px 18px rgba(10,132,255,.35)}
.b2:hover{background:#409CFF}
</style>
</head>
<body>
<div class='wrap'>

<div class='head'>
 <div class='logo'><svg width='56' height='56' viewBox='0 0 56 56'><rect x='8' y='19' width='12' height='18' rx='3' fill='#fff' fill-opacity='.45'/><rect x='36' y='19' width='12' height='18' rx='3' fill='#fff' fill-opacity='.45'/><rect x='16' y='14' width='24' height='28' rx='4' fill='#fff'/></svg></div>
 <div><div class='h1'>Fenster-Karussell</div><div class='sub'>Einstellungen &#183; Aussehen, Anordnen und Verhalten</div></div>
</div>

<div class='sec'>
 <h2>Ansicht beim Durchbl&#228;ttern</h2>
 <div class='hint'>So erscheinen deine Fenster, wenn du Strg+Alt+Leertaste dr&#252;ckst.</div>
 <div class='grid'>
  <div class='card c4' data-g='style' data-v='karussell'><span class='badge'>Aktiv</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='4' y='30' width='34' height='26' rx='3' fill='#8E8E93' fill-opacity='.35'/><rect x='122' y='30' width='34' height='26' rx='3' fill='#8E8E93' fill-opacity='.35'/><rect x='22' y='24' width='40' height='38' rx='4' fill='#8E8E93' fill-opacity='.6'/><rect x='98' y='24' width='40' height='38' rx='4' fill='#8E8E93' fill-opacity='.6'/><rect x='48' y='14' width='64' height='56' rx='5' fill='#0A84FF'/><rect x='70' y='78' width='20' height='3' rx='1.5' fill='#8E8E93'/></svg></div>
   <div class='name'>Karussell</div><div class='desc'>Mitte gro&#223;, Nachbarn links und rechts. Dreht sich weich weiter.</div></div>
  <div class='card c4' data-g='style' data-v='stapel'><span class='badge'>Aktiv</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='86' y='8' width='50' height='34' rx='4' fill='#8E8E93' fill-opacity='.25'/><rect x='70' y='18' width='56' height='38' rx='4' fill='#8E8E93' fill-opacity='.4'/><rect x='52' y='28' width='62' height='42' rx='4' fill='#8E8E93' fill-opacity='.6'/><rect x='30' y='38' width='70' height='46' rx='5' fill='#0A84FF'/></svg></div>
   <div class='name'>Stapel</div><div class='desc'>Fenster schr&#228;g hintereinander, vorne das gew&#228;hlte.</div></div>
  <div class='card c4' data-g='style' data-v='uebersicht'><span class='badge'>Aktiv</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='8' y='10' width='44' height='32' rx='3' fill='#8E8E93' fill-opacity='.5'/><rect x='58' y='10' width='44' height='32' rx='3' fill='#0A84FF'/><rect x='108' y='10' width='44' height='32' rx='3' fill='#8E8E93' fill-opacity='.5'/><rect x='8' y='48' width='44' height='32' rx='3' fill='#8E8E93' fill-opacity='.5'/><rect x='58' y='48' width='44' height='32' rx='3' fill='#8E8E93' fill-opacity='.5'/><rect x='108' y='48' width='44' height='32' rx='3' fill='#8E8E93' fill-opacity='.5'/></svg></div>
   <div class='name'>&#220;bersicht</div><div class='desc'>Alle Fenster gleichzeitig als Kacheln.</div></div>
  <div class='card c4' data-g='style' data-v='buehne'><span class='badge'>Aktiv</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='8' y='10' width='30' height='20' rx='3' fill='#8E8E93' fill-opacity='.5'/><rect x='8' y='35' width='30' height='20' rx='3' fill='#8E8E93' fill-opacity='.5'/><rect x='8' y='60' width='30' height='20' rx='3' fill='#8E8E93' fill-opacity='.5'/><rect x='50' y='12' width='102' height='66' rx='5' fill='#0A84FF'/></svg></div>
   <div class='name'>B&#252;hne</div><div class='desc'>Ein Fenster gro&#223;, die anderen klein in einer Leiste links.</div></div>
 </div>
 <div class='list'>
  <div class='row' data-t='dim'><div class='txt'><div class='t'>Hintergrund abdunkeln</div><div class='d'>Der Bildschirm wird dunkler, damit das Karussell im Mittelpunkt steht.</div></div><div class='sw'><i></i></div></div>
  <div class='row' data-t='anim'><div class='txt'><div class='t'>Weiche Animationen</div><div class='d'>Karten gleiten beim Bl&#228;ttern sanft zur Seite.</div></div><div class='sw'><i></i></div></div>
 </div>
</div>

<div class='sec'>
 <h2>Fenster anordnen</h2>
 <div class='hint'>Klick auf eine Kachel macht sie zum Standard f&#252;r Strg+Alt+A. Mit &#8222;Button im Karussell&#8220; legst du fest, welche Layouts unten im Karussell als Button erscheinen.</div>
 <div class='grid'>
  <div class='card c3' data-g='layout' data-v='Auto'><span class='badge'>Standard</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='6' y='6' width='72' height='78' rx='4' fill='#0A84FF'/><rect x='82' y='6' width='72' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='82' y='47' width='72' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/></svg></div>
   <div class='name'>&#9638; Auto</div><div class='desc'>W&#228;hlt je nach Anzahl der Fenster die beste Aufteilung.</div>
   <span class='chip' data-b='Auto'><span class='box'>&#10003;</span>Button im Karussell</span></div>
  <div class='card c3' data-g='layout' data-v='Spalten'><span class='badge'>Standard</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='6' y='6' width='34' height='78' rx='4' fill='#0A84FF'/><rect x='44' y='6' width='34' height='78' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='82' y='6' width='34' height='78' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='120' y='6' width='34' height='78' rx='4' fill='#8E8E93' fill-opacity='.55'/></svg></div>
   <div class='name'>&#9637; Spalten</div><div class='desc'>Alle Fenster nebeneinander in voller H&#246;he.</div>
   <span class='chip' data-b='Spalten'><span class='box'>&#10003;</span>Button im Karussell</span></div>
  <div class='card c3' data-g='layout' data-v='Zeilen'><span class='badge'>Standard</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='6' y='6' width='148' height='23' rx='4' fill='#0A84FF'/><rect x='6' y='33' width='148' height='24' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='6' y='61' width='148' height='23' rx='4' fill='#8E8E93' fill-opacity='.55'/></svg></div>
   <div class='name'>&#9636; Zeilen</div><div class='desc'>Alle Fenster &#252;bereinander in voller Breite. Gut f&#252;r Hochkant-Monitore.</div>
   <span class='chip' data-b='Zeilen'><span class='box'>&#10003;</span>Button im Karussell</span></div>
  <div class='card c3' data-g='layout' data-v='Raster'><span class='badge'>Standard</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='6' y='6' width='72' height='37' rx='4' fill='#0A84FF'/><rect x='82' y='6' width='72' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='6' y='47' width='72' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='82' y='47' width='72' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/></svg></div>
   <div class='name'>&#9641; Raster</div><div class='desc'>Gleich gro&#223;e Kacheln, so quadratisch wie m&#246;glich.</div>
   <span class='chip' data-b='Raster'><span class='box'>&#10003;</span>Button im Karussell</span></div>
  <div class='card c3' data-g='layout' data-v='Fokus'><span class='badge'>Standard</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='6' y='6' width='94' height='78' rx='4' fill='#0A84FF'/><rect x='104' y='6' width='50' height='24' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='104' y='33' width='50' height='24' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='104' y='60' width='50' height='24' rx='4' fill='#8E8E93' fill-opacity='.55'/></svg></div>
   <div class='name'>&#9703; Fokus</div><div class='desc'>Das gew&#228;hlte Fenster gro&#223; links, die anderen gestapelt rechts.</div>
   <span class='chip' data-b='Fokus'><span class='box'>&#10003;</span>Button im Karussell</span></div>
  <div class='card c3' data-g='layout' data-v='Mitte'><span class='badge'>Standard</span>
   <div class='prev'><svg viewBox='0 0 160 90'><rect x='6' y='6' width='34' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='6' y='47' width='34' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='44' y='6' width='72' height='78' rx='4' fill='#0A84FF'/><rect x='120' y='6' width='34' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/><rect x='120' y='47' width='34' height='37' rx='4' fill='#8E8E93' fill-opacity='.55'/></svg></div>
   <div class='name'>&#9707; Mitte</div><div class='desc'>Das gew&#228;hlte Fenster gro&#223; in der Mitte, links und rechts die anderen. Ideal f&#252;r breite Monitore.</div>
   <span class='chip' data-b='Mitte'><span class='box'>&#10003;</span>Button im Karussell</span></div>
 </div>
</div>

<div class='sec'>
 <h2>Abstand zwischen den Fenstern</h2>
 <div class='seg'>
  <div data-g='gap' data-v='0'>0 px</div><div data-g='gap' data-v='4'>4 px</div><div data-g='gap' data-v='6'>6 px</div><div data-g='gap' data-v='8'>8 px</div><div data-g='gap' data-v='12'>12 px</div><div data-g='gap' data-v='16'>16 px</div>
 </div>
</div>

<div class='sec'>
 <h2>Verhalten</h2>
 <div class='list'>
  <div class='row' data-t='linked'><div class='txt'><div class='t'>Deine Gr&#246;&#223;e hat Vorrang</div><div class='d'>Ziehst du ein Fenster breiter oder schmaler, bleibt es so und die anderen ordnen sich neu an.</div></div><div class='sw'><i></i></div></div>
  <div class='row' data-t='nooverlap'><div class='txt'><div class='t'>Nie &#252;berlappen</div><div class='d'>Mindestgr&#246;&#223;en der Programme werden beachtet. Passt etwas nicht nebeneinander, kommt es dar&#252;ber oder darunter.</div></div><div class='sw'><i></i></div></div>
  <div class='row' data-t='autofill'><div class='txt'><div class='t'>L&#252;cken automatisch f&#252;llen</div><div class='d'>Schlie&#223;t du ein Fenster, nutzen die anderen den frei gewordenen Platz.</div></div><div class='sw'><i></i></div></div>
 </div>
</div>

<div class='sec'>
 <h2>Tastenk&#252;rzel</h2>
 <div class='keys'>
  <div class='k'><span class='l'>Karussell &#246;ffnen</span><kbd>Strg</kbd><kbd>Alt</kbd><kbd>Leertaste</kbd></div>
  <div class='k'><span class='l'>Alle Fenster anordnen (Standard-Layout)</span><kbd>Strg</kbd><kbd>Alt</kbd><kbd>A</kbd></div>
  <div class='k'><span class='l'>Aktives Fenster gro&#223; (Fokus)</span><kbd>Strg</kbd><kbd>Alt</kbd><kbd>F</kbd></div>
  <div class='k'><span class='l'>Aktives Fenster breiter, schmaler, h&#246;her, niedriger</span><kbd>Strg</kbd><kbd>Alt</kbd><kbd>&#8592; &#8594; &#8593; &#8595;</kbd></div>
 </div>
</div>

</div>

<div class='foot'>
 <div class='info'>Gespeichert wird in FensterKarussell.ini neben dem Skript.</div>
 <div class='btn b1' data-cmd='close'>Abbrechen</div>
 <div class='btn b2' data-cmd='save'>Speichern</div>
</div>

<script>
var C = __CFG__;
var n = 0;
C.buttons = C.buttons ? C.buttons.split(',') : [];
function send(cmd) { n++; document.title = 'AHK|' + n + '|' + cmd; }
function has(a, v) { for (var i = 0; i < a.length; i++) if (a[i] == v) return i; return -1; }
function setCls(el, on) {
  var c = ' ' + el.className + ' ';
  c = c.replace(' on ', ' ');
  el.className = (c + (on ? ' on' : '')).replace(/^\s+|\s+$/g, '').replace(/\s+/g, ' ');
}
function all(sel) { return document.querySelectorAll(sel); }
function paint() {
  var i, el, els = all('[data-g]');
  for (i = 0; i < els.length; i++) { el = els[i]; setCls(el, String(C[el.getAttribute('data-g')]) == el.getAttribute('data-v')); }
  els = all('[data-t]');
  for (i = 0; i < els.length; i++) { el = els[i]; setCls(el, C[el.getAttribute('data-t')] == 1); }
  els = all('[data-b]');
  for (i = 0; i < els.length; i++) { el = els[i]; setCls(el, has(C.buttons, el.getAttribute('data-b')) >= 0); }
}
function find(t, attr) {
  while (t && t.getAttribute) { if (t.getAttribute(attr) != null) return t; t = t.parentNode; }
  return null;
}
document.onclick = function (e) {
  e = e || window.event;
  var t = e.target || e.srcElement, el;
  if ((el = find(t, 'data-b'))) {
    var v = el.getAttribute('data-b'), i = has(C.buttons, v);
    if (i >= 0) C.buttons.splice(i, 1); else C.buttons.push(v);
  } else if ((el = find(t, 'data-g'))) {
    var g = el.getAttribute('data-g'), v2 = el.getAttribute('data-v');
    C[g] = g == 'gap' ? parseInt(v2, 10) : v2;
  } else if ((el = find(t, 'data-t'))) {
    var k = el.getAttribute('data-t');
    C[k] = C[k] == 1 ? 0 : 1;
  } else if ((el = find(t, 'data-cmd'))) {
    var cmd = el.getAttribute('data-cmd');
    if (cmd == 'save') {
      var order = ['Auto', 'Spalten', 'Zeilen', 'Raster', 'Fokus', 'Mitte'], b = [];
      for (var j = 0; j < order.length; j++) if (has(C.buttons, order[j]) >= 0) b.push(order[j]);
      send('save|style=' + C.style + ';layout=' + C.layout + ';gap=' + C.gap + ';dim=' + C.dim + ';anim=' + C.anim
        + ';linked=' + C.linked + ';autofill=' + C.autofill + ';nooverlap=' + C.nooverlap + ';buttons=' + b.join('+'));
    } else send('close');
    return false;
  }
  paint();
  return false;
};
document.onkeydown = function (e) { e = e || window.event; if (e.keyCode == 27) send('close'); };
document.oncontextmenu = function () { return false; };
document.onselectstart = function () { return false; };
(function () {
  var auto = (screen.deviceXDPI && screen.logicalXDPI) ? screen.deviceXDPI / screen.logicalXDPI : 1;
  var z = C.dpi / auto;
  if (Math.abs(z - 1) > 0.04) document.body.style.zoom = z;
})();
paint();
</script>
</body></html>
)"
}
