#Requires AutoHotkey v1.1.33+
; Rules: when HP or stamina falls below a number, walk instead of run, or press a key once.
; Warnings: a sign on the screen, and a voice if wanted, when you are hungry or start to sweat.

global Rules := []
global NoRun := false      ; a rule wants walking now
LoadRules()
; You sweat below 75% stamina: from there it comes back slower.
Def("HungryAt", "Warn", 25, "int", 1, 95), Def("HungrySay", "Warn", 0, "bool"), Def("SweatAt", "Warn", 75, "int", 1, 95), Def("SweatSay", "Warn", 0, "bool")
global Warn := {Hungry: {low: false, seen: 0, said: -1000000000.0, words: "You are hungry"}, Sweat: {low: false, seen: 0, said: -1000000000.0, words: "You are sweating"}}

; One ini line per rule: on, bar, percent, action, key, separated by tabs.
LoadRules() {
    Loop 30 {
        IniRead line, %INI%, Rules, %A_Index%, %A_Space%
        if (line = "")
            break
        Rules.Push(RuleFrom(line))
    }
}
RuleFrom(line) {
    part := StrSplit(line, "`t")
    return NewRule(part[1], part[2], part[3], part[4], part[5])
}
RuleLine(r) {
    return r.on "`t" r.bar "`t" r.pct "`t" r.act "`t" r.key
}
NewRule(on, bar, pct, act, key) {
    if pct is not number
        pct := 20
    return {on: on != 0, bar: bar = "hp" ? "hp" : "st", pct: Min(Max(Round(pct), 1), 99), act: act = "key" ? "key" : "walk", key: GetKeyVK(key) ? key : "", low: false, seen: 0, m: NewMacro("")}
}
SaveRules() {
    for i, r in Rules {
        line := RuleLine(r)
        IniWrite %line%, %INI%, Rules, %i%
    }
    IniDelete %INI%, Rules, % Rules.Length() + 1
}

; Called after every look at the screen. One odd reading does nothing, two in a row count.
RuleTick() {
    walk := false
    for i, r in Rules {
        val := r.bar = "hp" ? Hp : St
        if !r.on
            r.low := false
        else if (val >= 0) {
            ; Walking goes on until 15% more is back, otherwise it would switch all the time.
            turn := r.low ? val * 100 >= Min(r.pct + (r.act = "walk" ? 15 : 3), 98) : val * 100 < r.pct
            r.seen := turn ? r.seen + 1 : 0
            if (r.seen >= 2) {
                r.low := !r.low, r.seen := 0
                if (r.low && r.act = "key" && r.key != "")
                    r.m.steps := [{do: "tap", arg: r.key}], MacroStart(r.m), Note((r.bar = "hp" ? "HP" : "stamina") " low: " NiceKey(r.key))
            }
        }
        walk := walk || (r.low && r.act = "walk")
    }
    SetNoRun(walk)
}
WarnTick(now) {
    for id, w in Warn {
        val := id = "Hungry" ? Food : St
        if (val < 0)
            continue
        w.seen := (w.low ? val * 100 >= Opt[id "At"] + 3 : val * 100 < Opt[id "At"]) ? w.seen + 1 : 0
        if (w.seen < 2)
            continue
        w.low := !w.low, w.seen := 0
        if (w.low && Opt[id "Say"] && now - w.said > 10000)
            w.said := now, Say(w.words)
    }
}
Say(words) {
    static voice := ""
    try {
        if !voice
            voice := ComObjCreate("SAPI.SpVoice")
        voice.Speak(words, 1)      ; 1 = do not wait for the end
    }
}
SetNoRun(on) {
    if (on = NoRun)
        return
    NoRun := on
    if Opt.AutoRunOn
        Note(on ? "low: walking" : "running again")
    if Held.HasKey("w")      ; W is held right now: start over, as a walk or as a run
        RunUp(), RunDown()
}
ResetRules() {
    NoRun := false
    for i, r in Rules
        r.low := false, r.seen := 0, MacroStop(r.m)
}

; ---------- changes from the settings page ----------

EditRule(what, i, val) {
    if (what = "ruleAdd") {
        if (Rules.Length() < 30)
            Rules.Push(NewRule(1, "st", 20, "walk", ""))
    } else if !(r := Rules[i])
        return
    else if (what = "ruleDel")
        MacroStop(r.m), Rules.RemoveAt(i)
    else {
        if (what = "ruleOn")
            r.on := !r.on
        else if (what = "ruleBar")
            r.bar := val
        else if (what = "rulePct")
            r.pct := val
        else if (what = "ruleAct")
            r.act := val
        MacroStop(r.m), Rules[i] := NewRule(r.on, r.bar, r.pct, r.act, r.key)
    }
    SaveRules(), PushMenu()
    if (what = "ruleAct" && val = "key" && r.key = "")
        PickKey("r:" i)
}
RulesJson() {
    t := ""
    for i, r in Rules
        t .= (i > 1 ? "," : "") "{""on"":" r.on ",""bar"":" Quote(r.bar) ",""pct"":" r.pct ",""act"":" Quote(r.act) ",""key"":" Quote(NiceKey(r.key)) "}"
    return "[" t "]"
}
