#Requires AutoHotkey v1.1.33+
; While you are away: the guard sends a Discord message with a picture of the game when something goes wrong,
; and anti-AFK clicks in the game now and then. These settings are for all profiles together.

Def("GuardOn", "Guard", 0, "bool"), Def("GuardHit", "Guard", 1, "bool"), Def("GuardStall", "Guard", 1, "bool"), Def("GuardGone", "Guard", 1, "bool"), Def("GuardPing", "Guard", 0, "bool")
Def("GuardAway", "Guard", 45, "int", 10, 3600), Def("GuardStallMin", "Guard", 10, "int", 1, 120), Def("AfkOn", "Guard", 0, "bool")
; Who has the webhook link can post in that channel. So it is no option: it never gets into share codes or the settings page.
global GuardLink := ReadLink()
global Guard := {on: false, text: "", req: "", failed: -1000000000.0}
global Afk := {at: NowMs()}       ; the last time the game got any input

ReadLink() {
    IniRead link, %BASE%, Guard, Link, %A_Space%
    return CleanLink(link)
}
CleanLink(link) {
    return RegExMatch(Trim(link, " `t`r`n"), "^https://(\w+\.)?discord(app)?\.com/api/webhooks/\d+/[\w-]+$", m) ? m : ""
}
AwayTick() {
    now := NowMs()
    AfkTick(now), GuardTick(now)
}

; ---------- guard ----------

GuardTick(now) {
    if (!Opt.GuardOn || GuardLink = "" || A_TimeIdlePhysical < Opt.GuardAway * 1000) {
        Guard.on := false
        return
    }
    hwnd := WinExist(GAME)
    if !Guard.on {
        if !hwnd
            return
        Guard.on := true, Guard.bars := "", Guard.tryBars := 0, Guard.saw := false, Guard.top := -1, Guard.low := 0, Guard.st := -1, Guard.stAt := now, Guard.seenAt := now, Guard.sent := {}
    }
    top := low := -1
    if hwnd
        GuardRead(hwnd, now, top, low)
    if (top < 0) {
        Guard.stAt := now
        ; Without having seen the bars once, it cannot know that they are gone.
        if (Opt.GuardGone && (!hwnd || (Guard.saw && now - Guard.seenAt > 60000)))
            GuardSend("gone", hwnd ? "Your bars are gone for a minute: kicked, disconnected or in a menu." : "The game is closed.", hwnd, now)
        return
    }
    Guard.saw := true, Guard.seenAt := now, Guard.top := Max(Guard.top, top)
    Guard.low := Guard.top - top >= 0.05 ? Guard.low + 1 : 0       ; one odd reading does nothing
    if (Guard.low >= 2) {
        if Opt.GuardHit
            GuardSend("hit", "You are losing HP: " Round(Guard.top * 100) "% to " Round(top * 100) "%.", hwnd, now)
        Guard.top := top, Guard.low := 0
    }
    if (Abs(low - Guard.st) > 0.01)
        Guard.st := low, Guard.stAt := now
    else if (Opt.GuardStall && now - Guard.stAt > Opt.GuardStallMin * 60000)
        GuardSend("stall", "Your stamina has not moved for " Opt.GuardStallMin " minutes, so the training stopped.", hwnd, now)
}
; HP and stamina, also while another window covers the game. -1 = not readable.
GuardRead(hwnd, now, ByRef top, ByRef low) {
    if WinActive("ahk_id " hwnd) {
        top := Hp, low := St
        return
    }
    if !(pic := GameShot(hwnd))
        return
    if (!Guard.bars || Guard.w != pic.w || Guard.h != pic.h) {
        if (now < Guard.tryBars)
            return
        Guard.tryBars := now + 10000, Guard.w := pic.w, Guard.h := pic.h
        corner := new Shot(Min(pic.w // 2, 1400), Round(pic.h * 0.35)), corner.Copy(pic.dc, 0, 0), Guard.bars := FindBars(corner)
    }
    if Guard.bars
        ReadBars(pic, Guard.bars, 0, 0, top, low)
}
; Picture of the inside of the game window and of nothing else. "" while it is minimized.
GameShot(hwnd) {
    if (DllCall("IsIconic", "ptr", hwnd) || !ClientPos(hwnd, x, y, w, h))
        return ""
    pic := new Shot(w, h), done := DllCall("PrintWindow", "ptr", hwnd, "ptr", pic.dc, "uint", 3), DllCall("GdiFlush")
    return done ? pic : ""
}
; The same thing is reported once in 5 minutes.
GuardSend(kind, text, hwnd, now) {
    if (Guard.req || now - Guard.failed < 60000 || (Guard.sent.HasKey(kind) && now - Guard.sent[kind] < 300000))
        return
    Guard.sent[kind] := now, LinkSend(text, hwnd ? GameShot(hwnd) : "", Opt.GuardPing)
}
LinkSend(text, pic, ping := false) {
    text := (ping ? "@everyone " : "") "**Macro guard**: " text
    json := "{""content"":" Quote(text) ",""allowed_mentions"":{""parse"":[" (ping ? """everyone""" : "") "]}}"
    try {
        body := LinkBody(json, pic, "mo" A_TickCount "x" A_Now)
        Guard.req := ComObjCreate("WinHttp.WinHttpRequest.5.1"), Guard.req.SetTimeouts(10000, 10000, 20000, 20000)
        Guard.req.Open("POST", GuardLink, true), Guard.req.SetRequestHeader("Content-Type", "multipart/form-data; boundary=" body.mark)
        Guard.req.Send(body.data), Guard.until := A_TickCount + 60000, Guard.text := "Sending"
        SetTimer LinkSent, 200
    } catch
        LinkEnd("Could not reach Discord", true)
}
LinkSent() {
    try {
        if !Guard.req.WaitForResponse(0) {
            if (A_TickCount > Guard.until)
                LinkEnd("Could not reach Discord", true)
            return
        }
        code := Guard.req.Status
        if (code = 200 || code = 204)
            LinkEnd("Last message sent at " A_Hour ":" A_Min)
        else
            LinkEnd(code = 401 || code = 404 ? "Discord does not know this link any more" : "Discord did not take it (" code ")", true)
    } catch
        LinkEnd("Could not reach Discord", true)
}
LinkEnd(text, bad := false) {
    SetTimer LinkSent, Off
    Guard.req := "", Guard.text := text
    if bad
        Guard.failed := NowMs(), Guard.sent := {}
    Settings.Push()
}
; The message and the picture as one block of bytes, the way a web form sends a file.
LinkBody(json, pic, mark) {
    size := pic ? PicJpeg(pic, jpeg) : 0
    head := "--" mark "`r`nContent-Disposition: form-data; name=""payload_json""`r`nContent-Type: application/json`r`n`r`n" json "`r`n"
    if size
        head .= "--" mark "`r`nContent-Disposition: form-data; name=""files[0]""; filename=""game.jpg""`r`nContent-Type: image/jpeg`r`n`r`n"
    tail := (size ? "`r`n" : "") "--" mark "--`r`n", n := StrPut(head, "UTF-8") - 1, m := StrPut(tail, "UTF-8") - 1
    VarSetCapacity(text, Max(n, m) + 1, 0), data := ComObjArray(0x11, n + size + m), to := NumGet(ComObjValue(data) + 8 + A_PtrSize)
    StrPut(head, &text, "UTF-8"), DllCall("RtlMoveMemory", "ptr", to, "ptr", &text, "uptr", n)
    if size
        DllCall("RtlMoveMemory", "ptr", to + n, "ptr", &jpeg, "uptr", size)
    StrPut(tail, &text, "UTF-8"), DllCall("RtlMoveMemory", "ptr", to + n + size, "ptr", &text, "uptr", m)
    return {data: data, mark: mark}
}
; Puts the picture into data as a JPEG file, returns its size.
PicJpeg(pic, ByRef data) {
    GdiStart(), path := A_Temp "\mo_guard_" A_TickCount ".jpg", VarSetCapacity(id, 16, 0)
    DllCall("ole32\CLSIDFromString", "wstr", "{557CF401-1A04-11D3-9A73-0000F81EF32E}", "ptr", &id)
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", pic.w, "int", pic.h, "int", pic.w * 4, "int", 0x22009, "ptr", pic.ptr, "ptr*", bmp)
    bad := DllCall("gdiplus\GdipSaveImageToFile", "ptr", bmp, "wstr", path, "ptr", &id, "ptr", 0), DllCall("gdiplus\GdipDisposeImage", "ptr", bmp)
    if (bad || !(file := FileOpen(path, "r")))
        return 0
    size := file.Length, VarSetCapacity(data, size, 0), file.Pos := 0, file.RawRead(data, size), file.Close()
    FileDelete %path%
    return size
}

; ---------- anti-AFK ----------

; Roblox disconnects after 20 minutes without input. A click after 10 keeps you in.
AfkTick(now) {
    if (A_TimeIdlePhysical < 2500 && WinActive(GAME))
        Afk.at := now
    if (!Opt.AfkOn || Paused || now - Afk.at < 600000)
        return
    hwnd := WinExist(GAME)
    if (!hwnd || DllCall("IsIconic", "ptr", hwnd))
        return
    ; You are busy in another window: wait for a short break, but not longer than 18 minutes.
    if (A_TimeIdlePhysical < 5000 && now - Afk.at < 1080000)
        return
    AfkClick(hwnd)
    if (NowMs() - Afk.at > 60000)      ; it did not work: again in a minute
        Afk.at := NowMs() - 540000
}
AfkClick(hwnd) {
    was := WinExist("A")
    if (was != hwnd) {
        WinActivate ahk_id %hwnd%
        WinWaitActive ahk_id %hwnd%,, 1
        if ErrorLevel
            return
    }
    MouseGetPos mx, my, over
    if (over != hwnd && ClientPos(hwnd, x, y, w, h))
        MouseMove x + w // 2, y + h // 2, 0
    Emit("{LButton down}")
    Sleep 50
    Emit("{LButton up}")
    if (over != hwnd)
        MouseMove mx, my, 0
    if (was && was != hwnd)
        WinActivate ahk_id %was%
}

; ---------- changes from the settings page ----------

EditGuard(what) {
    if (what = "guardPaste") {
        if ((link := CleanLink(Clipboard)) = "")
            Guard.text := "There is no Discord webhook link on the clipboard"
        else {
            GuardLink := link, Guard.text := "Link saved"
            IniWrite %link%, %BASE%, Guard, Link
        }
    } else if (what = "guardForget") {
        GuardLink := "", Guard.text := "Link removed"
        IniDelete %BASE%, Guard, Link
    } else if (what = "guardTest" && GuardLink != "" && !Guard.req)
        hwnd := WinExist(GAME), LinkSend("this is a test." (hwnd ? "" : " The game is not open, so there is no picture."), hwnd ? GameShot(hwnd) : "")
    Settings.Push()
}
