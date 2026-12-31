#Requires AutoHotkey v1.1.33+
; Everything you can see of the macro: the options, the parts on the screen and the settings window.

; The parts on the screen. x, y = place next to the hotbar's top left corner (for Mouse: next to the pointer, for Aim: next to the middle, for Party: in the game window),
; in pixels of a 1080 pixel high game window, like all sizes. sample = the longest text, it sets the width.
global Parts := [{id: "Hp", name: "HP bar", x: 0, y: -88, w: 339, h: 24, size: 11, color: "52E1A1", color2: "FF5D52", label: "HP"}
    , {id: "St", name: "Stamina bar", x: 346, y: -88, w: 339, h: 24, size: 11, color: "54BFFF", color2: "FFC34E", label: "ST", draw: "Hp"}
    , {id: "Fm1", name: "FM1 cooldown", x: 0, y: -58, w: 339, h: 22, size: 11, color: "74E9B0", color2: "FFB958", label: "FM1"}
    , {id: "Fm2", name: "FM2 cooldown", x: 346, y: -58, w: 339, h: 22, size: 11, color: "74E9B0", color2: "FFB958", label: "FM2", draw: "Fm1"}
    , {id: "Cd", name: "Skill cooldowns", x: 0, y: -30, size: 12, color: "74E9B0", color2: "FFB958", label: "ready"}
    , {id: "State", name: "Paused sign", x: 0, y: -120, size: 12, color: "FF8156", label: "PAUSED", draw: "Mouse"}
    , {id: "Hungry", name: "Hunger warning", x: 0, y: -152, size: 12, color: "FFB958", label: "HUNGRY", draw: "Mouse"}
    , {id: "Sweat", name: "Sweat warning", x: 150, y: -152, size: 12, color: "6BCBFF", label: "SWEATING", draw: "Mouse"}
    , {id: "Side", name: "Stamina next to you", x: 470, y: -640, w: 14, h: 230, size: 10, color: "54BFFF", color2: "FF5D52", label: ""}
    , {id: "SideHp", name: "HP next to you", x: 434, y: -640, w: 14, h: 230, size: 10, color: "52E1A1", color2: "FF5D52", label: "", draw: "Side"}
    , {id: "SideFood", name: "Hunger next to you", x: 506, y: -640, w: 14, h: 230, size: 10, color: "F0B03F", color2: "FF5D52", label: "", draw: "Side"}
    , {id: "Aim", name: "Counters at shift lock", x: 34, y: -22, size: 10, color: "74E9B0", color2: "FFB958", label: ""}
    , {id: "Mouse", name: "Text at the mouse", x: 20, y: 24, size: 10, color: "FFF9ED", label: "M1"}]
global PICS := 6      ; pictures over the game. They come first, so that the other parts lie on top of them.
Loop % PICS
    Parts.InsertAt(A_Index, {id: "Pic" A_Index, name: "Picture " A_Index, x: 196, y: -589, w: 300, size: 10, color: "FFFFFF", label: "", pic: true, draw: "Pic"}), Def("Pic" A_Index "File", "Pics", "", "file"), Def("Pic" A_Index "Alpha", "Pics", 100, "int", 5, 100)
for i, p in Parts {
    Def(p.id "Show", "Look", 0, "bool"), Def(p.id "Size", "Look", p.size, "int", 6, 60)
    Def(p.id "X", "Look", p.x, "int", -5000, 5000), Def(p.id "Y", "Look", p.y, "int", -5000, 5000)
    Def(p.id "Color", "Look", p.color, "color"), Def(p.id "Label", "Look", p.label, "text")
    if (p.color2 != "")
        Def(p.id "Color2", "Look", p.color2, "color")
    if p.w
        Def(p.id "W", "Look", p.w, "int", 8, 2000)
    if p.h
        Def(p.id "H", "Look", p.h, "int", 8, 2000)
}
Def("HudOn", "Look", 1, "bool"), Def("Font", "Look", "Bahnschrift", "text"), Def("Bold", "Look", 1, "bool")
Def("TextColor", "Look", "FFF9ED", "color")
Def("LowAt", "Look", 30, "int", 0, 100)
Def("Trail", "Look", 1, "bool"), Def("Decimals", "Look", 1, "int", 0, 2), Def("OffMs", "Look", 1000, "int", 0, 10000)
Def("SideFull", "Look", 1, "bool"), Def("SideRhythm", "Look", 0, "bool"), Def("SideNum", "Look", 1, "bool"), Def("Flash", "Look", 1, "bool")
Def("Accent", "Menu", "FF7145", "color"), Def("MenuFile", "Menu", "", "file"), Def("MenuTint", "Menu", 70, "int", 0, 95)
Def("Snow", "Menu", 0, "bool"), Def("Rainbow", "Menu", 0, "bool"), Def("Sparks", "Menu", 0, "bool")
OnMessage(0x201, "PartGrabbed"), OnMessage(0x232, "PartDropped"), OnMessage(0x100, "MenuKey")

; ---------- options ----------

; kind: int, bool, color, text, file (a picture in files\pictures). Values outside the limits or unreadable ones fall back to the default.
Def(id, sec, val, kind, low := 0, high := 0) {
    Defs[id] := {sec: sec, val: val, kind: kind, low: low, high: high}
    Opt[id] := Clean(id, ReadOpt(OptFile(sec), id))
}
ReadOpt(file, id) {      ; an empty default has to be given as a space, or the answer is "ERROR"
    d := Defs[id]
    IniRead saved, %file%, % d.sec, %id%, % d.val = "" ? A_Space : d.val
    return saved
}
OptFile(sec) {
    return SharedSec(sec) ? BASE : INI
}
SharedSec(sec) {      ; for all profiles together, and never part of a share code
    return sec = "Guard" || sec = "Party"
}
Clean(id, val) {
    d := Defs[id]
    if (d.kind = "int") {
        if val is not number
            return d.val
        return Min(Max(Round(val), d.low), d.high)
    }
    if (d.kind = "bool")
        return val = 1 ? 1 : val = 0 ? 0 : d.val
    if (d.kind = "color")
        return RegExMatch(val, "^[0-9A-Fa-f]{6}$") ? Format("{:U}", val) : d.val
    if (d.kind = "file")
        return RegExMatch(val, "i)^\w{1,30}\.(png|jpe?g|bmp|gif)$") ? val : ""
    return SubStr(RegExReplace(val, "[\r\n]"), 1, 40)
}
SetOpt(id, val) {
    val := Clean(id, val)
    if (val == Opt[id])
        return
    Opt[id] := val
    IniWrite %val%, % OptFile(Defs[id].sec), % Defs[id].sec, %id%
    OptChanged(id)
}

; ---------- drawing ----------

GdiStart() {
    static token := 0
    if token
        return
    DllCall("LoadLibrary", "str", "gdiplus")
    VarSetCapacity(si, 24, 0), NumPut(1, si, 0, "uint")
    DllCall("gdiplus\GdiplusStartup", "ptr*", token, "ptr", &si, "ptr", 0)
    ; Fonts in files\fonts work without being installed.
    DllCall("gdiplus\GdipNewPrivateFontCollection", "ptr*", own), Canvas.own := own
    Loop Files, %A_ScriptDir%\files\fonts\*.?tf
        DllCall("gdiplus\GdipPrivateAddFontFile", "ptr", own, "wstr", A_LoopFileLongPath)
}

; A picture with transparency that is shown as a window. All drawing is smooth (GDI+).
class Canvas {
    __New(w, h) {
        GdiStart(), this.shot := new Shot(w, h), this.w := w, this.h := h
        DllCall("gdiplus\GdipCreateFromHDC", "ptr", this.shot.dc, "ptr*", g), this.g := g
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", 4)
    }
    __Delete() {
        this.ReleaseFace()
        if this.brush
            DllCall("gdiplus\GdipDeleteBrush", "ptr", this.brush)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g)
    }
    Clear() {
        DllCall("gdiplus\GdipGraphicsClear", "ptr", this.g, "uint", 0)
    }
    ; One mutable brush per canvas. Straight fills and the tape marks need no path.
    Solid(color) {
        if !this.brush {
            DllCall("gdiplus\GdipCreateSolidFill", "uint", color, "ptr*", paint)
            this.brush := paint
        } else if (this.tint != color)
            DllCall("gdiplus\GdipSetSolidFillColor", "ptr", this.brush, "uint", color)
        this.tint := color
        return this.brush
    }
    Rect(x, y, w, h, color) {
        if (w > 0 && h > 0)
            DllCall("gdiplus\GdipFillRectangle", "ptr", this.g, "ptr", this.Solid(color), "float", x, "float", y, "float", w, "float", h)
    }
    Slash(x, y, w, h, color) {
        lean := h * 0.29
        VarSetCapacity(pts, 32)
        NumPut(x + lean, pts, 0, "float"), NumPut(y, pts, 4, "float")
        NumPut(x + lean + w, pts, 8, "float"), NumPut(y, pts, 12, "float")
        NumPut(x + w, pts, 16, "float"), NumPut(y + h, pts, 20, "float")
        NumPut(x, pts, 24, "float"), NumPut(y + h, pts, 28, "float")
        DllCall("gdiplus\GdipFillPolygon", "ptr", this.g, "ptr", this.Solid(color), "ptr", &pts, "int", 4, "int", 0)
    }
    Box(x, y, w, h, r, color) {
        if (w <= 0 || h <= 0)
            return
        d := Min(r * 2, w, h), paint := this.Solid(color)
        if (d < 1) {
            DllCall("gdiplus\GdipFillRectangle", "ptr", this.g, "ptr", paint, "float", x, "float", y, "float", w, "float", h)
            return
        }
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", path)
        for i, c in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
            DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", c[1], "float", c[2], "float", d, "float", d, "float", c[3], "float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "ptr", path)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", paint, "ptr", path)
        DllCall("gdiplus\GdipDeletePath", "ptr", path)
    }
    ; A white picture, stretched and coloured the way ImageColor3 does it in Roblox.
    Stamp(name, x, y, w, h, color) {
        if (!(img := Picture(name)) || w <= 0 || h <= 0)
            return
        VarSetCapacity(m, 100, 0), NumPut((color >> 16 & 255) / 255, m, 0, "float"), NumPut((color >> 8 & 255) / 255, m, 24, "float"), NumPut((color & 255) / 255, m, 48, "float"), NumPut((color >> 24 & 255) / 255, m, 72, "float"), NumPut(1, m, 96, "float")
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", attr), DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", attr, "int", 0, "int", 1, "ptr", &m, "ptr", 0, "int", 0)
        DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", attr, "int", 3, "uint", 0, "int", 0), DllCall("gdiplus\GdipSetInterpolationMode", "ptr", this.g, "int", 7)
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", this.g, "ptr", img.ptr, "float", x, "float", y, "float", w, "float", h, "float", 0, "float", 0, "float", img.w, "float", img.h, "int", 2, "ptr", attr, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", attr)
    }
    ; Fades between two colours: from the left to the right, or with up from the bottom to the top.
    Blend(x, y, w, h, from, to, up := false) {
        if (w <= 0 || h <= 0)
            return
        VarSetCapacity(a, 8, 0), VarSetCapacity(b, 8, 0)
        if up
            NumPut(y + h + 1, a, 4, "float"), NumPut(y - 1, b, 4, "float")
        else
            NumPut(x - 1, a, 0, "float"), NumPut(x + w + 1, b, 0, "float")
        DllCall("gdiplus\GdipCreateLineBrush", "ptr", &a, "ptr", &b, "uint", from, "uint", to, "int", 0, "ptr*", paint)
        DllCall("gdiplus\GdipFillRectangle", "ptr", this.g, "ptr", paint, "float", x, "float", y, "float", w, "float", h), DllCall("gdiplus\GdipDeleteBrush", "ptr", paint)
    }
    Image(img, w, h) {
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", this.g, "int", 7)
        DllCall("gdiplus\GdipDrawImageRect", "ptr", this.g, "ptr", img, "float", 0, "float", 0, "float", w, "float", h)
    }
    ; align: 0 left, 1 centre, 2 right. Outline floating text over the game.
    Text(text, x, y, w, h, size, color, align := 0) {
        if (text = "" || w <= 0)
            return
        font := this.Font(size)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", font.format, "int", align)
        static outline := [[-1, -1], [1, -1], [-1, 1], [1, 1], [-1, 0], [1, 0], [0, -1], [0, 1], [0, 0]]
        VarSetCapacity(rc, 16, 0), NumPut(w, rc, 8, "float"), NumPut(h, rc, 12, "float")
        for i, delta in outline {
            NumPut(x + delta[1], rc, 0, "float"), NumPut(y + delta[2] + size * 0.06, rc, 4, "float")
            paint := delta[1] || delta[2] ? 0xFF000000 : color
            DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", text, "int", -1, "ptr", font.font, "ptr", &rc, "ptr", font.format, "ptr", this.Solid(paint))
        }
    }
    Width(text, size) {
        font := this.Font(size), VarSetCapacity(rc, 16, 0), NumPut(4000, rc, 8, "float"), NumPut(400, rc, 12, "float"), VarSetCapacity(out, 16, 0)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", font.format, "int", 0)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.g, "wstr", text, "int", -1, "ptr", font.font, "ptr", &rc, "ptr", font.format, "ptr", &out, "ptr", 0, "ptr", 0)
        return Ceil(NumGet(out, 8, "float"))
    }
    ; Reuse the current typeface at frame rate and release it on a style or scale change.
    ReleaseFace() {
        if this.face {
            DllCall("gdiplus\GdipDeleteFont", "ptr", this.face.font)
            DllCall("gdiplus\GdipDeleteStringFormat", "ptr", this.face.format)
            this.face := ""
        }
    }
    Font(size) {
        key := Opt.Font "|" Opt.Bold "|" Round(size, 1)
        if (!this.face || this.face.key != key) {
            this.ReleaseFace()
            family := 0
            for i, name in [Opt.Font, "Segoe UI", "Arial"]
                if (!DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", name, "ptr", Canvas.own, "ptr*", family) || !DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", name, "ptr", 0, "ptr*", family))
                    break
            style := Opt.Bold ? 1 : 0
            if DllCall("gdiplus\GdipCreateFont", "ptr", family, "float", size, "int", style, "int", 2, "ptr*", font)     ; some fonts have no bold or no normal
                DllCall("gdiplus\GdipCreateFont", "ptr", family, "float", size, "int", !style, "int", 2, "ptr*", font)
            DllCall("gdiplus\GdipCreateStringFormat", "int", 0x5000, "int", 0, "ptr*", format)      ; one line, never cut off
            DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", format, "int", 1)
            DllCall("gdiplus\GdipDeleteFontFamily", "ptr", family)
            this.face := {key: key, font: font, format: format}
        }
        return this.face
    }
}
Rgb(id, alpha := 255) {
    hex := "0x" . Opt[id]
    return alpha << 24 | hex
}

; ---------- parts on the screen ----------

class PartWindow {      ; not "Part": names ignore case, a variable called part would replace the class
    at := "", key := "", shown := false, dragging := false, hidden := false, trail := -1, tHit := 0, tTrail := 0, alpha := 255

    __New(def) {
        this.id := def.id, name := "mo" def.id, this.draw := "Draw" (def.draw ? def.draw : def.id)
        Gui %name%:New, +AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x8000000 +E0x20 -DPIScale +Hwndhwnd, % "MO " def.id
        this.hwnd := hwnd
    }
    Get(name) {
        return Opt[this.id name]
    }
    Hide() {
        if this.shown
            DllCall("ShowWindow", "ptr", this.hwnd, "int", 0), this.shown := false, this.at := ""
    }
    ; x, y = the place it has with an offset of 0, on the screen; area = the game window. key = what it shows;
    ; it is only drawn again when that changes.
    Paint(x, y, w, h, k, area, key, data) {
        if this.dragging
            return
        this.ax := x, this.ay := y, this.k := k
        x := Round(x + this.Get("X") * k), y := Round(y + this.Get("Y") * k), w := Max(8, Round(w)), h := Max(8, Round(h))
        key .= "|" w "x" h
        if (key == this.key && x "," y = this.at)
            return
        if (key != this.key) {
            this.key := key
            if (!this.canvas || this.canvas.w != w || this.canvas.h != h)
                this.canvas := new Canvas(w, h)
            this.canvas.Clear(), Hud[this.draw](this, this.canvas, data)
            DllCall("gdiplus\GdipFlush", "ptr", this.canvas.g, "int", 1)
        }
        ; The macro reads the bars and the hotbar from the screen. A part on top of them is left out of screen
        ; pictures, so it cannot be mistaken for them (recordings do not show it there either).
        over := y + h > area.hotbar || (x < area.x + area.w * 0.35 && y < area.y + area.h * 0.35)
        if (over != this.hidden)
            this.hidden := over, DllCall("SetWindowDisplayAffinity", "ptr", this.hwnd, "uint", over ? 0x11 : 0)
        VarSetCapacity(pt, 8, 0), NumPut(x, pt, 0, "int"), NumPut(y, pt, 4, "int")
        VarSetCapacity(sz, 8, 0), NumPut(w, sz, 0, "int"), NumPut(h, sz, 4, "int"), VarSetCapacity(from, 8, 0)
        DllCall("UpdateLayeredWindow", "ptr", this.hwnd, "ptr", 0, "ptr", &pt, "ptr", &sz, "ptr", this.canvas.shot.dc, "ptr", &from, "uint", 0, "uint*", 0x1000000 | this.alpha << 16, "uint", 2)
        this.at := x "," y
        if !this.shown
            DllCall("ShowWindow", "ptr", this.hwnd, "int", 8), this.shown := true
    }
}

class Hud {
    static parts := "", moving := false, stale := true, look := 0

    Hide() {
        for id, p in this.parts
            p.Hide()
    }
    ; view "" = sample texts. slots = hotbar position inside the game window, if known.
    Update(area, slots, view, now) {
        if !this.parts {
            this.parts := {}
            for i, def in Parts
                this.parts[def.id] := new PartWindow(def)
        }
        if this.stale
            this.stale := false, this.look += 1      ; part of every key, so everything is drawn again
        k := area.h / 1080
        g := slots ? slots : {x0: area.w / 2 - 346 * k, pitch: 69.2 * k, w: 62 * k, top: area.h - 101 * k, n: 10}
        area.hotbar := area.y + g.top - 2
        for i, def in Parts {
            id := def.id, p := this.parts[id]
            if (p.Get("Show") && (Opt.HudOn || !view))
                this[def.pic ? "Pic" : id](p, view, now, g, area, k)
            else
                p.Hide()
        }
    }
    Put(p, g, area, k, w, h, key, data, lift := 0) {      ; lift = it stands this much higher, so that its bottom stays
        p.Paint(area.x + Round(g.x0), area.y + g.top - Round(lift), w, h, k, area, this.look " " Round(k, 3) " " key, data)
    }

    Hp(p, view, now, g, area, k) {
        this.Bar(p, view ? Hp : 0.72, view, now, g, area, k)
    }
    St(p, view, now, g, area, k) {
        this.Bar(p, view ? St : 0.9, view, now, g, area, k)
    }
    Bar(p, val, view, now, g, area, k) {
        w := p.Get("W") * k
        ; What was just lost stays visible for a moment, then shrinks away.
        if (!Opt.Trail || val < 0 || p.trail < val || !view)
            p.trail := val < 0 || view ? val : val + 0.1
        else if (val < p.val - 0.004)
            p.tHit := now
        else if (now - p.tHit > 350)
            p.trail := Max(val, p.trail - (now - p.tTrail) * 0.0006)
        p.val := val, p.tTrail := now
        text := val < 0 ? "--" : Round(val * 100) "%"
        h := p.Get("H") * k, more := h / 3
        this.Put(p, g, area, k, w, h + more, text " " Round(val * w) " " Round(p.trail * w), {val: val, trail: p.trail, text: text, k: k}, more)
    }
    DrawHp(p, c, d) {
        low := d.val >= 0 && d.val * 100 <= Opt.LowAt
        this.Brush(c, p.id = "Hp" ? [17 / 427, 392 / 427, 9 / 40, 22 / 40] : [15 / 420, 388 / 420, 7 / 30, 17 / 30], d.val, d.trail, Rgb("Brush" p.id), Rgb(p.id (low ? "Color2" : "Color")))
        this.BrushText(p.Get("Label"), d.text, c, Min(p.Get("Size") * d.k * 4 / 3, c.h * 0.5), d.k)
    }
    ; The game's own bar: grey ground, flat fill that fades, and the black brush frame over it. at = where the fill lies in the
    ; frame: left, width, top, height as parts of it.
    Brush(c, at, val, trail, from, to) {
        x := c.w * at[1], w := c.w * at[2], y := c.h * at[3], h := c.h * at[4], val := Max(0, val)
        c.Rect(x - c.w * 0.006, y, w + c.w * 0.012, h, 0xFF444444)
        if (trail > val)
            c.Rect(x, y, w * Min(1, trail), h, 0xB0FF3737)
        c.Blend(x, y, w * val, h, from, to), c.Stamp("mo_brush.png", 0, 0, c.w, c.h, 0xFF000000)
    }
    BrushText(label, text, c, size, k) {
        pad := c.w * 0.04 + 8 * k
        c.Text(label, pad, 0, c.w, c.h, size, Rgb("TextColor")), c.Text(text, 0, 0, c.w - pad, c.h, size, Rgb("TextColor"), 2)
    }
    Fm1(p, view, now, g, area, k) {
        this.Fm(p, view ? view.fm1 : "", now, "hit 3.2 / miss 11.2", g, area, k)
    }
    Fm2(p, view, now, g, area, k) {
        this.Fm(p, view ? view.fm2 : "", now, "ready", g, area, k)
    }
    Fm(p, cd, now, sample, g, area, k) {
        text := cd ? cd.Text(now) : sample, busy := cd ? cd.shown : sample != "ready"
        part := !busy ? 1 : !cd ? 0.3 : cd.live ? Min(1, (now - cd.tStart) / cd.miss) : 0, h := p.Get("H") * k, more := h * 0.18
        this.Put(p, g, area, k, p.Get("W") * k, h + more, busy " " text, {text: text, busy: busy, k: k, part: part}, more)
    }
    DrawFm1(p, c, d) {
        tone := Rgb(p.id (d.busy ? "Color2" : "Color"))
        this.Brush(c, [8 / 225, 207 / 225, 6 / 26, 16 / 26], d.part, 0, d.busy ? Rgb("BrushFood") : tone, tone)
        this.BrushText(p.Get("Label"), d.text, c, Min(p.Get("Size") * d.k * 4 / 3, c.h * 0.54), d.k)
    }
    ; Something to grab while things are moved with the mouse.
    Back(c, x, w, k) {
        if this.moving
            c.Box(x, 0, w, c.h, 8 * k, 0x8C141414)
    }

    ; Upright, to stand next to your character. The light line is where you start to sweat.
    Side(p, view, now, g, area, k) {
        val := view ? St : 0.6
        if (now - Tip.rhythmAt < 5000)
            p.called := true
        else if (val >= 1)
            p.called := false
        if (view && (val < 0 || (Opt.SideFull && val >= 1) || (Opt.SideRhythm && !p.called)))
            return p.Hide()
        this.Upright(p, val, g, area, k)
    }
    SideHp(p, view, now, g, area, k) {
        this.Beside(p, view, view ? Hp : 0.8, g, area, k)
    }
    SideFood(p, view, now, g, area, k) {
        this.Beside(p, view, view ? Food : 0.5, g, area, k)
    }
    Beside(p, view, val, g, area, k) {
        if (view && (val < 0 || (Opt.SideFull && val >= 1)))
            return p.Hide()
        this.Upright(p, val, g, area, k)
    }
    Upright(p, val, g, area, k) {
        size := p.Get("Size") * k * 4 / 3, foot := Opt.SideNum ? size * 1.5 : 0, w := p.Get("W") * k, h := p.Get("H") * k, rim := w * 9 / 22
        this.Put(p, g, area, k, Max(w + 2 * rim, foot * 2), h + foot, Round(val * h) " " Round(val * 100), {val: val, w: w, foot: foot, size: size, k: k, rim: rim})
    }
    ; The brush bar standing upright, its left end at the bottom.
    DrawSide(p, c, d) {
        h := c.h - d.foot, x := (c.w - d.w) / 2, top := h * 18 / 427, tall := h * 392 / 427, val := Max(0, d.val)
        low := d.val * 100 <= (p.id = "SideFood" ? Opt.HungryAt : Opt.LowAt), from := p.id = "Side" ? "BrushSt" : p.id = "SideHp" ? "BrushHp" : "BrushFood"
        c.Rect(x, top - h * 0.006, d.w, tall + h * 0.012, 0xFF444444), c.Blend(x, top + tall * (1 - val), d.w, tall * val, Rgb(from), Rgb(p.id (low ? "Color2" : "Color")), true)
        if (p.id = "Side")
            c.Rect(x, top + tall * (1 - Opt.SweatAt / 100), d.w, Max(1, Round(2 * d.k)), 0xD0FFFFFF)
        c.Stamp("mo_brush_up.png", x - d.rim, 0, d.w + 2 * d.rim, h, 0xFF000000)
        if d.foot
            c.Text(Round(d.val * 100), -20, h, c.w + 40, d.foot, d.size, Rgb("TextColor"), 1)
    }

    Hungry(p, view, now, g, area, k) {
        this.Alert(p, view, view ? Food : 0.2, g, area, k)
    }
    Sweat(p, view, now, g, area, k) {
        this.Alert(p, view, view ? St : 0.6, g, area, k)
    }
    Alert(p, view, val, g, area, k) {
        if (view && !(Warn[p.id].low && val >= 0))
            return p.Hide()
        this.Label(p, p.Get("Label") " " Round(val * 100) "%", area.x + Round(g.x0), area.y + g.top, area, k)
    }

    Pic(p, view, now, g, area, k) {
        name := Opt[p.id "File"], img := name = "" ? 0 : Picture(name)
        if !img
            return p.Hide()
        p.alpha := Round(Opt[p.id "Alpha"] * 2.55), w := p.Get("W") * k
        this.Put(p, g, area, k, w, Min(w * img.h / img.w, area.h * 2), name " " p.alpha, img.ptr)
    }
    DrawPic(p, c, img) {
        c.Image(img, c.w, c.h)
    }

    Cd(p, view, now, g, area, k) {
        num := "{:." Opt.Decimals "f}", key := g.n " ", cells := []
        if (view && !view.flash)
            view.flash := {}, view.was := {}
        Loop % g.n {
            if view {
                left := view.cds[A_Index].Left(now)
                ; Slots that never had a cooldown (food, weights) stay blank.
                text := left < 0 ? "..." : left > 0 ? Format(num, left / 1000) : view.cds[A_Index].total ? p.Get("Label") : ""
                if (view.was[A_Index] && !left)
                    view.flash[A_Index] := now
                view.was[A_Index] := left != 0, flash := Opt.Flash && !left && view.flash[A_Index] && now - view.flash[A_Index] < 500
            } else
                flash := false, left := Mod(A_Index, 2) * A_Index * 1234, text := left ? Format(num, left / 1000) : p.Get("Label")
            cells.Push({text: text, busy: left != 0, flash: flash}), key .= text (left != 0) flash ","
        }
        size := p.Get("Size") * k * 4 / 3
        this.Put(p, g, area, k, g.pitch * (g.n - 1) + g.w, size * 1.5, key, {cells: cells, pitch: g.pitch, w: g.w, size: size, k: k})
    }
    DrawCd(p, c, d) {
        for i, cell in d.cells {
            if (cell.text = "")
                continue
            x := Round((i - 1) * d.pitch), this.Back(c, x, d.w, d.k)
            tone := Rgb(cell.busy ? "CdColor2" : "CdColor")
            c.Stamp("mo_slot.png", x, 0, d.w, c.h, 0xFF363636)      ; a slot of the hotbar, red while it cools down
            if cell.busy
                c.Rect(x + d.w * 0.05, c.h * 0.09, d.w * 0.9, c.h * 0.82, 0x80B43535)
            if cell.flash
                c.Rect(x, 0, d.w, c.h, Rgb("CdColor", 140))
            if (cell.busy && cell.text = "...") {
                ; The duration is unknown. Keep the three dots visible even at a small scale.
                step := Min(d.w / 5, d.size * 0.48)
                Loop 3
                    c.Slash(x + d.w / 2 + step * (A_Index - 2.45), (c.h - step) / 2, step * 0.6, step, tone)
            } else
                c.Text(cell.text, x - 10, 0, d.w + 20, c.h, d.size, tone, 1)
        }
    }

    State(p, view, now, g, area, k) {
        if (view && !Paused)
            return p.Hide()
        this.Label(p, p.Get("Label"), area.x + Round(g.x0), area.y + g.top, area, k)
    }
    Mouse(p, view, now, g, area, k) {
        text := view ? TipText(now) : p.Get("Label") " 700 ms"
        if (text = "")
            return p.Hide()
        if view
            MouseGetPos x, y
        else
            x := area.x + area.w // 2, y := area.y + area.h // 2
        this.Label(p, text, x, y, area, k)
    }
    ; Both counters next to the crosshair.
    Aim(p, view, now, g, area, k) {
        if (view && Opt.AimLock && !Locked.on)
            return p.Hide()
        size := p.Get("Size") * k * 4 / 3, pad := 5 * k, rows := [], key := this.look " " Round(k, 3)
        for i, cd in view ? [view.fm1, view.fm2] : [{shown: true}, {shown: false}] {
            text := view ? cd.Text(now) : i = 1 ? "3.2 / 11.2" : "ready"
            text := StrReplace(StrReplace(StrReplace(text, " / miss ", " / "), "hit "), "on cooldown", "...")
            if !InStr(text, ",")
                text := StrReplace(text, "miss ")
            rows.Push({label: Opt["Fm" i "Label"], text: text, busy: cd.shown}), key .= "|" text cd.shown
        }
        if !this.ruler
            this.ruler := new Canvas(8, 8)
        if (p.sized != this.look " " Round(k, 3))      ; as wide as the longest text, so that it does not jump
            p.sized := this.look " " Round(k, 3), p.wide := Max(this.ruler.Width(Opt.Fm1Label, size), this.ruler.Width(Opt.Fm2Label, size)) + this.ruler.Width(" 88.8 / 88.8", size)
        p.Paint(area.x + area.w // 2, area.y + area.h // 2, p.wide + 2 * pad, size * 2.7 + 2 * k, k, area, key, {rows: rows, size: size, pad: pad, k: k})
    }
    DrawAim(p, c, d) {
        this.Back(c, 0, c.w, d.k), edge := d.k, h := (c.h - 2 * edge) / 2
        for i, row in d.rows
            c.Text(row.label, d.pad, edge + (i - 1) * h, c.w, h, d.size, Rgb("TextColor")), c.Text(row.text, 0, edge + (i - 1) * h, c.w - d.pad, h, d.size, Rgb(row.busy ? "AimColor2" : "AimColor"), 2)
    }
    ; A small box that fits its text.
    Label(p, text, x, y, area, k) {
        size := p.Get("Size") * k * 4 / 3, key := this.look " " Round(k, 3) " " text
        if (key != p.labelKey) {
            if !this.ruler
                this.ruler := new Canvas(8, 8)
            p.labelKey := key, p.lines := StrSplit(text, "`n"), p.wide := 0
            for i, line in p.lines
                p.wide := Max(p.wide, this.ruler.Width(line, size))
        }
        p.Paint(x, y, p.wide + (p.id = "Mouse" ? 10 : 44) * k, size * 1.4 * p.lines.Length() + 10 * k, k, area, key, {lines: p.lines, size: size, k: k})
    }
    DrawMouse(p, c, d) {
        edge := 2 * d.k
        this.Back(c, 0, c.w, d.k), h := (c.h - 2 * edge) / d.lines.Length()
        tone := Rgb(p.id "Color"), left := 5 * d.k
        if (p.id != "Mouse") {      ; the game's combat tag: a smear of paint
            dark := Opt[p.id "Color"], dark := "0x" dark, dark += 0
            c.Stamp("mo_smear.png", 0, 0, c.w, c.h, 0xFF000000 | Round((dark >> 16) * 0.7) << 16 | Round((dark >> 8 & 255) * 0.7) << 8 | Round((dark & 255) * 0.7))
            return c.Text(d.lines[1], 0, 0, c.w, c.h, d.size, Rgb("TextColor"), 1)
        }
        for i, line in d.lines
            c.Text(line, left, edge + (i - 1) * h, c.w - left, h, d.size, tone, 0)
    }

    Move(on) {
        this.moving := on, this.stale := true
        for id, p in this.parts {
            name := "mo" id
            Gui % name ":" (on ? "-" : "+") "E0x20"
        }
    }
    Find(hwnd) {
        for id, p in this.parts
            if (p.hwnd = hwnd)
                return p
    }
}
PartGrabbed(wp, lp, msg, hwnd) {
    if (Hud.moving && (p := Hud.Find(hwnd))) {
        p.dragging := true
        PostMessage 0xA1, 2,,, ahk_id %hwnd%      ; lets Windows drag it like a title bar
    }
}
PartDropped(wp, lp, msg, hwnd) {
    p := Hud.Find(hwnd)
    if (!p || !p.dragging)
        return
    VarSetCapacity(rc, 16, 0), DllCall("GetWindowRect", "ptr", hwnd, "ptr", &rc)
    p.dragging := false, p.at := ""
    SetOpt(p.id "X", (NumGet(rc, 0, "int") - p.ax) / p.k), SetOpt(p.id "Y", (NumGet(rc, 4, "int") - p.ay) / p.k)
    Settings.Push()
}

; ---------- settings window ----------

; The page itself is mo_menu.html. It calls MenuCall; Push() sends it everything it shows.
class Settings {
    static hwnd := 0, picking := ""

    IsOpen() {
        return this.hwnd && DllCall("IsWindowVisible", "ptr", this.hwnd)
    }
    Show() {
        global MenuPage
        if !this.hwnd
            this.Make()
        ThemeCache := {}      ; theme files may have been added or edited by hand
        this.Push()
        Gui MoMenu:Show, w780 h620, MightyOmegaCombatVisualizer
        try MenuPage.Document.parentWindow.shown()      ; not a second Push: drawing the page twice would flicker
    }
    Close() {
        global MenuPage
        Hud.Move(false), CheckOpen(false), Share := ""
        try MenuPage.Document.parentWindow.fx(0)       ; effects would cost time while you play
        Gui MoMenu:Hide
    }
    Make() {
        global MenuPage
        if !FileExist(A_ScriptDir "\files\mo_menu.html") {
            MsgBox 48, MightyOmegaCombatVisualizer, mo_menu.html is missing. It has to be in the "files" folder next to the macro.
            Exit
        }
        Loop Files, %A_ScriptDir%\files\fonts\*.?tf      ; for the page, only while the macro runs
            DllCall("gdi32\AddFontResourceExW", "wstr", A_LoopFileLongPath, "uint", 0x10, "ptr", 0)
        Gui MoMenu:New, -DPIScale +Hwndhwnd +LabelMoMenu -MaximizeBox, MightyOmegaCombatVisualizer
        Gui MoMenu:Margin, 0, 0
        Gui MoMenu:Color, 121418
        Gui MoMenu:Add, ActiveX, x0 y0 w780 h620 vMenuPage, Shell.Explorer
        this.hwnd := hwnd
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "uint", 20, "int*", 1, "uint", 4)     ; dark title bar
        MenuPage.Silent := true
        MenuPage.Navigate(A_ScriptDir "\files\mo_menu.html")
        while (MenuPage.ReadyState != 4 || MenuPage.Busy)
            Sleep 10
        MenuPage.Document.parentWindow.ahk := Func("MenuCall")
    }
    Push() {
        global MenuPage
        if this.hwnd
            MenuPage.Document.parentWindow.load(this.Json())
    }
    Json() {
        t := "{""opt"":{"
        for id, val in Opt
            t .= Quote(id) ":" Quote(val) ","
        t := RTrim(t, ",") "},""moving"":" (Hud.moving ? 1 : 0) ",""picking"":" Quote(this.picking) ",""features"":["
        for i, f in Features
            t .= "{""id"":" Quote(f.id) ",""name"":" Quote(f.name) ",""gap"":" Quote(f.gap) ",""note"":" Quote(f.note) ",""key"":" Quote(this.KeyName(Acts[f.id])) "},"
        t := RTrim(t, ",") "],""parts"":["
        for i, p in Parts
            t .= "{""id"":" Quote(p.id) ",""name"":" Quote(p.name) ",""box"":" (p.w ? 1 : 0) ",""two"":" (p.color2 != "" ? 1 : 0) ",""pic"":" (p.pic ? 1 : 0) "},"
        t := RTrim(t, ",") "],""keys"":["
        for i, act in Actions
            t .= "{""id"":" Quote(act.id) ",""name"":" Quote(act.name) ",""group"":" Quote(act.group) ",""key"":" Quote(this.KeyName(act)) ",""game"":" Quote(NiceKey(act.send)) "},"
        return RTrim(t, ",") "],""macros"":" MacrosJson() ",""rules"":" RulesJson() ",""profiles"":" ProfilesJson() ",""profile"":" Quote(Profile) ",""themes"":" ThemesJson() ",""changed"":" (ThemeChanged() ? 1 : 0) ",""share"":" Quote(Share) ",""guard"":" Quote(Guard.text) ",""linked"":" (GuardLink != "" ? 1 : 0) ",""open"":" (this.IsOpen() ? 1 : 0) ",""check"":" (Check.on ? 1 : 0) "}"
    }
    KeyName(act) {
        return act.key != "" ? NiceKey(act.key) : act.id = "AutoM1" && UsesRealM1() ? "Left click" : ""
    }
}
MoMenuClose() {
    Settings.Close()
    return true
}
MoMenuEscape() {
    Settings.Close()
}
Quote(text) {
    text := StrReplace(StrReplace(text, "\", "\\"), """", "\""")
    return """" text """"
}
NiceKey(key) {
    static names := {LButton: "Left click", RButton: "Right click", MButton: "Middle click", XButton1: "Mouse 4", XButton2: "Mouse 5"}
    return names.HasKey(key) ? names[key] : StrLen(key) = 1 ? Format("{:U}", key) : key
}

; Called by the page. Work that waits for the user runs in a timer, so the page is not blocked.
MenuCall(what, id := "", val := "") {
    if (what = "check") {
        CheckOpen(val = 1)
        return
    }
    if (what = "set" && Defs.HasKey(id))
        SetOpt(id, val), later := Func("PushMenu")
    else if (InStr(what, "macro") = 1 || InStr(what, "step") = 1)
        later := Func("EditMacro").Bind(what, id, val)
    else if (InStr(what, "rule") = 1)
        later := Func("EditRule").Bind(what, id, val)
    else if (InStr(what, "prof") = 1)
        later := Func("EditProfile").Bind(what, id, val)
    else if (what = "key" && (InStr(id, "r:") = 1 || Acts.HasKey(id) || InStr(id, "m:") = 1))
        later := Func("PickKey").Bind(id)
    else if (what = "color" && Defs[id].kind = "color")
        later := Func("PickColor").Bind(id)
    else if (InStr(what, "theme") = 1)
        later := Func("EditTheme").Bind(what, id, val)
    else if (InStr(what, "guard") = 1)
        later := Func("EditGuard").Bind(what)
    else if (InStr(what, "pic") = 1)
        later := Func("EditPics").Bind(what, id)
    else if (InStr(what, "code") = 1)
        later := Func("ShareEdit").Bind(what, id)
    else if (what = "move")
        Hud.Move(!Hud.moving), later := Func("PushMenu")
    else if (what = "reset")
        later := Func("ResetLook")
    else if (what = "close")
        later := Func("MoMenuEscape")
    if later
        SetTimer %later%, -10
}
PushMenu() {
    Settings.Push()
}
ResetLook() {
    for id, d in Defs
        if (d.sec = "Look")
            SetOpt(id, d.val)
    ThemeUse(Opt.Theme), Settings.Push()
}
PickColor(id) {
    static custom, ready := 0
    if !ready
        VarSetCapacity(custom, 64, 255), ready := 1
    hex := "0x" . Opt[id], c := hex + 0, p := A_PtrSize, VarSetCapacity(cc, p * 9, 0)
    NumPut(p * 9, cc, 0, "uint"), NumPut(Settings.hwnd, cc, p, "ptr"), NumPut((c & 255) << 16 | c & 0xFF00 | c >> 16, cc, p * 3, "uint")
    NumPut(&custom, cc, p * 4, "ptr"), NumPut(3, cc, p * 5, "uint")     ; start with this colour, fully opened
    if DllCall("comdlg32\ChooseColorW", "ptr", &cc)
        c := NumGet(cc, p * 3, "uint"), SetOpt(id, Format("{:06X}", (c & 255) << 16 | c & 0xFF00 | c >> 16)), Settings.Push()
}
PickKey(id) {
    if (Settings.picking != "")
        return
    Settings.picking := id, Settings.Push()
    KeyWait LButton
    hook := InputHook("L0 T6"), hook.KeyOpt("{All}", "E"), hook.Start(), key := ""
    while (hook.InProgress && key = "") {
        for i, btn in ["LButton", "RButton", "MButton", "XButton1", "XButton2"]
            if IsDown(btn)
                key := btn
        Sleep 10
    }
    hook.Stop(), key2 := ""
    if (key = "" && hook.EndReason = "EndKey")
        key := hook.EndKey
    ; A macro can start with two keys: look for another one until the first is let go.
    if (key != "" && key != "Escape" && InStr(id, "m:") = 1 && StrSplit(id, ":").Length() = 2) {
        hook := InputHook("L0 T6"), hook.KeyOpt("{All}", "E"), hook.KeyOpt("{" key "}", "-E +S"), hook.Start()
        while (hook.InProgress && key2 = "" && IsDown(key)) {
            for i, btn in ["LButton", "RButton", "MButton", "XButton1", "XButton2"]
                if (btn != key && IsDown(btn))
                    key2 := btn
            Sleep 10
        }
        hook.Stop()
        if (key2 = "" && hook.EndReason = "EndKey")
            key2 := hook.EndKey
    }
    if (key != "")
        SetKey(id, key, key2)
    Settings.picking := "", Settings.Push()
}
; id = an action, "r:1" = the key of rule 1, "m:1" = the key of macro 1, "m:1:2" = the key of its step 2.
SetKey(id, key, key2 := "") {
    key := key = "Escape" ? "" : key, part := StrSplit(id, ":")
    if (part[1] = "r") {
        if Rules[part[2]]
            Rules[part[2]].key := key, SaveRules()
        return
    }
    m := part.Length() > 1 ? Macros[part[2]] : ""
    if part[3] {
        if (key != "" && m.steps[part[3]])
            m.steps[part[3]].arg := key, SaveMacros()
        return
    }
    for i, other in Macros
        if (key != "" && key2 = "" && other.key2 = "" && other.key = key)
            other.key := ""
    if m
        m.key := key, m.key2 := key2
    else if Acts.HasKey(id)
        Acts[id].key := key
    for i, act in Actions {     ; one key does one thing
        if (act.id != id && key != "" && key2 = "" && act.key = key)
            act.key := ""
        IniWrite % act.key, % KeyFile(act.id), Keys, % act.id
    }
    SaveMacros()
}
; The page only gets keys like Backspace, Tab and the arrows when they are handed over like this.
MenuKey(wp, lp, msg, hwnd) {
    global MenuPage
    static keep := ""
    if !Settings.hwnd
        return
    WinGetClass cls, ahk_id %hwnd%
    if (cls != "Internet Explorer_Server" || (GetKeyState("Ctrl") && !InStr("ACVXZ", Chr(wp))) || wp = 0x74)
        return
    p := A_PtrSize, VarSetCapacity(m, p * 4 + 16, 0)
    NumPut(hwnd, m, 0, "ptr"), NumPut(msg, m, p, "uint"), NumPut(wp, m, p * 2, "ptr"), NumPut(lp, m, p * 3, "ptr"), NumPut(A_EventInfo, m, p * 4, "uint")
    pipa := ComObjQuery(MenuPage, "{00000117-0000-0000-C000-000000000046}")
    done := DllCall(NumGet(NumGet(pipa + 0) + 5 * p), "ptr", pipa, "ptr", &m) = 0
    ObjRelease(pipa)
    if done
        return 0
}
