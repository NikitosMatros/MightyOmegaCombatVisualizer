#Requires AutoHotkey v1.1.33+
; The "Screen check" page: shows what the macro reads in the game, while the settings are open.

global Check := {on: false, last: -1000000000.0}

; While this page is open the settings window is left out of screen pictures, so the game behind it can be read.
CheckOpen(on) {
    on := on && Settings.IsOpen()
    if (on = Check.on)
        return
    Check.on := on, Check.last := -1000000000.0
    DllCall("SetWindowDisplayAffinity", "ptr", Settings.hwnd, "uint", on ? 0x11 : 0)
}
CheckTick() {
    global MenuPage
    if (!Check.on || NowMs() - Check.last < 300)
        return
    text := CheckJson(), Check.last := NowMs()
    try MenuPage.Document.parentWindow.showCheck(text)
}
CheckJson() {
    hwnd := WinExist(GAME)
    if !hwnd
        return "{""game"":0}"
    if (DllCall("IsIconic", "ptr", hwnd) || !ClientPos(hwnd, x, y, w, h))
        return "{""game"":1}"
    view := ViewOf(hwnd, w, h), now := NowMs(), ReadHud(view, x, y, now)
    t := "{""game"":2,""w"":" w ",""h"":" h ",""hp"":" (Hp < 0 ? -1 : Round(Hp * 100)) ",""st"":" (St < 0 ? -1 : Round(St * 100)) ",""food"":" (Food < 0 ? -1 : Round(Food * 100)) ",""slots"":["
    Hp := St := Food := -1      ; only for this page: no rule or macro may act on it
    if (now - view.seen < 700)
        Loop % view.slots.n
            t .= (A_Index > 1 ? "," : "") "{""key"":" Quote(view.keys ? Mod(view.keys[A_Index], 10) : "?") ",""left"":" Round(view.cds[A_Index].Left(now)) "}"
    return t "]}"
}
