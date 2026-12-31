#Requires AutoHotkey v1.1.33+
#NoEnv
#SingleInstance Force
#InstallKeybdHook
#InstallMouseHook
#KeyHistory 0
#MaxHotkeysPerInterval 1000
; MightyOmegaCombatVisualizer for AutoHotkey v1.1. Reads the screen and sends normal key presses; it never touches the
; game's memory. F6 in game (or the tray icon) opens the settings. F7 pauses, use it before typing in chat.
SetBatchLines -1
ListLines Off
SendMode Event
SetKeyDelay -1
SetMouseDelay -1
CoordMode Mouse, Screen
Process Priority,, High
DllCall("winmm\timeBeginPeriod", "uint", 1)     ; waits of 1 ms really take 1 ms
CloseOtherCopies()

global GAME := "ahk_exe RobloxPlayerBeta.exe"
global INI := A_ScriptDir "\files\mo_macro.ini"
global BASE := INI
INI := StartProfile()
global Defs := {}, Opt := {}
#Include %A_ScriptDir%\files\mo_core_v1.ahk
#Include %A_ScriptDir%\files\mo_ui_v1.ahk
#Include %A_ScriptDir%\files\mo_custom_v1.ahk
#Include %A_ScriptDir%\files\mo_rules_v1.ahk
#Include %A_ScriptDir%\files\mo_profiles_v1.ahk
#Include %A_ScriptDir%\files\mo_combat_v1.ahk
#Include %A_ScriptDir%\files\mo_share_v1.ahk
#Include %A_ScriptDir%\files\mo_check_v1.ahk
#Include %A_ScriptDir%\files\mo_skills_v1.ahk
#Include %A_ScriptDir%\files\mo_guard_v1.ahk
#Include %A_ScriptDir%\files\mo_pictures_v1.ahk
#Include %A_ScriptDir%\files\mo_themes_v1.ahk

; send = game key this action presses. Actions without it are the macro's own.
global Actions := [{id: "AutoM1", name: "Hold M1", key: "LButton", group: "Features"}
    , {id: "AutoQ", name: "Hold Q", key: "q", group: "Features"}
    , {id: "M1Spam", name: "Autoclick M1", key: "XButton2", group: "Features"}
    , {id: "AutoRun", name: "Auto run", key: "w", group: "Features"}
    , {id: "Settings", name: "Open settings", key: "F6", group: "Macro"}
    , {id: "Pause", name: "Pause / resume", key: "F7", group: "Macro"}
    , {id: "NextProfile", name: "Next profile", key: "", group: "Macro"}
    , {id: "HudSwitch", name: "Show / hide the display", key: "", group: "Macro"}
    , {id: "Light", name: "Light attack", key: "", send: "LButton", group: "Game keys"}
    , {id: "Heavy", name: "Heavy attack / guard break", key: "", send: "RButton", group: "Game keys"}
    , {id: "Dash", name: "Dash", key: "", send: "q", group: "Game keys"}
    , {id: "Block", name: "Block", key: "", send: "f", group: "Game keys"}
    , {id: "Rhythm", name: "Rhythm / jog", key: "", send: "r", group: "Game keys"}
    , {id: "Mount", name: "Mount", key: "", send: "v", group: "Game keys"}
    , {id: "Roll", name: "Jump / roll", key: "", send: "Space", group: "Game keys"}
    , {id: "DoFm1", name: "FM1 (F + left click)", key: "", fm: 1, group: "Game keys"}
    , {id: "DoFm2", name: "FM2 (F + right click)", key: "", fm: 2, group: "Game keys"}]
Loop 10
    Actions.Push({id: "Slot" A_Index, name: "Slot " Mod(A_Index, 10), key: "", send: Mod(A_Index, 10) "", group: "Hotbar"})

; gap = option with the time between two presses.
global Features := [{id: "AutoM1", name: "Hold M1", gap: "M1ClickGapMs", note: "hold and re-press"}
    , {id: "AutoQ", name: "Hold Q", gap: "QHoldGapMs", note: "hold and re-press"}
    , {id: "M1Spam", name: "Autoclick M1", gap: "M1SpamGapMs", note: "fast left clicks"}
    , {id: "AutoRun", name: "Auto run", gap: "", note: "double-taps for you"}]
global Auto := {}       ; latch = switched on by a press, tap = pressed since the last look, last = time of the last press or key repeat
for i, f in Features {
    Def(f.id "On", "Features", 1, "bool"), Def(f.id "Mode", "Features", 0, "int", 0, 1)     ; mode 1 = press on / press off
    Auto[f.id] := {latch: false, tap: false, last: -1000000000.0}
    Actions.InsertAt(8 + i, {id: f.id "Switch", name: f.name " on / off", key: "", group: "Macro"})
}
Actions.InsertAt(9, {id: "StyleNow", name: "Quickswap to your style", key: "", group: "Macro"}, {id: "BackSwitch", name: "Back to your style on / off", key: "", group: "Macro"})
global Acts := {}
for i, act in Actions
    act.normal := act.key, Acts[act.id] := act
LoadKeys()
Def("RunSmooth", "Features", 1, "bool")
Def("BlockFirst", "Features", 1, "bool"), Def("FinOn", "Features", 0, "bool"), Def("FinHits", "Features", 4, "int", 1, 30)
Def("FinKind", "Features", 0, "int", 0, 1), Def("FinSlots", "Features", "1234567890", "text"), Def("FinBack", "Features", "", "text")     ; kind 0 = guard break, 1 = ready skill
Def("CounterMs", "Timing", 50, "int", 0, 500)
Def("M1ClickGapMs", "Timing", 67, "int", 0, 5000), Def("QHoldGapMs", "Timing", 50, "int", 20, 5000), Def("M1SpamGapMs", "Timing", 50, "int", 20, 5000)
; FM1 = F + M1 (parry), FM2 = F + M2 (counter). FM2 has one cooldown for hit and miss.
Def("Fm1HitMs", "Timing", 4000, "int", 500, 60000), Def("Fm1MissMs", "Timing", 12000, "int", 500, 60000), Def("Fm2Ms", "Timing", 16000, "int", 500, 60000)

global Paused := false
global RealM1 := false      ; the real left button was pressed in game and is still down
global HoldM1 := new HoldKey("LButton"), HoldQ := new HoldKey("q")
global Held := {}           ; game keys currently pressed by a rebind
global Bound := []          ; hotkey names that are switched on
; auto run: first press, last press, last release, planned second press, next planned step, running now, last run
global Sprint := {tap: -1000000000.0, down: -1000000000.0, due: 0, up: -1000000000.0, second: 0, on: false, began: -1000000000.0, ended: -1000000000.0}
global Views := {}          ; per Roblox window: bar and slot positions, 10 cooldowns
global Hp := -1, St := -1, Food := -1
; what the text at the mouse shows
global Tip := {m1: false, m1At: -1000000000.0, q: false, qAt: -1000000000.0, m1Gap: 0, spam: false, note: "", noteAt: -1000000000.0, rhythmAt: -1000000000.0}

Menu Tray, NoStandard
Menu Tray, Add, Settings, OpenSettings
Menu Tray, Default, Settings
Menu Tray, Add, Pause, TogglePause
Menu Tray, Add, Exit, QuitMacro
Menu Tray, Tip, MightyOmegaCombatVisualizer`nMade by Durochka
OnExit("BeforeExit")
BindKeys()
SetTimer ScreenTick, 30
SetTimer AutoTick, 10
SetTimer AwayTick, 2000
if !FileExist(BASE)
    ThemeUse(BUILTIN[1])
OpenSettings()
return

LoadKeys() {
    for i, act in Actions {
        IniRead key, % KeyFile(act.id), Keys, % act.id, % act.normal = "" ? "ERROR" : act.normal
        act.key := key = "ERROR" ? "" : key
    }
    for i, id in ["Settings", "Pause", "NextProfile"]      ; these win over a key set in a profile
        for j, act in Actions
            if (act.id != id && act.key != "" && act.key = Acts[id].key)
                act.key := ""
}
KeyFile(id) {
    return id = "Settings" || id = "Pause" || id = "NextProfile" ? BASE : INI
}
QuitMacro() {
    ExitApp
}
BeforeExit() {
    ReleaseHeld()
}
; SingleInstance does not see a copy that runs in the other AutoHotkey version or from another folder.
CloseOtherCopies() {
    DetectHiddenWindows On
    SetTitleMatchMode 2
    for i, name in [A_ScriptName, "mo macro.ahk", "super special anvers mo macro.ahk", "mo_macro.ahk"] {      ; the macro this one is made from: two would press everything twice
        WinGet list, List, % "\" name " - AutoHotkey ahk_class AutoHotkey"
        Loop %list%
            if (list%A_Index% != A_ScriptHwnd)
                WinClose % "ahk_id " list%A_Index%,, 1
    }
    DetectHiddenWindows Off
    SetTitleMatchMode 1
}

; ---------- keys ----------

BindKeys() {
    RealM1 := false, FindBlockKey()
    Hotkey IfWinActive, %GAME%
    for i, name in Bound
        Hotkey %name%, Off
    Bound := []
    for i, act in Actions {
        if (act.key = "" || act.key = act.send || (Auto.HasKey(act.id) && !Opt[act.id "On"]) || (Paused && act.id != "Settings" && act.id != "Pause"))
            continue
        try {
            if IsSkillSlot(act.send)
                Bind("*" act.key, Func("SkillDown").Bind(act.send)), Bind("*" act.key " up", Func("SkillUp").Bind(act.send))
            else if (act.send != "")
                Bind("*" act.key, Func("KeyDown").Bind(act.send)), Bind("*" act.key " up", Func("KeyUp").Bind(act.send))
            else if InStr(act.id, "Switch")
                Bind("*" act.key, Func("SwitchDown").Bind(act.id)), Bind("*" act.key " up", Func("SwitchUp").Bind(act.id))      ; also while Shift or Ctrl is down
            else if (act.id = "Settings")
                Bind(act.key, Func("OpenSettings"))
            else if (act.id = "Pause")
                Bind(act.key, Func("TogglePause"))
            else if (act.id = "StyleNow")
                Bind("*" act.key, Func("StyleNow"))
            else if (act.id = "NextProfile")
                Bind(act.key, Func("NextProfile"))
            else if (act.id = "AutoRun")
                Bind("*" act.key, Func("RunKey")), Bind("*" act.key " up", Func("RunKeyUp"))
            else if act.fm
                Bind("*" act.key, Func("FmDown").Bind(act.fm)), Bind("*" act.key " up", Func("MacroUp").Bind(FmM[act.fm]))
            else
                Bind("*" act.key, Func("AutoDown").Bind(act.id)), Bind("*" act.key " up", Func("AutoUp").Bind(act.id))
        } catch e
            MsgBox 48, MightyOmegaCombatVisualizer, % "Cannot use the key '" act.key "' for " act.name ".`n" e.Message
    }
    for i, m in Macros {
        if (m.key = "" || m.key2 != "" || !m.on || !m.steps.Length() || Paused || Rec.on)
            continue
        try Bind("*" m.key, Func("MacroDown").Bind(m)), Bind("*" m.key " up", Func("MacroUp").Bind(m))
        catch e
            MsgBox 48, MightyOmegaCombatVisualizer, % "Cannot use the key '" m.key "' for " m.name ".`n" e.Message
    }
    if (!Paused && !Rec.on)
        BindSkills()
    if (UsesRealM1() && !Paused)     ; the real left button counts too, the game still gets it
        Bind("~*LButton", Func("RealDown"))
    Hotkey IfWinActive
}
Bind(name, fn) {
    Hotkey %name%, %fn%, On
    Bound.Push(name)
}
UsesRealM1() {
    if !Opt.AutoM1On
        return false
    for i, act in Actions
        if (act.key = "LButton" && act.send != "LButton" && !(Auto.HasKey(act.id) && !Opt[act.id "On"]))
            return false
    for i, m in Macros
        if (m.key = "LButton" && m.key2 = "" && m.on)
            return false
    return true
}

; Every key the macro presses goes through here.
Emit(keys) {
    Afk.at := NowMs()
    SendEvent {Blind}%keys%
}

AutoDown(id) {
    if !NewPress(id)
        return
    if Opt[id "Mode"]
        Auto[id].latch := !Auto[id].latch
    else
        Auto[id].tap := true
}
AutoUp(id) {
    Auto[id].last := -1000000000.0
}
; False for keyboard auto-repeat. A release can get lost when the game loses focus, so an old press does not count.
NewPress(id) {
    was := Auto[id].last, Auto[id].last := NowMs()
    return Auto[id].last - was > 1100
}
RealDown() {
    HoldM1.lifted := false
    if Opt.AutoM1Mode
        Auto.AutoM1.latch := !Auto.AutoM1.latch, RealM1 := Auto.AutoM1.latch
    else
        RealM1 := true
}
RunKey() {
    fresh := NewPress("AutoRun")
    if !Opt.AutoRunMode
        RunDown()
    else if (fresh && Held.HasKey("w"))
        RunUp()
    else if fresh
        RunDown()
}
RunKeyUp() {
    AutoUp("AutoRun")
    if !Opt.AutoRunMode
        RunUp()
}
; Once per press: a key that is held down repeats itself.
SwitchDown(id) {
    was := Acts[id].last, Acts[id].last := NowMs()
    if (was = "" || Acts[id].last - was > 1100)
        SwitchOpt(id)
}
SwitchUp(id) {
    Acts[id].last := ""
}
SwitchOpt(id) {
    name := id = "HudSwitch" ? "HudOn" : id = "BackSwitch" ? "SkillBack" : StrReplace(id, "Switch") "On"
    SetOpt(name, !Opt[name]), Settings.Push()
    if (id = "BackSwitch")
        Note("back to style" (Opt[name] ? " on" : " off"))
    for i, f in Features
        if (f.id "On" = name)
            Note(f.name (Opt[name] ? " on" : " off"))
}
Note(text) {
    Tip.note := text, Tip.noteAt := NowMs()
}
OptChanged(id) {
    sec := Defs[id].sec
    if (sec = "Look" || sec = "Warn" || sec = "Menu")
        Hud.stale := true
    else if (sec = "Features")
        FeatureChanged(id)
    else if (InStr(id, "Fm") = 1)
        for hwnd, view in Views
            view.fm1 := new IconCooldown(Opt.Fm1HitMs, Opt.Fm1MissMs), view.fm2 := new IconCooldown(Opt.Fm2Ms, Opt.Fm2Ms)
}

; Only the feature that changed lets go: switching one on or off must not stop auto run or the others.
FeatureChanged(id) {
    one := RegExReplace(id, "(On|Mode)$"), real := RealM1
    if (id = "SkillBack") {
        Skill.back := Skill.next := "", BindKeys(), RealM1 := real
        return
    }
    if !Auto.HasKey(one) {
        ReleaseHeld(), BindKeys()
        return
    }
    Auto[one].latch := false, Auto[one].tap := false
    if (one = "AutoRun" && Held.HasKey("w"))
        RunUp()
    else if (one = "AutoQ")
        HoldQ.Lift()
    else if (one = "AutoM1" || one = "M1Spam")
        HoldM1.Lift()
    BindKeys()
    RealM1 := real && one != "AutoM1"
}

KeyDown(key) {
    if Held.HasKey(key)        ; keyboard auto-repeat
        return
    Held[key] := true
    Emit("{" key " down}")
}
KeyUp(key) {
    Held.Delete(key)
    Emit("{" key " up}")
}

; The game runs when W goes down twice within 190 ms, with W up for at least 35 ms in between. It ignores the
; second press until about 215 ms after the last run ended and 285 ms after it began. (Measured in game on
; 2026-12-28.) So the second press is aimed at the first moment that works. While W has to be up,
; the up arrow, which also walks forward in Roblox, keeps you moving. Only one of the two is ever down, because
; Roblox stops walking when either is let go.
RunDown() {
    if Held.HasKey("w")        ; keyboard auto-repeat
        return
    Held["w"] := true
    if NoRun {      ; one press only, far enough from the last one that the game does not take it for a run
        RunAt("WalkDown", Max(NowMs(), Sprint.down + 203, Sprint.up + 45))
        return
    }
    now := NowMs(), ready := Max(Sprint.ended + 230, Sprint.began + 300)
    Sprint.second := Max(now, ready, Sprint.up + 45)
    if (Sprint.second - Sprint.tap <= 180) {      ; the last tap was a first press, so this one completes it
        RunAt("RunAgain", Sprint.second)
        return
    }
    ; Never within 200 ms of any older press: a pair the game ignores spoils the next one.
    first := Max(now, ready - 180, Sprint.down + 203), Sprint.second := Max(first + 85, ready)
    RunAt("RunFirst", first)
}
WalkDown() {
    if RunWait()
        Walk(false), Emit("{w down}"), Sprint.down := NowMs(), Sprint.tap := -1000000000.0
}
Walk(on) {
    if (on && Opt.RunSmooth)
        KeyDown("Up")
    else if Held.HasKey("Up")
        KeyUp("Up")
}
; Timers can fire 25 ms late, which is enough to miss a run. So they fire early and the rest is waited out here.
RunAt(step, time) {
    Sprint.due := time, wait := Floor(time - NowMs() - 25)
    if (time > NowMs() && Sprint.up >= Sprint.down)
        Walk(true)
    if (wait > 0)
        SetTimer %step%, % -wait
    else
        %step%()
}
RunWait() {
    while (NowMs() < Sprint.due)
        DllCall("Sleep", "uint", 1)
    Sprint.due := 0
    return Held.HasKey("w")
}
RunFirst() {
    if !RunWait()
        return
    Walk(false), Emit("{w down}")
    Sprint.tap := Sprint.down := NowMs()
    RunAt("RunLift", Sprint.second - 45)
}
RunLift() {
    if !RunWait()
        return
    Emit("{w up}"), Sprint.up := NowMs()
    RunAt("RunAgain", Max(Sprint.second, Sprint.up + 40))
}
RunAgain() {
    if RunWait()
        Walk(false), Emit("{w down}"), Sprint.on := true, Sprint.began := Sprint.down := NowMs(), Sprint.tap := -1000000000.0
}
RunUp() {
    for i, step in ["RunFirst", "RunLift", "RunAgain", "WalkDown"]
        try SetTimer %step%, Off
    ; Let go before the first press or between the two: W is already up in the game, and stays counted from then.
    wasUp := Sprint.up > Sprint.down || !Held.HasKey("w")
    Walk(false), KeyUp("w"), Sprint.due := 0
    if !wasUp
        Sprint.up := NowMs()
    if Sprint.on
        Sprint.on := false, Sprint.ended := Sprint.up
}

ReleaseHeld() {
    Skill.back := Skill.next := ""
    for i, r in Rules
        MacroStop(r.m)
    for i, m in Macros
        MacroStop(m)
    for i, m in Extra
        MacroStop(m)
    HoldM1.Lift(), HoldQ.Lift()
    for id, a in Auto
        a.latch := false, a.tap := false
    for key in Held.Clone() {
        if (key = "w")
            RunUp()
        else
            KeyUp(key)
    }
}

; Keeps a key down. Every gap ms it is let go for a moment and pressed again, in case one press gives one hit.
class HoldKey {
    down := false, last := -1000000000.0, moved := -1000000000.0
    n := 0                ; presses since it was started
    lifted := false       ; let go by the macro, so the game does not have the real button down any more
    __New(key) {
        this.key := key
    }
    Press() {
        this.down := true, this.n += 1, this.moved := NowMs(), Emit("{" this.key " down}")
    }
    Lift() {
        if this.down
            this.down := false, this.lifted := true, this.moved := NowMs(), Emit("{" this.key " up}")
    }
    ; fresh = just started. pressed = the game already got the first press from the real button.
    Tick(now, on, fresh, gap, active, pressed := false) {
        if fresh {
            this.n := 0
            if (pressed && !this.lifted)
                this.down := true, this.n := 1
            else
                this.Lift(), this.Press()
            this.last := now
        } else if (on && now < this.moved + Min(14, gap / 3))      ; up or down for less than a game frame can go unseen
            return
        else if (on && this.down && now >= this.last + Max(gap - 40, Min(14, gap / 3)))
            this.Lift()
        else if (on && !this.down && now >= this.last + gap)
            this.Press(), this.last := Max(this.last + gap, now - Min(gap / 2, 30))     ; late ticks do not add up
        else if (!on && (!active || now >= this.last + 35))      ; a quick tap still lasts long enough for the game to see it
            this.Lift()
    }
}

AutoTick() {
    active := !Paused && WinActive(GAME), now := NowMs()
    if Rec.on
        RecTick(active, now)
    BlockTick(active)
    for i, r in Rules
        if r.m.running
            MacroStep(r.m)
    busy := false       ; a finisher or FM move has the mouse
    for i, m in Extra
        if m.running {
            if active
                MacroStep(m)
            else
                MacroStop(m)
            busy := busy || m.running
        }
    if (active && SkillTick(now))
        busy := true
    if (active && IsDown(Acts.Rhythm.key != "" ? Acts.Rhythm.key : "r"))
        Tip.rhythmAt := now
    for i, m in Macros {
        if (!Rec.on && active && m.on && m.key2 != "")
            MacroWatch(m, now)
        if m.running {
            if active
                MacroStep(m)
            else
                MacroStop(m)
        }
    }
    if (RealM1 && !IsDown("LButton")) {
        RealM1 := false
        if Auto.AutoM1.latch     ; the finger let go, but it was switched on: press again right away
            HoldM1.down := false, HoldM1.last := -1000000000.0
    }
    spam := Wants("M1Spam"), q := Wants("AutoQ"), m1 := Wants("AutoM1")
    go := active && !Blocking, spam := spam && go, q := q && go, m1 := (m1 || RealM1) && go || spam
    Tip.spam := spam, m1Fresh := m1 && !Tip.m1, qFresh := q && !Tip.q
    if m1
        Tip.m1Gap := Opt[spam ? "M1SpamGapMs" : "M1ClickGapMs"]
    if (m1 != Tip.m1)
        Tip.m1 := m1, Tip.m1At := now
    if (q != Tip.q)
        Tip.q := q, Tip.qAt := now
    if (busy || (m1 && !m1Fresh && !spam && FinDue(now) && FinStart()))
        HoldM1.last := HoldM1.moved := now, HoldM1.n := 0      ; M1 goes on one gap after the move
    else
        HoldM1.Tick(now, m1, m1Fresh, Tip.m1Gap, active, RealM1)
    if spam
        HoldM1.n := 0
    HoldQ.Tick(now, q, qFresh, Opt.QHoldGapMs, active)
}
Wants(id) {
    a := Auto[id], on := Opt[id "On"] && (Opt[id "Mode"] ? a.latch : a.tap || IsDown(Acts[id].key))
    a.tap := false
    return on
}
IsDown(key) {
    return key != "" && GetKeyState(key, "P")
}

TogglePause() {
    Paused := !Paused
    ReleaseHeld(), BindKeys()
    Note(Paused ? "paused" : "macro on")
    Menu Tray, % Paused ? "Check" : "Uncheck", Pause
}

OpenSettings() {
    if Rec.on
        RecStop()
    ReleaseHeld()
    Settings.Show()
}

; ---------- screen ----------

ScreenTick() {
    static last := -1000000000.0, away := 0
    Critical Off      ; lets a key press or an auto run step in right away
    if (Sprint.due && Sprint.due - NowMs() < 60)      ; a scan now would make that step late
        return
    ; A scan holds up the clicks, so scan less often while clicking fast.
    if ((Tip.spam || Tip.q || MacroRunning()) && NowMs() - last < 90)
        return
    last := NowMs()
    hwnd := WinActive(GAME)
    if !hwnd {
        Hp := St := Food := -1
        ReleaseHeld(), ResetRules()
        if Settings.IsOpen()
            CheckTick()
        if (Settings.IsOpen() && WinActive("ahk_pid " DllCall("GetCurrentProcessId")))      ; not over other programs
            away := 0, ShowSample()
        else {      ; between the game and the settings no window is in front for a moment: hiding at once would blink
            away := away ? away : last
            if (last - away > 300)
                Hud.Hide()
        }
        return
    }
    away := 0
    if !ClientPos(hwnd, cx, cy, cw, ch)
        return
    view := ViewOf(hwnd, cw, ch), now := NowMs()
    ReadHud(view, cx, cy, now), HitTick(), WarnTick(now)
    if !Paused
        RuleTick()
    LockTick(cx, cy, cw, ch, now)
    Hud.Update({x: cx, y: cy, w: cw, h: ch}, view.slots, Hud.moving ? "" : view, now)
}
ViewOf(hwnd, cw, ch) {
    if !Views.HasKey(hwnd)
        Views[hwnd] := {seen: -1000000000.0, w: 0, h: 0, cds: NewCooldowns(), tMoved: 0, tFood: 0, equipped: 0, fm1: new IconCooldown(Opt.Fm1HitMs, Opt.Fm1MissMs), fm2: new IconCooldown(Opt.Fm2Ms, Opt.Fm2Ms)}
    view := Views[hwnd]
    if (view.w != cw || view.h != ch)
        view.w := cw, view.h := ch, view.bars := "", view.slots := "", view.tryBars := 0, view.trySlots := 0, view.tryKeys := 0
    return view
}
; Position of the inside of a window. False when it is gone or too small.
ClientPos(hwnd, ByRef x, ByRef y, ByRef w, ByRef h) {
    VarSetCapacity(rc, 16, 0), VarSetCapacity(pt, 8, 0)
    if !DllCall("GetClientRect", "ptr", hwnd, "ptr", &rc) || !DllCall("ClientToScreen", "ptr", hwnd, "ptr", &pt)
        return false
    x := NumGet(pt, 0, "int"), y := NumGet(pt, 4, "int"), w := NumGet(rc, 8, "int"), h := NumGet(rc, 12, "int")
    return w >= 400 && h >= 300
}

; While the settings are in front, the parts show sample texts over the game, or over the desktop without one.
ShowSample() {
    area := {x: 0, y: 0, w: A_ScreenWidth, h: A_ScreenHeight}, slots := ""
    hwnd := WinExist(GAME)
    if (hwnd && !DllCall("IsIconic", "ptr", hwnd) && ClientPos(hwnd, x, y, w, h)) {
        area := {x: x, y: y, w: w, h: h}
        if (Views.HasKey(hwnd) && Views[hwnd].w = w && Views[hwnd].h = h)
            slots := Views[hwnd].slots
    }
    Hud.Update(area, slots, "", NowMs())
}

ReadHud(view, cx, cy, now) {
    hpNow := stNow := -1        ; published in one go: AutoTick can interrupt this function
    if (b := view.bars) {
        pic := view.barPic.Grab(cx + b.x, cy + b.hp.y)
        ReadBars(pic, b, b.x, b.hp.y, hpNow, stNow)
        if (b.food && hpNow >= 0 && now - view.tFood > 500)       ; hunger moves slowly
            view.food := ReadBar(pic, b.food, true, b.x, b.hp.y), view.tFood := now
    }
    Food := b.food && hpNow >= 0 ? view.food : -1
    Hp := hpNow, St := stNow
    if (Hp >= 0) {
        icons := view.icons.Read(cx, cy)
        view.fm1.See(now, icons.fm1), view.fm2.See(now, icons.fm2)
    }
    if (Hp < 0 && now >= view.tryBars) {
        view.tryBars := now + 1000
        pic := new Shot(Min(view.w // 2, 1400), Round(view.h * 0.35))
        if (b := FindBars(pic.Grab(cx, cy))) {
            b.x := Min(b.hp.l, b.st.l, b.food ? b.food.l : b.st.l)
            view.barPic := new Shot(Max(b.hp.r, b.st.r) - b.x + 4, (b.food ? b.food.y : b.st.y) - b.hp.y + 1), view.icons := new IconRow(b.st), view.bars := b
        }
    }
    got := ""
    if (g := view.slots) {
        pic := view.slotPic.Grab(cx + g.x, cy + g.top)
        ; An item used up or picked up changes the slot count and moves every slot.
        row := SlotsInRow(pic, Round(g.w * 0.93))
        if (row && row.n != g.n) {
            view.tMoved := view.tMoved ? view.tMoved : now
            if (now - view.tMoved > 200)
                g.n := row.n, g.x0 := row.x0 + g.x, view.tMoved := 0, view.cds := NewCooldowns(), view.keys := ""
        } else
            view.tMoved := 0
        if (!view.tMoved && (got := ReadSlots(pic, g, g.x, g.top)))
            Loop % g.n
                view.cds[A_Index].See(now, got.red[A_Index], g.w)
        if got
            view.seen := now, view.equipped := got.equipped
        ; Takes about 35 ms with less than 10 boxes, so only when a macro needs it and nothing is running.
        if (got && now >= view.tryKeys && !Tip.spam && !Tip.q && !Rec.on && UsesSlots() && !MacroRunning())
            view.keys := SlotKeys.Read(pic, g, g.x, g.top), view.tryKeys := now + 2000
    }
    if (!got && !view.tMoved && now >= view.trySlots) {
        view.trySlots := now + 3000
        half := Min(view.h // 2, view.w // 2), h := Round(view.h * 0.2), pic := new Shot(half * 2, h)
        if (g := FindSlots(pic.Grab(cx + view.w // 2 - half, cy + view.h - h))) {
            if (view.slots && view.slots.n != g.n)
                view.cds := NewCooldowns(), view.keys := ""
            side := Round(g.pitch * 5) + 4      ; room for 10 slots, whatever the count is now
            g.x0 += view.w // 2 - half, g.top += view.h - h, g.x := view.w // 2 - side
            view.slotPic := new Shot(side * 2, g.w), view.slots := g
        }
    }
}

NewCooldowns() {
    list := []
    Loop 10
        list.Push(new Cooldown())
    return list
}

; ---------- text at the mouse ----------

TipText(now) {
    text := now - Tip.noteAt < 1500 ? Tip.note : ""
    if Rec.on
        text := "REC " Rec.events.Length() ", " NiceKey(Acts.Settings.key) " stops"
    if Paused
        return text
    if Tip.m1
        text .= "`n" Opt.MouseLabel " " Tip.m1Gap " ms"
    else if (now - Tip.m1At < Opt.OffMs)
        text .= "`n" Opt.MouseLabel " off"
    if Tip.q
        text .= "`nQ " Opt.QHoldGapMs " ms"
    else if (now - Tip.qAt < Opt.OffMs)
        text .= "`nQ off"
    return Trim(text, "`n")
}
