#Requires AutoHotkey v1.1.33+
; Profiles: each one is a full set of settings in its own file. "Main" is mo_macro.ini, the others are in "profiles".
; The keys for the settings, pause and next profile are always the ones of Main, so they work in every profile.

global Profile := "Main"

ProfileFile(name) {
    return name = "Main" ? BASE : A_ScriptDir "\files\profiles\" name ".ini"
}
; The file to start with: the profile that was used last.
StartProfile() {
    IniRead name, %BASE%, Profile, Last, Main
    Profile := name != "" && FileExist(ProfileFile(name)) ? name : "Main"
    return ProfileFile(Profile)
}
ProfileList() {
    list := ["Main"]
    Loop Files, %A_ScriptDir%\files\profiles\*.ini
        list.Push(SubStr(A_LoopFileName, 1, -4))
    return list
}
UseProfile(name) {
    if (Rec.on || (name != "Main" && !FileExist(ProfileFile(name))))
        return
    ReleaseHeld(), ResetRules(), Profile := name, INI := ProfileFile(name)
    IniWrite %name%, %BASE%, Profile, Last
    for id, d in Defs
        Opt[id] := Clean(id, ReadOpt(OptFile(d.sec), id))
    ThemeFix(), OptChanged("Fm1HitMs"), Hud.stale := true, LoadKeys()
    Macros := [], LoadMacros(), Rules := [], LoadRules()
    BindKeys(), Note("profile " name), Settings.Push()
}
NextProfile() {
    list := ProfileList(), at := 1
    for i, name in list
        if (name = Profile)
            at := i
    UseProfile(list[Mod(at, list.Length()) + 1])
}
; A name that Windows takes as a file name, "" when nothing is left.
CleanName(name) {
    name := SubStr(Trim(RegExReplace(name, "[[:cntrl:]\\/:*?""<>|]"), " ."), 1, 40), name := Trim(name, " .")
    return RegExMatch(name, "i)^(main|con|prn|aux|nul|com\d|lpt\d)(\.|$)") ? "" : name
}
EditProfile(what, id, val) {
    list := ProfileList()
    if (what = "profUse")
        UseProfile(list[id])
    else if (what = "profNew") {       ; a copy of the one in use
        n := 2
        while FileExist(ProfileFile("Profile " n))
            n += 1
        name := "Profile " n, file := ProfileFile(name)
        FileCreateDir %A_ScriptDir%\files\profiles
        FileCopy %INI%, %file%
        if ErrorLevel
            FileAppend,, %file%, UTF-16
        IniDelete %file%, Profile
        IniDelete %file%, Guard
        IniDelete %file%, Party
        UseProfile(name)
    } else if (what = "profName" && id > 1 && (name := list[id])) {
        to := CleanName(val)
        if (to != "" && !(to == name)) {
            FileMove % ProfileFile(name), % ProfileFile(to)      ; never over another profile
            if (!ErrorLevel && name = Profile) {
                Profile := to, INI := ProfileFile(to)
                IniWrite %to%, %BASE%, Profile, Last
            }
        }
    } else if (what = "profDel" && id > 1 && (name := list[id])) {
        if (name = Profile)
            UseProfile("Main")
        FileRecycle % ProfileFile(name)
    }
    PushMenu()
}
ProfilesJson() {
    t := ""
    for i, name in ProfileList()
        t .= (i > 1 ? "," : "") Quote(name)
    return "[" t "]"
}
