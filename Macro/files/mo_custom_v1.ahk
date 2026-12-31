#Requires AutoHotkey v1.1.33+
; The user's own macros: a key, or two keys together, starts a list of steps.
; One key is taken from the game. Two keys (key and key2) are only watched, so both still do their normal job.
; mode: 0 = once per press, 1 = again and again while the key is down, 2 = press starts it, next press stops it.
; steps: {do: "tap" | "down" | "up", arg: key} or {do: "wait", arg: ms} or {do: "ready", arg: slots}.
; ready presses the first of its slots that is off cooldown; with none ready the round ends there.

global Macros := []
global Rec := {on: false}
LoadMacros()

; One ini line per macro: mode, on, key (or "key key2"), name, then the steps as "do:arg", all separated by tabs.
LoadMacros() {
    Loop 50 {
        IniRead line, %INI%, Macros, %A_Index%, %A_Space%
        if (line = "")
            break
        Macros.Push(MacroFrom(line))
    }
}
; "hit:5" between the steps = stop when 5% HP is lost. It stands there because older versions skip steps they do not know.
MacroFrom(line) {
    part := StrSplit(line, "`t"), m := NewMacro(part[4])
    m.mode := part[1] = 1 || part[1] = 2 ? part[1] + 0 : 0, m.on := part[2] != 0, keys := StrSplit(part[3], " ")
    m.key := GetKeyVK(keys[1]) ? keys[1] : "", m.key2 := m.key != "" && GetKeyVK(keys[2]) ? keys[2] : ""
    Loop % Max(0, part.Length() - 4) {
        text := part[A_Index + 4], at := InStr(text, ":"), do := SubStr(text, 1, at - 1), arg := SubStr(text, at + 1)
        if (do = "hit")
            m.hit := CleanHit(arg)
        else if (m.steps.Length() < 400 && step := CleanStep(do, arg))
            m.steps.Push(step)
    }
    return m
}
MacroLine(m) {
    line := m.mode "`t" m.on "`t" Trim(m.key " " m.key2) "`t" m.name (m.hit ? "`thit:" m.hit : "")
    for j, step in m.steps
        line .= "`t" step.do ":" step.arg
    return line
}
CleanHit(val) {
    if val is not number
        return 0
    return Min(Max(Round(val), 0), 99)
}
SaveMacros() {
    ReleaseHeld()
    for i, m in Macros {
        line := MacroLine(m)
        IniWrite %line%, %INI%, Macros, %i%
    }
    IniDelete %INI%, Macros, % Macros.Length() + 1
    BindKeys()
}
NewMacro(name) {
    return {name: SubStr(RegExReplace(name, "[[:cntrl:]]"), 1, 40), key: "", key2: "", at1: -1000000000.0, at2: -1000000000.0, down1: false, down2: false, mode: 0, on: 1, steps: [], hit: 0, top: -1, hits: 0, again: false, running: false, last: -1000000000.0, down: {}}
}
; "" when it makes no sense. A step without a key yet is kept, and skipped when the macro runs.
CleanStep(do, arg) {
    if (do = "wait") {
        if arg is not number
            arg := 100
        return {do: do, arg: Min(Max(Round(arg), 0), 60000)}
    }
    if (do = "tap" || do = "down" || do = "up")
        return {do: do, arg: GetKeyVK(arg) ? arg : ""}
    if (do = "ready") {
        slots := ""
        Loop Parse, arg
            if (InStr("0123456789", A_LoopField) && !InStr(slots, A_LoopField))
                slots .= A_LoopField
        return {do: do, arg: slots}
    }
}

; ---------- running ----------

MacroDown(m) {
    was := m.last, m.last := NowMs()
    if (m.last - was < 1100)       ; keyboard auto-repeat
        return
    MacroFire(m)
}
MacroFire(m) {
    if (Blocking && !UsesBlockKey(m)) {      ; one that runs while held starts after the block
        m.again := m.mode = 1
        return
    }
    if !m.running
        MacroStart(m)
    else if (m.mode = 2)
        MacroStop(m)
    if (m.mode = 2)
        Note(m.name (m.running ? " on" : " off"))
}
MacroUp(m) {
    m.last := -1000000000.0, m.again := false
    if (m.mode = 1)
        MacroStop(m)
}
; Two keys: starts when the second goes down while the first is down, or within 250 ms of it. Any order.
MacroWatch(m, now) {
    d1 := IsDown(m.key), d2 := IsDown(m.key2), new1 := d1 && !m.down1, new2 := d2 && !m.down2
    m.down1 := d1, m.down2 := d2
    if new1
        m.at1 := now
    if new2
        m.at2 := now
    if ((new1 && (d2 || now - m.at2 < 250)) || (new2 && (d1 || now - m.at1 < 250)))
        m.at1 := m.at2 := -1000000000.0, MacroFire(m)
    else if (m.mode = 1 && m.running && !(d1 && d2))
        MacroStop(m)
}
MacroStart(m) {
    ; A tap becomes down, wait, up, wait, so the game sees the key both down and up.
    m.todo := []
    for i, step in m.steps {
        if (step.do = "tap" && step.arg != "")
            m.todo.Push({do: "down", arg: step.arg}, {do: "wait", arg: 30}, {do: "up", arg: step.arg}, {do: "wait", arg: 20})
        else if (step.do = "ready" && step.arg != "")
            m.todo.Push(step, {do: "wait", arg: 30}, {do: "up", arg: "@"}, {do: "wait", arg: 20})     ; @ = the slot it chose
        else if (step.arg != "")
            m.todo.Push(step)
    }
    if m.mode       ; a round without any wait would lock up the macro
        m.todo.Push({do: "wait", arg: 10})
    m.pos := 1, m.next := NowMs(), m.running := m.todo.Length() > 0, m.top := Hp, m.hits := 0
    MacroStep(m)
}
MacroStop(m) {
    m.running := false
    for key in m.down.Clone()
        m.down.Delete(key), Emit("{" key " up}")
}
MacroStep(m) {
    while (m.running && NowMs() >= m.next) {
        if (m.pos > m.todo.Length()) {
            if !m.mode {
                MacroStop(m)
                return
            }
            m.pos := 1
        }
        step := m.todo[m.pos], m.pos += 1
        if (step.do = "wait")
            m.next := Max(m.next + step.arg, NowMs() - 20)     ; late steps do not add up
        else if (step.do = "ready") {
            m.slot := ReadySlot(step.arg)
            if (m.slot != "")
                m.down[m.slot] := true, Emit("{" m.slot " down}")
            else {
                on := m.mode, MacroStop(m)
                if on
                    m.running := true, m.pos := 1, m.next := NowMs() + 50
                else
                    Note("skill " step.arg " not ready")
            }
        } else if (step.do = "down")
            m.down[step.arg] := true, Emit("{" step.arg " down}")
        else
            key := step.arg = "@" ? m.slot : step.arg, m.down.Delete(key), Emit("{" key " up}")
    }
}
; The first of these slots that is off cooldown, or "". While the hotbar cannot be read, all count as ready.
ReadySlot(slots) {
    view := Views[WinActive(GAME)], now := NowMs()
    Loop Parse, slots
    {
        if (!view.slots || !view.keys)
            return A_LoopField
        for i, key in view.keys
            if (Mod(key, 10) = A_LoopField && view.cds[i].Left(now) = 0)
                return A_LoopField
    }
    return ""
}
UsesSlots() {
    if (Check.on || (Opt.FinOn && Opt.FinKind) || Opt.SkillUse || Opt.SkillBack || Opt.SkillSkip || Acts.StyleNow.key != "")
        return true
    for i, m in Macros
        if m.on
            for j, step in m.steps
                if (step.do = "ready")
                    return true
    return false
}
MacroRunning() {
    for i, m in Extra
        if m.running
            return true
    for i, m in Macros
        if m.running
            return true
    return false
}

; ---------- recording ----------

; Notes every real key and mouse button in the game until the settings are opened again.
RecStart(m) {
    Rec := {on: true, m: m, keys: [], was: {}, events: [], ready: false, began: NowMs()}
    Loop 254 {
        vk := A_Index
        if (vk = 3 || (vk >= 16 && vk <= 18))      ; Shift, Ctrl and Alt come again as left and right
            continue
        name := GetKeyName(Format("vk{:x}", vk))
        if (name != "" && name != Acts.Settings.key)
            Rec.keys.Push(name)
    }
    Settings.Close(), BindKeys()
}
RecTick(active, now) {
    if (now - Rec.began > 120000 || Rec.events.Length() >= 200)
        return RecStop()
    for i, key in Rec.keys {
        down := active && IsDown(key)
        if (down = !!Rec.was[key])
            continue
        Rec.was[key] := down
        if (Rec.ready && (down || Rec.was[key "|"]))      ; not the end of a press that began before the recording
            Rec.events.Push({key: key, down: down, at: now}), Rec.was[key "|"] := down
    }
    Rec.ready := active
}
RecStop() {
    m := Rec.m, events := Rec.events
    for key, down in Rec.was
        if (down && Rec.was[key "|"])
            events.Push({key: key, down: false, at: NowMs()})
    Rec := {on: false}
    if events.Length()
        m.steps := RecSteps(events), SaveMacros()
    else
        BindKeys()
    Note("recorded " m.steps.Length() " steps")
}
; Short presses with nothing in between become one Press step, which takes 50 ms by itself.
RecSteps(events) {
    steps := [], time := events[1].at, i := 1
    while (i <= events.Length()) {
        e := events[i], next := events[i + 1], gap := Round(e.at - time)
        if (gap >= 5)
            steps.Push({do: "wait", arg: gap}), time += gap
        if (e.down && next && next.key = e.key && !next.down && next.at - e.at < 120)
            steps.Push({do: "tap", arg: e.key}), time := Max(time, e.at) + 50, i += 2
        else
            steps.Push({do: e.down ? "down" : "up", arg: e.key}), i += 1
    }
    return steps
}

; ---------- changes from the settings page ----------

; at = "macro" or "macro:step", counted from 1.
EditMacro(what, at, val) {
    part := StrSplit(at, ":"), i := part[1], j := part[2]
    if (what = "macroAdd") {
        if (Macros.Length() < 50)
            Macros.Push(NewMacro("Macro " Macros.Length() + 1))
    } else if !(m := Macros[i])
        return
    else if (what = "macroDel")
        MacroStop(m), Macros.RemoveAt(i)
    else if (what = "macroName")
        m.name := NewMacro(val).name
    else if (what = "macroMode")
        m.mode := val = 1 || val = 2 ? val + 0 : 0
    else if (what = "macroOn")
        m.on := !m.on
    else if (what = "macroHit")
        m.hit := CleanHit(val)
    else if (what = "macroRec")
        return RecStart(m)
    else if (what = "stepAdd") {
        if (m.steps.Length() < 100 && step := CleanStep(val, val = "wait" ? 100 : val = "ready" ? 1 : ""))
            m.steps.Push(step)
    } else if !(step := m.steps[j])
        return
    else if (what = "stepDel")
        m.steps.RemoveAt(j)
    else if (what = "stepUp" && j > 1)
        m.steps.RemoveAt(j), m.steps.InsertAt(j - 1, step)
    else if (what = "stepWait" && step.do = "wait")
        m.steps[j] := CleanStep("wait", val)
    else if (what = "stepReady" && step.do = "ready")
        m.steps[j] := CleanStep("ready", val)
    SaveMacros(), PushMenu()
    if (what = "stepAdd" && val != "wait" && val != "ready")
        PickKey("m:" i ":" m.steps.Length())
}
MacrosJson() {
    t := ""
    for i, m in Macros {
        t .= (i > 1 ? "," : "") "{""name"":" Quote(m.name) ",""key"":" Quote(NiceKey(m.key) (m.key2 != "" ? " + " NiceKey(m.key2) : "")) ",""mode"":" m.mode ",""on"":" m.on ",""hit"":" m.hit ",""steps"":["
        for j, step in m.steps
            t .= (j > 1 ? "," : "") "{""do"":" Quote(step.do) ",""arg"":" Quote(step.do = "wait" || step.do = "ready" ? step.arg : NiceKey(step.arg)) "}"
        t .= "]}"
    }
    return "[" t "]"
}
