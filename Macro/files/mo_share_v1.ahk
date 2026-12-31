#Requires AutoHotkey v1.1.33+
; Share codes: a macro or a whole profile as text to paste in a chat.
; MO1-checksum-base64. Inside is one line per thing: "macro" or "profile name", then "o id value" (option),
; "k id key", "m macro", "r rule", with tabs between. All of it goes through the same checks as the ini file.

global Share := ""      ; what the settings page says about the last code

ShareEdit(what, id) {
    if (what = "codeMacro") {
        if !Macros[id]
            return
        Clipboard := MakeCode("macro`nm`t" MacroLine(Macros[id])), Share := "Code of " Macros[id].name " copied. Paste it in a chat."
    } else if (what = "codeProf") {
        if ((name := ProfileList()[id]) = "")
            return
        code := MakeCode(ProfileText(name)), Clipboard := code
        Share := "Code of " name " copied. " (StrLen(code) > 1900 ? "It is long: Discord may send it as a file." : "Paste it in a chat.")
    } else
        Share := ReadCode(Clipboard)
    Settings.Push()
}

; Only what differs from the defaults. The keys and settings that all profiles share stay out of it.
ProfileText(name) {
    file := ProfileFile(name), text := "profile`t" name
    for id, d in Defs {
        if (SharedSec(d.sec) || d.kind = "file")
            continue
        val := Clean(id, ReadOpt(file, id))
        if !(val == d.val)
            text .= "`no`t" id "`t" val
    }
    for i, act in Actions {
        IniRead key, %file%, Keys, % act.id, ERROR
        if (key != "ERROR" && key != act.normal && !SharedKey(act.id))
            text .= "`nk`t" act.id "`t" key
    }
    for i, sec in ["Macros", "Rules"]
        Loop 50 {
            IniRead line, %file%, %sec%, %A_Index%, %A_Space%
            if (line = "")
                break
            text .= i = 1 ? "`nm`t" MacroLine(MacroFrom(line)) : "`nr`t" RuleLine(RuleFrom(line))
        }
    return text
}
SharedKey(id) {
    return id = "Settings" || id = "Pause" || id = "NextProfile"
}

; Takes the first code out of any text. Returns what happened, in words.
ReadCode(text) {
    if !RegExMatch(text, "MO1-([0-9a-f]{8})-([A-Za-z0-9+/=]+)", m)
        return "There is no code on the clipboard. Copy the whole code first."
    text := FromBase64(m2)
    if (text = "" || Checksum(text) != m1)
        return "This code is damaged or not complete. Nothing was changed."
    lines := StrSplit(text, "`n"), head := StrSplit(lines.RemoveAt(1), "`t")
    if (head[1] = "macro")
        return AddMacro(MacroFrom(SubStr(lines[1], 3)))
    if (head[1] = "profile")
        return AddProfile(head[2], lines)
    return "This code is from a newer version. Update the macro first."
}
AddMacro(m) {
    if (Macros.Length() >= 50)
        return "You already have 50 macros. Delete one first."
    if (note := KeyTaken(m.key, m.key2))
        m.key := m.key2 := ""
    Macros.Push(m), SaveMacros()
    return "Added macro " m.name ". " (m.key = "" ? (note ? "Its key is already in use, so pick another one." : "Now pick a key for it.") : "")
}
KeyTaken(key, key2) {
    if (key = "")
        return false
    for i, m in Macros
        if ((m.key = key && m.key2 = key2) || (key2 != "" && m.key = key2 && m.key2 = key))
            return true
    if (key2 != "")       ; two keys together keep their normal jobs
        return false
    for i, act in Actions
        if (act.key = key)
            return true
    return key = "LButton" && UsesRealM1()
}
AddProfile(name, lines) {
    if ((name := CleanName(name)) = "")
        name := "Imported"
    stem := SubStr(name, 1, 34), n := 1
    while FileExist(ProfileFile(name))
        n += 1, name := stem " " n
    file := ProfileFile(name), macroN := ruleN := 0
    FileCreateDir %A_ScriptDir%\files\profiles
    FileAppend,, %file%, UTF-16
    if ErrorLevel
        return "The profile could not be saved."
    for i, line in lines {
        part := StrSplit(line, "`t"), do := part[1], id := part[2], val := part[3]
        if (do = "o" && Defs.HasKey(id) && !SharedSec(Defs[id].sec) && Defs[id].kind != "file") {
            val := Clean(id, val)
            IniWrite %val%, %file%, % Defs[id].sec, %id%
        } else if (do = "k" && Acts.HasKey(id) && !SharedKey(id) && (val = "" || GetKeyVK(val)))
            IniWrite %val%, %file%, Keys, %id%
        else if (do = "m" && macroN < 50) {
            macroN += 1, val := MacroLine(MacroFrom(SubStr(line, 3)))
            IniWrite %val%, %file%, Macros, %macroN%
        } else if (do = "r" && ruleN < 30) {
            ruleN += 1, val := RuleLine(RuleFrom(SubStr(line, 3)))
            IniWrite %val%, %file%, Rules, %ruleN%
        }
    }
    return "Added profile " name ". Click Use on the Profiles page to switch to it."
}

MakeCode(text) {
    return "MO1-" Checksum(text) "-" ToBase64(text)
}
Checksum(text) {
    size := StrPut(text, "UTF-8") - 1, VarSetCapacity(data, size + 1, 0), StrPut(text, &data, "UTF-8")
    return Format("{:08x}", DllCall("ntdll\RtlComputeCrc32", "uint", 0, "ptr", &data, "uint", size, "uint"))
}
ToBase64(text) {
    size := StrPut(text, "UTF-8") - 1, VarSetCapacity(data, size + 1, 0), StrPut(text, &data, "UTF-8")
    DllCall("crypt32\CryptBinaryToStringW", "ptr", &data, "uint", size, "uint", 0x40000001, "ptr", 0, "uint*", n)
    VarSetCapacity(code, n * 2 + 2, 0), DllCall("crypt32\CryptBinaryToStringW", "ptr", &data, "uint", size, "uint", 0x40000001, "ptr", &code, "uint*", n)
    return StrGet(&code, "UTF-16")
}
FromBase64(code) {
    if (code = "" || StrLen(code) > 400000 || !DllCall("crypt32\CryptStringToBinaryW", "wstr", code, "uint", 0, "uint", 1, "ptr", 0, "uint*", n, "ptr", 0, "ptr", 0))
        return ""
    VarSetCapacity(data, n + 1, 0), DllCall("crypt32\CryptStringToBinaryW", "wstr", code, "uint", 0, "uint", 1, "ptr", &data, "uint*", n, "ptr", 0, "ptr", 0)
    return StrGet(&data, n, "UTF-8")
}
