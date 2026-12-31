#Requires AutoHotkey v1.1.33+
; Your own pictures: over the game, and behind the settings. They are copied to files\pictures, and only the
; name of the copy is saved, so share codes never contain a path of this PC.

global Images := {}      ; loaded pictures by file name, 0 = could not be read

PicPath(name) {
    return A_ScriptDir "\files\pictures\" name
}
Picture(name) {
    if !Images.HasKey(name) {
        GdiStart(), img := w := h := 0
        if (FileExist(PicPath(name)) && !DllCall("gdiplus\GdipLoadImageFromFile", "wstr", PicPath(name), "ptr*", img))
            DllCall("gdiplus\GdipGetImageWidth", "ptr", img, "uint*", w), DllCall("gdiplus\GdipGetImageHeight", "ptr", img, "uint*", h)
        Images[name] := w && h ? {ptr: img, w: w, h: h} : 0
    }
    return Images[name]
}
; Asks for a picture and copies it. "" when nothing usable was chosen.
PicChoose() {
    Gui MoMenu:+OwnDialogs
    FileSelectFile path, 1,, Choose a picture, Pictures (*.png; *.jpg; *.jpeg; *.bmp; *.gif)
    if (ErrorLevel || path = "")
        return ""
    if ((name := PicCopy(path)) = "")
        MsgBox 48, MightyOmegaCombatVisualizer, This picture cannot be used.
    return name
}
PicCopy(path) {
    SplitPath path,,, ext
    name := Clean("MenuFile", "pic_" A_Now A_MSec "." ext)
    if (name = "")
        return ""
    FileCreateDir % PicPath("")
    FileCopy %path%, % PicPath(name)
    if (!ErrorLevel && Picture(name))
        return name
    FileDelete % PicPath(name)
    return ""
}
; Takes the picture out of this setting. The copy goes to the recycle bin, unless another setting or profile has it.
PicDrop(id) {
    name := Opt[id], SetOpt(id, "")
    if (name = "")
        return
    for i, prof in ProfileList() {
        FileRead text, % ProfileFile(prof)
        if InStr(text, name)
            return
    }
    for i, look in ThemeList()
        if (ThemeRead(look).MenuFile = name || ThemeRead(look).Frame = name)
            return
    if (img := Images[name])
        DllCall("gdiplus\GdipDisposeImage", "ptr", img.ptr)
    Images.Delete(name)
    FileRecycle % PicPath(name)
}
; i = number of the picture
EditPics(what, i) {
    if (what = "picMenu" && (name := PicChoose()) != "")
        PicDrop("MenuFile"), SetOpt("MenuFile", name)
    else if (what = "picMenuDel")
        PicDrop("MenuFile")
    else if (what = "picAdd") {
        Loop % PICS
            if (Opt["Pic" A_Index "File"] = "") {
                if ((name := PicChoose()) != "")
                    SetOpt("Pic" A_Index "File", name), SetOpt("Pic" A_Index "Show", 1), PicMiddle(A_Index)
                break
            }
    } else if (what = "picDel" && Defs.HasKey("Pic" i "File"))
        PicDrop("Pic" i "File")
    else if (what = "picMid" && Defs.HasKey("Pic" i "File"))
        PicMiddle(i)
    Settings.Push()
}
; Places count from the hotbar's corner, which is 346 left of and 439 below the middle of a 1080 pixel high window.
PicMiddle(i) {
    if !(img := Picture(Opt["Pic" i "File"]))
        return
    w := Opt["Pic" i "W"]
    SetOpt("Pic" i "X", 346 - w / 2), SetOpt("Pic" i "Y", -439 - w * img.h / img.w / 2)
}
