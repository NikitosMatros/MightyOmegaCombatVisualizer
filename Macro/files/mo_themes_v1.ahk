#Requires AutoHotkey v1.1.33+
; Themes: one file per theme in files\themes. A theme holds every colour, font and picture of the menu and of the display in
; game, but no sizes, places, keys or features. The built-in one cannot be changed, only copied.

global BUILTIN := ["MIGHTY OMEGA"]
global ThemeCache := {}
Def("Theme", "Menu", "MIGHTY OMEGA", "text"), Def("MenuBack", "Menu", "101217", "color"), Def("MenuCard", "Menu", "1B1F26", "color")
Def("MenuButton", "Menu", "282E38", "color"), Def("MenuField", "Menu", "101319", "color"), Def("MenuText", "Menu", "F6F4EE", "color")
Def("MenuDim", "Menu", "A6AEBB", "color"), Def("MenuFont", "Menu", "Segoe UI", "text")
Def("Frame", "Menu", "", "file"), Def("FrameCut", "Menu", 20, "int", 1, 200), Def("Gradient", "Menu", 0, "bool")
; Each bar in game fades from its "Brush" colour on the left to its normal one.
Def("BrushHp", "Menu", "FF8843", "color"), Def("BrushSt", "Menu", "57BFEF", "color"), Def("BrushFood", "Menu", "EFA045", "color")

ThemeIds() {
    static ids := ""
    if !ids {
        ids := ["Accent", "MenuBack", "MenuCard", "MenuButton", "MenuField", "MenuText", "MenuDim", "MenuFont", "MenuFile", "MenuTint", "Frame", "FrameCut", "Gradient", "BrushHp", "BrushSt", "BrushFood"
            , "Font", "Bold", "TextColor"]
        for i, p in Parts
            if !p.pic {
                ids.Push(p.id "Color")
                if (p.color2 != "")
                    ids.Push(p.id "Color2")
            }
    }
    return ids
}
ThemeFile(name) {
    return A_ScriptDir "\files\themes\" name ".ini"
}
ThemeLocked(name) {
    for i, other in BUILTIN
        if (other = name)
            return true
    return false
}
ThemeList() {
    list := BUILTIN.Clone()
    Loop Files, %A_ScriptDir%\files\themes\*.ini
        if !ThemeLocked(name := SubStr(A_LoopFileName, 1, -4))
            list.Push(name)
    return list
}
ThemeThere(name) {
    return name != "" && (ThemeLocked(name) || FileExist(ThemeFile(name)))
}
; What the file does not say, or says wrong, is the default.
ThemeRead(name) {
    if !ThemeCache.HasKey(name) {
        vals := {}, file := ThemeFile(name)
        for i, id in ThemeIds() {
            IniRead saved, %file%, Theme, %id%, % Defs[id].val = "" ? A_Space : Defs[id].val
            vals[id] := Clean(id, saved)
        }
        ThemeCache[name] := vals
    }
    return ThemeCache[name]
}
ThemeUse(name) {
    if !ThemeThere(name)
        return
    for id, val in ThemeRead(name)
        SetOpt(id, val)
    SetOpt("Theme", name)
}
ThemeSave(name) {
    file := ThemeFile(name)
    FileCreateDir %A_ScriptDir%\files\themes
    if !FileExist(file)
        FileAppend,, %file%, UTF-16
    for i, id in ThemeIds() {
        val := Opt[id]
        IniWrite %val%, %file%, Theme, %id%
    }
    ThemeCache.Delete(name)
}
ThemeChanged() {
    if !ThemeThere(Opt.Theme)
        return true
    for id, val in ThemeRead(Opt.Theme)
        if !(val = Opt[id])
            return true
    return false
}
EditTheme(what, name, val) {
    own := name != "" && !ThemeLocked(name) && ThemeThere(name)
    if (what = "themeUse")
        ThemeUse(name)
    else if (what = "themeColors") {      ; a colour scheme: only the menu, not the display
        val := StrSplit(val, ",")
        for i, id in ["Accent", "MenuBack", "MenuCard", "MenuButton", "MenuField", "MenuText", "MenuDim"]
            if (val[i] != "")
                SetOpt(id, val[i])
    } else if (what = "themeNew") {      ; the look of this moment
        n := 1
        while ThemeThere("My theme " n)
            n += 1
        ThemeSave("My theme " n), SetOpt("Theme", "My theme " n)
    } else if (what = "themeSave" && own)
        ThemeSave(name)
    else if (what = "themeName" && own) {
        to := CleanName(val)
        if (to != "" && !(to == name) && !ThemeLocked(to)) {
            FileMove % ThemeFile(name), % ThemeFile(to)      ; never over another theme
            if (!ErrorLevel && Opt.Theme = name)
                SetOpt("Theme", to)
            ThemeCache := {}
        }
    } else if (what = "themeDel" && own) {
        FileRecycle % ThemeFile(name)
        ThemeCache := {}
        if (Opt.Theme = name)
            ThemeUse(BUILTIN[1])
    } else if (what = "themeDir") {
        FileCreateDir %A_ScriptDir%\files\themes
        Run explorer.exe "%A_ScriptDir%\files\themes"
    } else if (what = "themeFrame" && (pic := PicChoose()) != "")
        PicDrop("Frame"), SetOpt("Frame", pic)
    else if (what = "themeFrameDel")
        PicDrop("Frame")
    Settings.Push()
}
ThemesJson() {
    t := ""
    for i, name in ThemeList() {
        t .= (i > 1 ? "," : "") "{""name"":" Quote(name) ",""own"":" (ThemeLocked(name) ? 0 : 1) ",""v"":{"
        for id, val in ThemeRead(name)
            t .= Quote(id) ":" Quote(val) ","
        t := RTrim(t, ",") "}}"
    }
    return "[" t "]"
}

; ---------- counters at the crosshair ----------

global Locked := {on: false, turn: 0}
Def("AimLock", "Look", 1, "bool")
; What was never changed looks like Mighty Omega.
for id, val in ThemeRead(BUILTIN[1])
    Defs[id].val := val, Opt[id] := Clean(id, ReadOpt(OptFile(Defs[id].sec), id))
ThemeFix()
; A profile or code can name a theme that is not here (any more).
ThemeFix() {
    if !ThemeThere(Opt.Theme)
        ThemeUse(BUILTIN[1])
}

; Shift lock keeps the pointer in the middle of the window. It has to stay there for a moment, so that moving across does not count.
LockTick(x, y, w, h, now) {
    MouseGetPos mx, my
    mid := Abs(mx - x - w / 2) <= h * 0.02 && Abs(my - y - h / 2) <= h * 0.04
    if (mid = Locked.on)
        Locked.turn := now
    else if (now - Locked.turn > 250)
        Locked.on := mid, Locked.turn := now
}
