#Requires AutoHotkey v1.1.33+
; AutoHotkey v1.1 version of mo_core.ahk (that one stays for the v2 scripts). Screen reading and cooldown timing. No input is sent from this file.

NowMs() {
    static freq := 0
    if (!freq)
        DllCall("QueryPerformanceFrequency", "int64*", freq)
    DllCall("QueryPerformanceCounter", "int64*", count)
    return count * 1000 / freq
}

; A 32-bit picture in memory, filled from the screen (Grab) or an image file (FromFile).
class Shot {
    __New(w, h) {
        this.w := w, this.h := h
        VarSetCapacity(bi, 40, 0)
        NumPut(40, bi, 0, "uint"), NumPut(w, bi, 4, "int"), NumPut(-h, bi, 8, "int"), NumPut(1, bi, 12, "ushort"), NumPut(32, bi, 14, "ushort")
        this.dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        this.bmp := DllCall("CreateDIBSection", "ptr", 0, "ptr", &bi, "uint", 0, "ptr*", bits, "ptr", 0, "uint", 0, "ptr")
        if (!this.bmp)
            throw Exception("Could not create a " w "x" h " capture buffer")
        this.ptr := bits
        this.old := DllCall("SelectObject", "ptr", this.dc, "ptr", this.bmp, "ptr")
    }
    __Delete() {
        if (this.old)
            DllCall("SelectObject", "ptr", this.dc, "ptr", this.old)
        DllCall("DeleteObject", "ptr", this.bmp)
        DllCall("DeleteDC", "ptr", this.dc)
    }
    Grab(x, y) {
        screen := DllCall("GetDC", "ptr", 0, "ptr")
        this.Copy(screen, x, y)
        DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
        return this
    }
    Copy(fromDc, x, y) {
        DllCall("BitBlt", "ptr", this.dc, "int", 0, "int", 0, "int", this.w, "int", this.h
            , "ptr", fromDc, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("GdiFlush")
    }
    ; Averages an area of another picture down into columns toX.. of this one, full height.
    Shrink(from, x, y, w, h, toX, toW) {
        DllCall("SetStretchBltMode", "ptr", this.dc, "int", 4)      ; HALFTONE = average
        DllCall("SetBrushOrgEx", "ptr", this.dc, "int", 0, "int", 0, "ptr", 0)
        DllCall("StretchBlt", "ptr", this.dc, "int", toX, "int", 0, "int", toW, "int", this.h
            , "ptr", from.dc, "int", Round(x), "int", Round(y), "int", Round(w), "int", Round(h), "uint", 0xCC0020)
        DllCall("GdiFlush")
    }
    FromFile(path) {
        hb := LoadPicture(path)
        VarSetCapacity(info, 32, 0)
        DllCall("GetObject", "ptr", hb, "int", 32, "ptr", &info)
        pic := new Shot(NumGet(info, 4, "int"), NumGet(info, 8, "int"))
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        old := DllCall("SelectObject", "ptr", dc, "ptr", hb, "ptr")
        pic.Copy(dc, 0, 0)
        DllCall("SelectObject", "ptr", dc, "ptr", old)
        DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", hb)
        return pic
    }
    At(x, y, ByRef r, ByRef g, ByRef b) {
        px := NumGet(this.ptr + (y * this.w + x) * 4, 0, "uint")
        r := px >> 16 & 255, g := px >> 8 & 255, b := px & 255
    }
}

; ---------- HP and stamina bars ----------

; Finds both bars by their left ends: orange (HP) directly above light blue (stamina).
; Returns "" when the HUD is not visible.
FindBars(pic) {      ; "top" is the HP bar: a variable called hp would be the global Hp
    x := 0
    while (x < pic.w * 0.2) {
        top := 0, run := 0
        loop % pic.h {
            y := A_Index - 1
            pic.At(x, y, r, g, b)
            want := top ? (r < 110 && g > 150 && b > 200) : (r > 215 && g > 115 && g < 170 && b < 100)
            if (want) {
                run++
                continue
            }
            if (run >= 8 && !top)
                top := {mid: y - 1 - run // 2, end: y, run: run}
            else if (run >= 8 && Abs(run - top.run) <= top.run * 0.35) {
                found := {hp: BarSpan(pic, x, top.mid), st: BarSpan(pic, x, y - 1 - run // 2)}, found.food := FoodSpan(pic, found.hp, found.st)
                return found
            }
            if (top && y - top.end > top.run * 2)
                top := 0
            run := 0
        }
        x += 2
    }
    return ""
}

; The yellow hunger bar: right below stamina and about half as long. "" when it is not there.
FoodSpan(pic, top, low) {
    len := low.r - low.l, y := Round(low.y + (low.y - top.y) * 0.9)
    if (y >= pic.h)
        return ""
    bar := BarSpan(pic, Round(low.l + len * 0.03), y)
    return Abs((bar.r - bar.l) / len - 0.534) < 0.08 ? bar : ""
}

; The black brush frame closes the bar on both sides.
BarSpan(pic, x, y) {
    ends := []
    for _, dir in [-1, 1] {
        last := x, black := 0, i := x
        while (i >= 0 && i < pic.w && black < 4) {
            pic.At(i, y, r, g, b)
            if (Max(r, g, b) < 32)
                black++
            else
                black := 0, last := i
            i += dir
        }
        ends.Push(last)
    }
    return {l: ends[1], r: ends[2], y: y}
}

; HP and stamina, -1 when something covers the bars. dx, dy as in ReadBar.
ReadBars(pic, b, dx, dy, ByRef top, ByRef low) {
    top := low := -1
    ; Both black frame ends must still be there, otherwise a menu covers the bars.
    pic.At(b.hp.r + 2 - dx, b.hp.y - dy, r1, g1, b1), pic.At(b.st.r + 2 - dx, b.st.y - dy, r2, g2, b2)
    if (Max(r1, g1, b1, r2, g2, b2) < 40)
        top := ReadBar(pic, b.hp, true, dx, dy), low := ReadBar(pic, b.st, false, dx, dy)
    if (top = 0 && low = 0)      ; a black screen, not two empty bars
        top := low := -1
}

; Filled fraction 0..1. Grey is empty; pure red is recoverable HP and does not count.
; Stamina fades from blue to red in combat, passing a dull violet: any colour counts, dark red (b below 75) does not.
; dx, dy = position of the picture's corner inside the window the bar was found in.
ReadBar(pic, bar, isHp, dx := 0, dy := 0) {
    n := 0, len := bar.r - bar.l + 1
    loop % len {
        pic.At(bar.l - dx + A_Index - 1, bar.y - dy, r, g, b)
        if (isHp ? (g > 70 && Max(r, g) - b > 40) : (b > 75 && Max(r, g, b) - Min(r, g, b) > 15))
            n++
    }
    return n / len > 0.985 ? 1.0 : n / len    ; ragged brush ends: a full bar never counts every pixel
}

; ---------- hotbar ----------

IsEquipped(r, g, b) {
    return r > 50 && r < 105 && r - g > 5 && r - g < 32 && g - b > 18
}
IsSlot(r, g, b) {
    return (Max(r, g, b) < 62 && Min(r, g, b) > 22 && Max(r, g, b) - Min(r, g, b) < 14) || IsEquipped(r, g, b)
}

; The cooldown overlay always lifts red 60 above green. The second test keeps a red floor behind the bar out.
IsRed(r, g) {
    return r - g > 48 && (r < 142 || g > 90)
}

; Finds the row of equally spaced dark squares centred at the bottom. The game drops empty slots
; and centres the rest, so their number changes. Returns {x0, pitch, w, top, n} or "".
FindSlots(pic) {
    y := pic.h - 3
    while (y > 0) {
        if (geo := SlotsInRow(pic, y))
            return geo
        y -= 3
    }
    return ""
}

SlotsInRow(pic, y) {
    runs := [], run := 0
    loop % pic.w + 1 {
        if (A_Index <= pic.w)
            pic.At(A_Index - 1, y, r, g, b)
        if (A_Index <= pic.w && (IsSlot(r, g, b) || IsRed(r, g)))
            run++
        else {
            if (run >= 24)
                runs.Push({x: A_Index - 1 - run, w: run})
            run := 0
        }
    }
    return runs.Length() >= 4 ? FitSlots(pic, runs, y) : ""
}

FitSlots(pic, runs, y) {
    for _, ref in runs {
        same := []
        for _, r in runs
            if (Abs(r.w - ref.w) <= 3)
                same.Push(r)
        if (same.Length() < 4)
            continue
        pitch := 1000000000.0
        loop % same.Length() - 1
            pitch := Min(pitch, same[A_Index + 1].x - same[A_Index].x)
        if (pitch > ref.w * 1.5)
            continue
        ; Refine the pitch over the whole width, then index the slots from the screen centre.
        first := same[1], last := same[same.Length()]
        pitch := (last.x - first.x) / Round((last.x - first.x) / pitch)
        w := Round(pitch * 0.896)     ; slot size to spacing is fixed; a run can lose its edge pixels
        from := (first.x + first.w / 2 - pic.w / 2) / pitch, to := (last.x + last.w / 2 - pic.w / 2) / pitch
        n := Round(2 * Max(-from, to)) + 1       ; symmetric, so one visible end is enough
        k := Round(from + (n - 1) / 2)
        x0 := first.x + first.w / 2 - w / 2 - k * pitch
        if (n > 10 || k < 0 || same.Length() < n * 0.6 || Abs(x0 + (n - 1) / 2 * pitch + w / 2 - pic.w / 2) > pitch / 6)
            continue
        for _, r in same
            if (Abs((r.x + r.w / 2 - w / 2 - x0) / pitch - Round((r.x - x0) / pitch)) > 0.08)
                continue 2
        bottom := y
        while (bottom < pic.h - 1) {
            ok := 0
            for _, r in same {
                pic.At(r.x + r.w // 4, bottom + 1, cr, cg, cb)
                ok += IsSlot(cr, cg, cb) || IsRed(cr, cg)
            }
            if (ok < same.Length() * 0.6)
                break
            bottom++
        }
        ; Something covers the lower part (bars still standing where another game window had them): look again later.
        ok := 0, edge := bottom - w + 1 + w // 8
        for _, r in same {
            pic.At(r.x + Round(r.w * 0.88), Max(0, edge), cr, cg, cb)      ; right side: the slot number is on the left
            ok += IsSlot(cr, cg, cb) || IsRed(cr, cg)
        }
        if (ok < same.Length() * 0.6)
            continue
        return {x0: x0, pitch: pitch, w: w, top: bottom - w + 1, n: n}
    }
    return ""
}

; Per slot: red = height of the cooldown overlay in rows. Returns "" when the hotbar is hidden.
ReadSlots(pic, geo, dx := 0, dy := 0) {
    out := {red: [], equipped: 0}, seen := 0
    loop % geo.n {
        left := geo.x0 + (A_Index - 1) * geo.pitch - dx
        ; Two columns near the edges, because the slot number and name hide parts of the overlay.
        out.red.Push(Max(RedHeight(pic, Round(left + geo.w * 0.06), geo.top - dy, geo.w)
            , RedHeight(pic, Round(left + geo.w * 0.92), geo.top - dy, geo.w)))
        pic.At(Round(left + geo.w * 0.12), geo.top - dy + Round(geo.w * 0.9), r, g, b)
        seen += IsSlot(r, g, b) || IsRed(r, g)
        if (IsEquipped(r, g, b))
            out.equipped := A_Index
    }
    return seen >= geo.n * 0.6 ? out : ""
}

; Bottom edge of the overlay, measured from the top; letters may leave gaps of a few rows.
RedHeight(pic, x, top, h) {
    bottom := 0
    loop % h {
        pic.At(x, top + A_Index - 1, r, g, b)
        if (IsRed(r, g))
            bottom := A_Index
        else if (A_Index - bottom > 6)
            break
    }
    return bottom
}

; ---------- cooldown of one slot ----------

; The overlay starts at full slot height and shrinks linearly to nothing, so its speed gives the
; total on first use. After one full cooldown the measured total is used instead.
class Cooldown {
    total := 0              ; measured, ms (0 = not measured yet)
    est := 0                ; from the overlay speed, ms
    tStart := 0, live := false, rows := 0, h := 62, tRows := 0, tEdge := 0, rEdge := 0
    tZero := -1000000000.0, tRed := -1000000000.0, tOdd := 0

    ; Feed the overlay height. Returns true when a cooldown has just started.
    See(now, red, slotH) {
        this.h := slotH
        if (red < 4)
            return this.Gone(now)
        full := red > slotH * 0.8, begin := !this.tStart || (full && red > this.rows + 3)
        ; A real cooldown begins full. A partial overlay out of nowhere is a screen shake, unless it stays.
        if (begin && !full) {
            this.tOdd := this.tOdd ? this.tOdd : now
            if (now - this.tOdd < 500)
                return false
        }
        this.tOdd := 0
        if (begin) {
            this.live := full && (now - this.tZero < 250 || (this.tStart && now - this.tRed < 250))
            this.tStart := now, this.est := 0, this.tEdge := 0, this.tRows := now, this.rows := red
        } else if (red < this.rows) {
            this.rows := red, this.tRows := now
            if (!this.tEdge)
                this.tEdge := now, this.rEdge := red
            else
                this.est := (now - this.tEdge) * slotH / (this.rEdge - red)
            ; Skill swapped, re-edited or reduced: the stored total no longer fits the overlay.
            if (this.total && this.live && Abs(red / slotH - 1 + (now - this.tStart) / this.total) > 0.06)
                this.total := 0
        }
        this.tRed := now
        return begin && this.live
    }

    ; The last three rows are too close to the slot border to read, so the end is where they run out.
    Gone(now) {
        this.tOdd := 0
        if (!this.tStart) {
            this.tZero := now
            return false
        }
        if (this.rows > 6) {      ; vanished half way: a flicker, or a cooldown reset if it lasts
            if (now - this.tRed > 300)
                this.tStart := 0, this.tZero := now
            return false
        }
        if (this.rows > 3) {
            if (this.live && now - this.tRed < 250)
                this.total := (now - this.tStart) * this.h / (this.h - 3)
            this.rows := 3, this.tRows := now
        }
        if (this.Left(now) <= 0)
            this.tStart := 0, this.tZero := now
        return false
    }

    ; Milliseconds left, 0 when ready, -1 while the first estimate is not in yet.
    Left(now) {
        if (!this.tStart)
            return 0
        if (this.live && (len := this.total ? this.total : this.est))
            return Max(0, len - (now - this.tStart))
        if (len := this.est ? this.est : this.total)
            return Max(0, this.rows / this.h * len - (now - this.tRows))
        return this.rows > 3 ? -1 : 0
    }
}

; ---------- FM1 / FM2 status icons ----------

; The game shows a row of hexagon icons under the bars, and an FM icon is only there while that move
; is on cooldown. Other statuses share the row, so an icon is recognised by its picture, not its place.
class IconRow {
    static cols := 8, rows := 6, slots := 8
    static same := 0.75     ; pattern match 0..1: the right icon gives 0.9 or more, scenery and other icons below 0.7
    static art := {fm1: Unhex("1819183B3B3E3A3B3D12121320201F9F9B6317181C24242433333320201C4747464F4F502323233A3A3A22222230302F50504E2323242727271F1F1F252525353534303A433D3C3A1E1E1E1D1D1C323231282A2A3F3F3F5454564D4D4F2C2C2D")
        , fm2: Unhex("00020A211A0E49340F251A050F1128544032684B1436270F7854114B310003061B1A1517000309090B13000006845F21000000000000000000000000332C218E773A1C2A3C6D79767368426E6D598F793B3D4F572B41573C4645434A42444F56")}
    dx := 0, dy := 0, locked := false, tries := 0

    ; Sizes follow the stamina bar, which scales with the window.
    __New(st) {
        len := st.r - st.l
        this.w := len * 0.068, this.h := len * 0.054, this.pitch := len * 0.0793
        this.x := Round(st.l - len * 0.032) - 2, this.y := Round(st.y + len * 0.1473 - this.h / 2) - 2
        this.strip := new Shot(Ceil(this.pitch * IconRow.slots) + 4, Ceil(this.h) + 4)     ; 2 px spare on every side
        this.small := new Shot(IconRow.cols * IconRow.slots, IconRow.rows)
    }
    ; cx, cy = position of the window on the screen. Returns {fm1, fm2}: is that icon there.
    Read(cx, cy) {
        this.strip.Grab(cx + this.x, cy + this.y)
        ; Rounding can put the row 1-2 px off, so other positions are tried until the first icon turns up.
        if (!this.locked)
            this.dx := Mod(this.tries, 3) * 2 - 2, this.dy := Mod(this.tries // 3, 3) * 2 - 2, this.tries += 1
        got := this.Match()
        if (!this.locked && Max(got.fm1, got.fm2) >= IconRow.same)
            this.Align(), got := this.Match()
        return {fm1: got.fm1 >= IconRow.same, fm2: got.fm2 >= IconRow.same}
    }
    Align() {
        best := 0
        loop % 25 {
            this.dx := Mod(A_Index - 1, 5) - 2, this.dy := (A_Index - 1) // 5 - 2
            got := this.Match(), score := Max(got.fm1, got.fm2)
            if (score > best)
                best := score, x := this.dx, y := this.dy
        }
        this.dx := x, this.dy := y, this.locked := true
    }
    Match() {
        out := {fm1: -1, fm2: -1}
        loop % IconRow.slots {
            i := A_Index - 1
            this.small.Shrink(this.strip, 2 + this.dx + i * this.pitch, 2 + this.dy, this.w, this.h, i * IconRow.cols, IconRow.cols)
            cells := IconRow.Cells(this.small, A_Index)
            for name, art in IconRow.art
                out[name] := Max(out[name], Alike(cells, art))
        }
        return out
    }
    ; Average colours inside the hexagon; the corners show the background and are left out.
    Cells(small, slot) {
        out := []
        loop % IconRow.rows {
            row := A_Index - 1, half := 0.44 - 0.5 * Abs((row + 0.5) / IconRow.rows - 0.5)
            loop % IconRow.cols {
                if (Abs((A_Index - 0.5) / IconRow.cols - 0.5) > half)
                    continue
                small.At((slot - 1) * IconRow.cols + A_Index - 1, row, r, g, b)
                out.Push(r, g, b)
            }
        }
        return out
    }
}
Unhex(text) {
    out := []
    loop % StrLen(text) // 2 {
        hex := "0x" . SubStr(text, A_Index * 2 - 1, 2)
        out.Push(hex + 0)
    }
    return out
}
; Correlation of two lists, -1..1. Ignores overall brightness, so a plain dark wall is not a dark icon.
Alike(a, b) {
    n := a.Length(), sa := sb := aa := bb := ab := 0
    for _, x in a
        y := b[A_Index], sa += x, sb += y, aa += x * x, bb += y * y, ab += x * y
    spread := (aa - sa * sa / n) * (bb - sb * sb / n)
    return spread > 1 ? (ab - sa * sb / n) / Sqrt(spread) : 0
}

; Cooldown behind an icon that is either there or not. A hit ends the cooldown early, which the game
; only shows by removing the icon, so both countdowns run until the hit time has passed.
class IconCooldown {
    shown := false, live := false, result := "", tStart := 0, tOn := -1000000000.0, tEnd := -1000000000.0, tLast := -1000000000.0

    __New(hit, miss) {
        this.hit := hit, this.miss := miss
    }

    ; Feed whether the icon is visible. Returns true when a cooldown has just started.
    See(now, on) {
        looked := now - this.tLast < 500, this.tLast := now
        if (on) {
            this.tOn := now
            if (this.shown) {
                if (!looked && now - this.tStart > this.miss)     ; possibly another cooldown by now
                    this.live := false
                return false
            }
            this.shown := true, this.live := looked, this.tStart := now, this.result := ""
            return looked
        }
        if (!this.shown || (looked && now - this.tOn < 200))      ; one bad frame does not end it
            return false
        this.shown := false, this.tEnd := now
        if (this.live && looked) {
            len := this.tOn - this.tStart
            this.result := this.hit = this.miss ? "" : len < (this.hit + this.miss) / 2 ? "hit" : "miss"
            ; Use the real length next time; anything far off is a misread or an interrupted cooldown.
            for _, kind in ["hit", "miss"]
                if (Abs(len - this[kind]) < 1500)
                    this[kind] := len
        }
        return false
    }

    Text(now) {
        if (now - this.tLast > 500)
            return "--"
        if (!this.shown)
            return this.result && now - this.tEnd < 3000 ? this.result ", ready" : "ready"
        if (!this.live)
            return "on cooldown"
        gone := now - this.tStart, miss := Format("{:.1f}", Max(0, this.miss - gone) / 1000)
        if (this.hit = this.miss)
            return miss
        return gone < this.hit + 700 ? Format("hit {:.1f} / miss {}", Max(0, this.hit - gone) / 1000, miss) : "miss " miss
    }
}

; ---------- numbers on the hotbar ----------

; The game leaves out empty slots, so the 6th box can be key 7. The small numbers tell which key each box has.
class SlotKeys {
    static cols := 7, rows := 9
    static art := [Unhex("191919181316170F2C33210D11132297F368100B0E0E5CE6750C0B0D0B2FD27617080C0E31CD750D050E0C32C1731911090E24763E05060B080A140D0E0C0C")
        , Unhex("1416161815141017252C1A13121148BEC9941B070F3E6B8EE93D0E0D0C2284D5260A061563CF70110B0D4DF4DD8537100E4BA0A4843E080A10110A19190C0D")
        , Unhex("141B13170F1714272F312813111082C4FEA9290B0C2B81F1931B080A1385F0A01C0A0B212A83DA4A090C86B6CEC135110B5692935C0E130B0B170D0C120E0E")
        , Unhex("131D18131515130F112120130F0F142D985D1F11111885A05916040D57C5A68630141398E4E8F097250A497AB9DA8829100F123D6241150D0B030D0F10080E")
        , Unhex("181619181617191A262E2F1F13102AA6D6BD561F0E3CAB9D7630120E3AB6F9CE662009233A6FC8883A0F55A2C3D47C3712307392733C1A0E130E1417100A0B")
        , Unhex("15161410111416131726291E110D1E7DABA558270E59968D763F1C0C75C5EDBF6629086FA29ACF80441949A5B6D5713E150C4E7B6C4A200C070C0E0D0E0C0A")
        , Unhex("141014151614142627313116100E97B1DCC86637146F68C9A96D30071838AD6351220D09608355470E0E12836F572F0B0A214842371C0D070E110F0C090C0B")
        , Unhex("16151416111315131A272F1C170D2C8399A17344204B7E81DF735D4042A5B6E997663166736BD47E5F3B55849DDF76564918446A725A3E230B090E100F140C")
        , Unhex("17131311151415131F271B180E11578D8B77583B15815B97BD5358327D6AB7E45A66443A6291C77A643C4670A57C544E2A405653514730100E0B0A0B070F0A")
        , Unhex("17131D121418150D1B2E1E18160D4F968E6F6941257B6C8EAF744A407E5A5BB959334C7E596CC3542B4B7996B7B56D43432155504F4B3A20100A0E0807160B")]

    ; Pixels around one number. Green + blue only: a red cooldown lies over some of them.
    Patch(pic, geo, i, left := 0, top := 0) {
        fx := geo.x0 + (i - 1) * geo.pitch - left + geo.w * 0.06, fy := geo.top - top + geo.w * 0.10
        p := {x: Floor(fx) - 1, y: Max(0, Floor(fy) - 1), w: Ceil(geo.w * 0.14) + 4, px: []}, p.fx := fx - p.x, p.fy := fy - p.y
        p.sx := geo.w * 0.14 / (SlotKeys.cols - 1), p.sy := geo.w * 0.19 / (SlotKeys.rows - 1)
        loop % Ceil(geo.w * 0.19) + 4 {
            y := p.y + A_Index - 1
            loop % p.w
                pic.At(p.x + A_Index - 1, y, r, g, b), p.px.Push(g + b)
        }
        return p
    }
    ; The number as a small grid, read between the pixels, moved by dx, dy pixels.
    Cells(p, dx, dy) {
        out := [], px := p.px, w := p.w
        loop % SlotKeys.rows {
            y := p.fy + dy + (A_Index - 1) * p.sy, iy := Floor(y), ay := y - iy, row := iy * w + 1
            loop % SlotKeys.cols
                x := p.fx + dx + (A_Index - 1) * p.sx, ix := Floor(x), ax := x - ix, k := row + ix
                , out.Push((px[k] * (1 - ax) + px[k + 1] * ax) * (1 - ay) + (px[k + w] * (1 - ax) + px[k + w + 1] * ax) * ay)
        }
        return out
    }
    ; List of keys (1-10, 10 = key 0), one per box. The numbers only go up, so the best rising row wins.
    Read(pic, geo, left := 0, top := 0) {
        if (geo.n = 10)
            return [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
        fit := []
        loop % geo.n {
            i := A_Index, fit[i] := [], patch := this.Patch(pic, geo, i, left, top)
            loop 10
                fit[i][A_Index] := -1
            for _, dx in [-0.4, 0, 0.4]
                for _, dy in [-0.4, 0, 0.4] {
                    cells := this.Cells(patch, dx, dy)
                    for key, art in SlotKeys.art
                        fit[i][key] := Max(fit[i][key], Alike(cells, art))
                }
        }
        sum := [], from := []
        loop % geo.n {
            i := A_Index, sum[i] := [], from[i] := [], best := i = 1 ? 0 : -1000, at := 0
            loop 10 {
                sum[i][A_Index] := best + fit[i][A_Index], from[i][A_Index] := at
                if (i > 1 && sum[i - 1][A_Index] > best)
                    best := sum[i - 1][A_Index], at := A_Index
            }
        }
        best := -1000, i := geo.n, keys := []
        loop 10
            if (sum[i][A_Index] > best)
                best := sum[i][A_Index], at := A_Index
        while (i > 0)
            keys[i] := at, at := from[i][at], i -= 1
        return keys
    }
}
