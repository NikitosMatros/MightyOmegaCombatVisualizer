#Requires AutoHotkey v1.1.33+
; Fighting: block comes first, the combo finisher, FM1 / FM2 on one key, and macros that stop when you are hit.

global BlockKey := "f"         ; the real key that blocks, "" when F does something else
global Blocking := false       ; it is down now, so the macro keeps its hands off
global FinM := NewMacro("finisher"), FmM := [NewMacro("FM1"), NewMacro("FM2")]
global Extra := [FinM, FmM[1], FmM[2]]      ; they run like the user's macros, but block does not stop them

FindBlockKey() {
    BlockKey := Acts.Block.key != "" ? Acts.Block.key : "f"
    if (Acts.Block.key = "") {
        for i, act in Actions
            if (act.key = "f")
                BlockKey := ""
        for i, m in Macros
            if (m.on && m.key = "f" && m.key2 = "")
                BlockKey := ""
    }
}
BlockTick(active) {
    was := Blocking, Blocking := active && Opt.BlockFirst && IsDown(BlockKey)
    if Blocking {
        HoldM1.Lift(), HoldQ.Lift()
        for i, m in Macros
            if (m.running && !UsesBlockKey(m))
                m.again := m.mode = 1, MacroStop(m)
    } else if was
        for i, m in Macros {
            if (m.again && active && m.on && IsDown(m.key) && (m.key2 = "" || IsDown(m.key2)))
                MacroStart(m)
            m.again := false
        }
}
UsesBlockKey(m) {
    return BlockKey != "" && (m.key = BlockKey || m.key2 = BlockKey)
}

; ---------- combo finisher ----------

; Time for the next M1, and enough of them were done.
FinDue(now) {
    return Opt.FinOn && HoldM1.n >= Opt.FinHits && now >= HoldM1.last + Tip.m1Gap
}
; False when no skill is ready: then M1 just goes on, and the count starts again.
FinStart() {
    HoldM1.n := 0
    if Opt.FinKind {
        slots := CleanStep("ready", Opt.FinSlots).arg, slot := slots = "" ? "" : ReadySlot(slots)
        if (slot = "")
            return false
        steps := [{do: "tap", arg: slot}, {do: "wait", arg: 100}, {do: "tap", arg: "LButton"}]
    } else
        steps := [{do: "tap", arg: "RButton"}]
    back := SubStr(CleanStep("ready", Opt.FinBack).arg, 1, 1)
    if (back != "")
        steps.Push({do: "wait", arg: 50}, {do: "tap", arg: back})
    HoldM1.Lift(), FinM.steps := steps, MacroStart(FinM)
    return true
}

; ---------- FM1 / FM2 ----------

FmDown(n) {
    m := FmM[n], was := m.last, m.last := NowMs()
    if (m.last - was < 1100 || FmM[1].running || FmM[2].running || SkillM.running)       ; keyboard auto-repeat, or still busy
        return
    MacroStop(FinM), wait := Max(Opt.CounterMs, LiftM1())
    click := {do: "tap", arg: n = 1 ? "LButton" : "RButton"}
    if (IsDown(BlockKey) || Held.HasKey("f"))  ; already blocking: that stays as it is
        m.steps := [{do: "wait", arg: wait}, click]
    else
        m.steps := [{do: "down", arg: "f"}, {do: "wait", arg: wait}, click, {do: "up", arg: "f"}]
    MacroStart(m)
}

; Before a click of its own: the game needs to see the left button up first. Returns how long that takes.
LiftM1() {
    if !(HoldM1.down || IsDown("LButton"))
        return 0
    HoldM1.down := true, HoldM1.Lift()
    return 20
}

; ---------- stop when hit ----------

; After every look at the screen. One odd reading does nothing, two in a row count.
HitTick() {
    if (Hp < 0)
        return
    for i, m in Macros {
        if (!m.running || !m.hit)
            continue
        m.top := Max(m.top, Hp), m.hits := (m.top - Hp) * 100 >= m.hit - 0.01 ? m.hits + 1 : 0
        if (m.hits >= 2)
            MacroStop(m), Note("hit: " m.name " stopped")
    }
}
