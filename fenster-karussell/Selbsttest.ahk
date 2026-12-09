#Requires AutoHotkey v2.0
; Selbsttest für FensterKarussell.ahk – rührt keine fremden Fenster an.
; Aufruf: AutoHotkey64.exe Selbsttest.ahk anordnen    -> Ergebnis in selbsttest.txt
;         AutoHotkey64.exe Selbsttest.ahk einstellungen -> öffnet das Einstellungsfenster
#Include FensterKarussell.ahk

TestLog := A_ScriptDir "\selbsttest.txt"
try FileDelete(TestLog)
Log(t) => FileAppend(t "`n", TestLog, "UTF-8")

if A_Args.Length && A_Args[1] = "einstellungen" {
    ShowSettings()
    Log("settings_open=" (IsObject(SG) ? 1 : 0) " html=" (IsObject(SGWB) ? 1 : 0))
    if IsObject(SGWB) {
        try Log("docmode=" SGWB.Document.documentMode " deviceXDPI=" SGWB.Document.parentWindow.screen.deviceXDPI " logicalXDPI=" SGWB.Document.parentWindow.screen.logicalXDPI " zoom=" SGWB.Document.body.style.zoom)
        catch as e
            Log("docinfo_error=" e.Message)
        WinGetPos(&x, &y, &w, &h, SG.Hwnd)
        Log("rect=" x "," y "," w "," h)
    }
} else if A_Args.Length && A_Args[1] = "karussell" {
    ShowSwitcher()
    Sleep 1500
    WinGetPos(&x, &y, &w, &h, G.Hwnd)
    Log("panel=" x "," y "," w "," h " S=" S " karten=" CardRects.Length)
    for c in CardRects
        Log("  karte k=" Round(c.k, 2) " l=" Round(c.l) " r=" Round(c.r) " t=" Round(c.t) " b=" Round(c.b) " op=" c.op " min=" c.w.min)
    Log("abdunkeln=" Cfg.dim " bd_alpha=" WinGetTransparent(BD))
} else if A_Args.Length && A_Args[1] = "anordnen" {
    SetTimer(RunArrangeTest, -200)
}

RunArrangeTest() {
    gs := [], list := []
    mins := [[700, 300], [500, 250], [450, 500]]
    for i, m in mins {
        g := Gui("+Resize -DPIScale +MinSize" m[1] "x" m[2], "Selbsttest " i)
        g.BackColor := ["0A84FF", "30D158", "FF9F0A"][i]
        g.Show("w" m[1] + 50 " h" m[2] + 50)
        gs.Push(g)
        list.Push({hwnd: g.Hwnd, z: i, min: false})
    }
    Sleep 300
    MonitorGetWorkArea(MonitorOfWin(list[1].hwnd), &l, &t, &r, &b)
    Log("workarea=" l "," t "," r "," b)
    ok := true
    for mode in LAYOUT_NAMES {
        ArrangeList(list, list[1].hwnd, mode)
        Sleep 400
        ok := Check(mode, list, l, t, r, b) && ok
    }
    ; Nutzer zieht Fenster 1 sehr breit -> Rest muss ausweichen, nichts überlappt
    ArrangeList(list, 0, "Spalten")
    Sleep 300
    fb := FrameBounds(list[1].hwnd)
    WinGetPos(&wx, &wy, &ww, &wh, list[1].hwnd)
    WinMove(wx, wy, Round((r - l) * 0.7), wh, list[1].hwnd)
    HandleMoveSize(list[1].hwnd)
    Sleep 400
    ok := Check("gezogen 70%", list, l, t, r, b) && ok
    fb := FrameBounds(list[1].hwnd)
    Log("  breite fenster1=" (fb.r - fb.l) " von " (r - l))
    ; Fenster 2 schließen -> Lücke füllen
    gs[2].Destroy()
    Sleep 1500
    list.RemoveAt(2)
    ok := Check("nach schliessen", list, l, t, r, b) && ok
    Log("ERGEBNIS=" (ok ? "OK" : "FEHLER"))
    for g in gs
        try g.Destroy()
    ExitApp
}

Check(name, list, l, t, r, b) {
    rects := [], ok := true, s := ""
    for w in list {
        fb := FrameBounds(w.hwnd)
        mm := WinGetMinMax(w.hwnd)
        rects.Push(fb)
        s .= " [" fb.l "," fb.t "," fb.r "," fb.b " mm=" mm "]"
        if mm = -1
            ok := false
        if fb.l < l - 2 || fb.t < t - 2 || fb.r > r + 2 || fb.b > b + 2
            ok := false
    }
    loop rects.Length {
        i := A_Index, a := rects[i]
        loop rects.Length - i {
            c := rects[i + A_Index]
            if Min(a.r, c.r) - Max(a.l, c.l) > 2 && Min(a.b, c.b) - Max(a.t, c.t) > 2
                ok := false
        }
    }
    Log(name ": " (ok ? "ok" : "FEHLER") s)
    return ok
}
