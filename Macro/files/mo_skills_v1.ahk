#Requires AutoHotkey v1.1.33+
; Skills: a slot key also uses the skill, goes back to the fighting style, and does nothing while it is on cooldown.

Def("SkillUse", "Features", 0, "bool"), Def("SkillBack", "Features", 0, "bool"), Def("SkillSkip", "Features", 0, "bool")
Def("SkillSlots", "Features", "234567890", "text"), Def("StyleSlot", "Features", 1, "int", 0, 9), Def("StaySlots", "Features", "", "text")     ; StaySlots = never go back after these
Def("UseMs", "Timing", 40, "int", 0, 2000), Def("BackMs", "Timing", 90, "int", 0, 5000)
global SkillM := NewMacro("skill")
global Skill := {back: "", next: "", last: {}}       ; back = the way back to the style that is still to come, next = pressed while busy
Extra.Push(SkillM)

IsSkillSlot(slot) {
    return (Opt.SkillUse || Opt.SkillBack || Opt.SkillSkip) && StrLen(slot) = 1 && InStr("0123456789", slot) && InStr(Opt.SkillSlots, slot) && slot != Opt.StyleSlot
}
; The number keys themselves, except those that already do something else.
BindSkills() {
    taken := {}
    for i, name in Bound
        taken[name] := true
    Loop 10 {
        slot := A_Index - 1
        if (IsSkillSlot(slot) && !taken["*" slot])
            Bind("*" slot, Func("SkillDown").Bind(slot)), Bind("*" slot " up", Func("SkillUp").Bind(slot))
    }
}
SkillUp(slot) {
    Skill.last.Delete(slot)
}
SkillDown(slot) {
    now := NowMs(), was := Skill.last.HasKey(slot) ? Skill.last[slot] : -1000000000.0, Skill.last[slot] := now
    if (now - was < 1100)      ; keyboard auto-repeat
        return
    if SkillBusy()
        Skill.next := slot
    else
        SkillFire(slot, now)
}
SkillBusy() {
    return SkillM.running || FmM[1].running || FmM[2].running
}
SkillFire(slot, now) {
    left := SkillLeft(slot), here := SlotInHand() = slot, use := Opt.SkillUse && left = 0 && !Blocking
    if (Opt.SkillSkip && left != 0 && !here) {
        Note("skill " slot (left > 0 ? " " Format("{:.1f}", left / 1000) " s" : " not ready"))
        return
    }
    MacroStop(FinM), Skill.back := "", wait := Opt.UseMs
    SkillM.steps := use && here ? [] : [{do: "tap", arg: slot}]      ; one more press would put it away
    if use
        wait := Max(wait, LiftM1()), SkillM.steps.Push({do: "wait", arg: wait}, {do: "tap", arg: "LButton"})
    ; Without auto use you click yourself, so the way back starts when the cooldown does.
    if (Opt.SkillBack && !InStr(Opt.StaySlots, slot) && left = 0 && !Blocking && (use || !here))
        Skill.back := {slot: slot, from: now, at: use ? now + wait + 100 + Opt.BackMs : 0, until: now + 15000}
    MacroStart(SkillM)
}
; True while the macro is about to change the slot, so M1 has to wait.
SkillTick(now) {
    if (Skill.next != "") {
        if !SkillBusy()
            slot := Skill.next, Skill.next := "", SkillFire(slot, now)
        return true
    }
    if !(b := Skill.back)
        return false
    if (now > b.until) {
        Skill.back := ""
        return false
    }
    if !b.at {
        if (SkillLeft(b.slot) != 0)
            b.at := now + Opt.BackMs
        return false
    }
    ; Pressing the style's key while it is selected would put it away, so this needs a fresh look at the hotbar.
    if (now < b.at || SkillM.running || (Views[WinActive(GAME)].seen < b.from + 100 && now < b.at + 200))
        return true
    Skill.back := "", here := SlotInHand()
    if (here != "" && here != b.slot)      ; you took something else in the meantime: that stays
        return false
    if (here != Opt.StyleSlot)
        SkillM.steps := [{do: "tap", arg: Opt.StyleSlot}], MacroStart(SkillM)
    return true
}
; The quickswap key: your style, whatever is selected now. Pressing its slot again would put it away.
StyleNow() {
    static last := -1000000000.0
    was := last, last := NowMs()
    if (last - was < 300)      ; keyboard auto-repeat
        return
    Skill.back := Skill.next := ""
    if (!SkillM.running && SlotInHand() != Opt.StyleSlot)
        SkillM.steps := [{do: "tap", arg: Opt.StyleSlot}], MacroStart(SkillM)
}
; Milliseconds of cooldown left, -1 = on cooldown but not measured yet. 0 also when the hotbar cannot be read.
SkillLeft(slot) {
    view := Views[WinActive(GAME)]
    for i, key in view.keys
        if (Mod(key, 10) = slot)
            return view.cds[i].Left(NowMs())
    return 0
}
; The key of the selected slot, "" when none is or it cannot be read.
SlotInHand() {
    view := Views[WinActive(GAME)]
    return view.keys && view.equipped ? Mod(view.keys[view.equipped], 10) : ""
}
