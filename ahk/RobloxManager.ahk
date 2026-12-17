#Requires AutoHotkey v2.0
#SingleInstance Force
#Include <WebView2\WebView2>

; =====================================================================
;  Roblox Manager - multi-instance helper (merged with RoALT features)
;  Hotkeys: Insert show/hide | F4 minimize/restore | F6 hide/show clients
;           F7 webhook | F8 streamer mode | F9 arrange | F10 anti-AFK | F11 rename
;           F12 (hold) panic stop: close every Roblox client + stop relaunch
;  RoALT-inspired: crash breaker, client timers, working-set trim,
;  restart on high memory, auto-shutdown, log cleaner, auto-minimize
;  Accounts page: add accounts by cookie or by real Roblox login
;  (2FA supported), cookies encrypted with DPAPI, per-account launch of
;  RobloxPlayerBeta.exe (multi-instance via the ROBLOX_singletonEvent
;  mutex), launch queue with a stagger.
;  Anti-crash: no client is resized / renamed / trimmed / minimized /
;  memory-purged during its join phase (first 60 s after launch).
;  Crash fix (clients died 5-10 s after launch): the singleton mutex is
;  held from startup for every launch path, clients are started by
;  running the real RobloxPlayerBeta.exe directly (never through the
;  roblox-player protocol handler, so Fishstrap/Bloxstrap cannot
;  intercept), and Roblox's shared login files are locked while a
;  client starts.
; =====================================================================

; ---------- lightweight process settings ----------
ProcessSetPriority("BelowNormal")
SetWinDelay(-1)
SetControlDelay(-1)
ListLines(false)
KeyHistory(0)

; ---------- theme ----------
cWin := "151517"
cSide := "1B1B1E"
cKartu := "202024"
cGaris := "2C2C31"
cTeks := "F2F2F7"
cRedup := "8E8E93"
cHijau := "30D158"
cMerah := "FF453A"
cKuning := "FFD60A"
D := A_ScreenDPI / 96

; ---------- saved settings ----------
iniFile := A_ScriptDir "\susun.ini"
Baca(sek, kunci, def := "") {
    return IniRead(iniFile, sek, kunci, def)
}
BacaAngka(sek, kunci, def, lo, hi) {
    v := Baca(sek, kunci, def)
    return IsInteger(v) ? Min(hi, Max(lo, Integer(v))) : def
}
Simpan(sek, kunci, nilai) {
    try IniWrite(nilai, iniFile, sek, kunci)
}

ukuranW := BacaAngka("layout", "w", 320, 100, 3000)
ukuranH := BacaAngka("layout", "h", 240, 100, 3000)
monitorIdx := BacaAngka("layout", "monitor", MonitorGetPrimary(), 1, 16)
autoSusun := Baca("layout", "auto", "1") = "1"
jagaUkuranAktif := Baca("layout", "keep", "1") = "1"
webhookUrl := Baca("webhook", "url", "")
webhookAktif := (Baca("webhook", "on", "0") = "1") && (webhookUrl != "")
targetKlien := BacaAngka("webhook", "target", 0, 0, 64)
laporanAktif := Baca("webhook", "report", "0") = "1"
laporanMenit := BacaAngka("webhook", "reportmin", 30, 5, 1440)
relaunchAktif := Baca("relaunch", "on", "0") = "1"
relaunchLink := Baca("relaunch", "link", "")
relaunchJeda := BacaAngka("relaunch", "delay", 20, 5, 300)
urutanTersimpan := Baca("order", "names", "")
urutanNama := (urutanTersimpan = "") ? [] : StrSplit(urutanTersimpan, "|")
resAktif := Baca("resource", "on", "0") = "1"
resRamMb := BacaAngka("resource", "ram", 2048, 512, 8192)
resCpu := BacaAngka("resource", "cpu", 60, 10, 100)
afkAktif := Baca("afk", "on", "0") = "1"
afkMenit := BacaAngka("afk", "min", 5, 1, 15)
afkKunci := BacaAngka("afk", "key", 1, 1, 2)     ; 1 = Space, 2 = Ctrl
afkMode := BacaAngka("afk", "mode", 1, 1, 2)     ; 1 = background, 2 = foreground
memNama := ["Working set", "System file cache", "Modified page list*", "Standby list*", "Standby list (without priority)", "Modified file cache", "Registry cache (win8.1+)", "Combine memory lists (win10+)"]
memKunci := ["ws", "fc", "ml", "sl", "slp", "mfc", "reg", "comb"]
memDef := [1, 1, 0, 0, 1, 1, 1, 1]
memOn := []
Loop 8
    memOn.Push(Baca("mem", memKunci[A_Index], String(memDef[A_Index])) = "1")
memBatasAktif := Baca("mem", "above", "0") = "1"
memBatas := BacaAngka("mem", "abovepct", 45, 10, 95)
memWaktuAktif := Baca("mem", "every", "1") = "1"
memMenit := BacaAngka("mem", "everymin", 15, 5, 240)
profilTeks := Baca("profiles", "names", "")
profilDaftar := (profilTeks = "") ? [] : StrSplit(profilTeks, "|")
profilAktif := Baca("profiles", "active", "")
profilKetemu := false
for pn in profilDaftar {
    if (pn = profilAktif)
        profilKetemu := true
}
if !profilKetemu
    profilAktif := ""

; ---------- RoALT-inspired settings ----------
restartOn := Baca("timers", "restart", "0") = "1"
restartJam := BacaAngka("timers", "restarth", 4, 1, 24)
closeRunOn := Baca("timers", "closerun", "0") = "1"
closeRunJam := BacaAngka("timers", "closerunh", 8, 1, 48)
breakerMax := BacaAngka("timers", "breaker", 3, 0, 10)
shutdownOn := Baca("timers", "shutdown", "0") = "1"
shutdownJam := Baca("timers", "shuttime", "02:00")
trimOn := Baca("upkeep", "trim", "0") = "1"
trimMenit := BacaAngka("upkeep", "trimmin", 15, 5, 240)
restartMemOn := Baca("upkeep", "restartmem", "0") = "1"
restartMemMb := BacaAngka("upkeep", "restartmemmb", 4096, 1024, 32768)
logsOn := Baca("upkeep", "logs", "0") = "1"
autoMinAktif := Baca("upkeep", "automin", "0") = "1"

; ---------- runtime state ----------
presetUkuran := [[320, 240], [400, 300], [480, 360], [640, 480]]
posisi := Map()          ; hwnd -> [x, y] (used to restore size)
asli := Map()            ; hwnd -> real client name
sengaja := Map()         ; hwnd closed on purpose (no alert, no relaunch)
dipantau := Map()        ; clients watched for alerts
klien := []              ; hwnd list shown in the menu
urutanKustom := []       ; grid order (change it by dragging in the list)
kiriman := []            ; webhook requests in flight
slotAntrian := []        ; names/slots waiting for a relaunched client
tersembunyi := []        ; windows hidden with F6
cacheBaris := []
petaTombol := Map()      ; control hwnd -> button object
halamanCtl := Map()      ; page number -> controls
sedangSeret := false
sembunyi := false
dibawahTarget := false
perluRelaunch := 0
lastLaunch := 0
countLaunch := 0
remindTick := 0
laporTick := A_TickCount
mulaiScript := A_TickCount
jumlahTerakhir := 0
sensorAktif := false
menuPin := true
menuMaks := false        ; maximized by the script (not by Windows)
rectAsli := [0, 0, 0, 0] ; window rect before maximize
abaikanSize := false
miniAktif := false      ; compact mode (window smaller than the full layout)
afkWaktu := Map()        ; hwnd -> tick of the last anti-AFK input
memTerakhir := A_TickCount   ; tick of the last memory clean
memKotak := []
dasarW := 0              ; client size when the layout was recorded
dasarH := 0
dasarSiap := false
dasarKtl := Map()        ; control -> [x, y, w, h] at the base size
jangkarKtl := []         ; controls that stretch / move when resized
bangunHal := 0
halNow := 1
hoverBtn := ""
statCache := Map()       ; pid -> RAM/CPU/uptime sampled once per tick
statWaktu := 0
resState := Map()        ; pid -> RAM/CPU alert counters

; ---------- RoALT-inspired runtime state ----------
mulaiKlien := Map()      ; hwnd -> tick when the client was first seen (timers)
memBesar := Map()        ; hwnd -> checks over the restart-on-high-memory limit
waktuTrim := A_TickCount
waktuLogs := A_TickCount
breakLuncir := []        ; ticks of recent relaunches (crash breaker)
breakTahan := 0          ; tick until which auto relaunch is paused
shutdownSelesai := false

; ---------- accounts (multi-instance launcher) runtime state ----------
akunFile := A_ScriptDir "\akun.dat"
akunDaftar := []         ; {alias, target, user, cookie} - cookie is DPAPI-encrypted
akunAntre := []          ; launch queue (account indexes)
akunAntreWaktu := 0
namaCoba := Map()       ; hwnd -> auto-name attempts (username detection)
uidCache := Map()       ; userId -> username
logTerpakai := Map()    ; hwnd -> log file claimed by this client
trackerAlias := Map()   ; browser tracker id -> account alias (launches from Accounts)
singletonH := 0          ; handle of the held ROBLOX_singletonEvent mutex
kunciFile := 0           ; handles that lock Roblox's shared login files during a launch
loginGui := 0            ; login browser window
loginWvc := 0            ; WebView2 controller
loginWv := 0             ; WebView2 core
loginDir := ""           ; temporary profile folder
loginMulai := 0          ; tick when the login window opened
loginCookie := ""        ; cookie caught from the login response
loginCekN := 0           ; validation attempts
loginSalahN := 0         ; consecutive poll errors

; ---------- join-phase grace ----------
GRACE_MS := 60000        ; a freshly launched client is left alone while it loads
KlienMuda(hwnd, ms := 0) {
    if !dipantau.Has(hwnd)
        return true
    return (A_TickCount - dipantau[hwnd].lahir < (ms ? ms : GRACE_MS))
}

; ---------- GDI+ (drawing of rounded shapes) ----------
DllCall("LoadLibrary", "Str", "gdiplus")
gdipToken := 0
gdipInfo := Buffer(24, 0)
NumPut("UInt", 1, gdipInfo)
DllCall("gdiplus\GdiplusStartup", "Ptr*", &gdipToken, "Ptr", gdipInfo, "Ptr", 0)

; dark popup menus (Windows 10 1903+ / 11); ignored if unsupported
try {
    hUx := DllCall("LoadLibrary", "Str", "uxtheme", "Ptr")
    DllCall(DllCall("GetProcAddress", "Ptr", hUx, "Ptr", 135, "Ptr"), "Int", 2)
    DllCall(DllCall("GetProcAddress", "Ptr", hUx, "Ptr", 136, "Ptr"))
}

; =====================================================================
;  UI building blocks
; =====================================================================

class Tombol {
    hover := false
    aktif := false

    __New(g, x, y, w, h, label, aksi, gaya := "sek", latar := "202024", kiri := false, fnt := "Segoe UI") {
        this.w := w
        this.h := h
        this.aksi := aksi
        this.gaya := gaya
        this.latar := latar
        this.pic := g.AddPicture("x" x " y" y " w" w " h" h, "HBITMAP:" this.Bmp())
        ukuran := (gaya = "nav") ? 10 : (SubStr(gaya, 1, 3) = "cap") ? 8 : 9
        tebal := (gaya = "pri") ? "bold" : "norm"
        g.SetFont("s" ukuran " " tebal " c" this.WarnaTeks(), fnt)
        if kiri
            this.lbl := g.AddText("x" (x + 14) " y" y " w" (w - 14) " h" h " +0x200 BackgroundTrans", label)
        else
            this.lbl := g.AddText("x" x " y" y " w" w " h" h " +0x200 Center BackgroundTrans", label)
        this.pic.OnEvent("Click", (*) => this.Klik())
        this.lbl.OnEvent("Click", (*) => this.Klik())
        petaTombol[this.pic.Hwnd] := this
        petaTombol[this.lbl.Hwnd] := this
        Reg(this.pic, this.lbl)
    }

    Klik() {
        this.aksi.Call()
    }

    Warna() {
        if (this.gaya = "cap")
            return this.hover ? "2E2E33" : this.latar
        if (this.gaya = "capx")
            return this.hover ? "E81123" : this.latar
        if (this.gaya = "pri")
            return this.hover ? "3395FF" : "0A84FF"
        if (this.gaya = "nav")
            return this.aktif ? "0A84FF" : (this.hover ? "2A2A2F" : this.latar)
        if (this.gaya = "seg")
            return this.aktif ? "636368" : (this.hover ? "3A3A3F" : "2E2E33")
        return this.hover ? "4A4A50" : "3A3A40"
    }

    WarnaTeks() {
        if (SubStr(gaya := this.gaya, 1, 3) = "cap")
            return (this.gaya = "cap" && this.aktif) ? cHijau : "F2F2F7"
        return (this.gaya = "pri" || this.aktif) ? "FFFFFF" : "F2F2F7"
    }

    Bmp() {
        return BmpRound(this.w, this.h, (SubStr(this.gaya, 1, 3) = "cap") ? 0 : 8, this.Warna(), this.latar)
    }

    Refresh() {
        this.pic.Value := "HBITMAP:" this.Bmp()
        this.lbl.SetFont("c" this.WarnaTeks())
        this.lbl.Redraw()
    }

    SetHover(b) {
        if (this.hover = b)
            return
        this.hover := b
        this.Refresh()
    }

    SetAktif(b) {
        if (this.aktif = b)
            return
        this.aktif := b
        this.Refresh()
    }
}

class Saklar {
    __New(g, x, y, w, judul, sub, aktif, aksi, latar := "202024") {
        this.latar := latar
        this.on := aktif
        this.aksi := aksi
        t := BuatTeks(g, x + 16, y + 9, w - 90, 20, judul, "s10 norm c" cTeks)
        t.OnEvent("Click", (*) => this.aksi.Call())
        if (sub != "")
            BuatTeks(g, x + 16, y + 29, w - 90, 16, sub, "s8 norm c" cRedup)
        this.pic := g.AddPicture("x" (x + w - 16 - 44) " y" (y + 13) " w44 h26", "HBITMAP:" BmpToggle(aktif, latar))
        this.pic.OnEvent("Click", (*) => this.aksi.Call())
        Reg(this.pic)
    }

    Set(on) {
        this.on := on
        this.pic.Value := "HBITMAP:" BmpToggle(on, this.latar)
    }
}

class Kotak {
    __New(g, x, y, w, teks, aktif, aksi, latar := "202024") {
        this.latar := latar
        this.on := aktif
        this.aksi := aksi
        this.pic := g.AddPicture("x" x " y" (y + 3) " w18 h18", "HBITMAP:" BmpKotak(aktif, latar))
        this.pic.OnEvent("Click", (*) => this.aksi.Call())
        t := BuatTeks(g, x + 28, y, w - 28, 24, teks, "s10 norm c" cTeks)
        t.OnEvent("Click", (*) => this.aksi.Call())
        Reg(this.pic)
    }

    Set(on) {
        this.on := on
        this.pic.Value := "HBITMAP:" BmpKotak(on, this.latar)
    }
}

class Segmen {
    sel := 0

    __New(g, x, y, w, h, opsi, pilih, aksi, latar) {
        this.btn := []
        this.aksi := aksi
        gap := 4
        n := opsi.Length
        lebar := (w - gap * (n - 1)) // n
        for i, teks in opsi
            this.btn.Push(Tombol(g, x + (i - 1) * (lebar + gap), y, lebar, h, teks, this.Buat(i), "seg", latar))
        this.Pilih(pilih)
    }

    Buat(i) {
        return (*) => this.Klik(i)
    }

    Klik(i) {
        this.Pilih(i)
        this.aksi.Call(i)
    }

    Pilih(i) {
        this.sel := i
        for j, b in this.btn
            b.SetAktif(j = i)
    }
}

class Langkah {
    __New(g, x, y, nilai, lo, hi, langkah, aksi, latar, fmt) {
        this.n := nilai
        this.lo := lo
        this.hi := hi
        this.st := langkah
        this.aksi := aksi
        this.fmt := fmt
        Tombol(g, x, y, 28, 28, "−", (*) => this.Ubah(-this.st), "sek", latar)
        this.val := BuatTeks(g, x + 32, y, 52, 28, fmt.Call(nilai), "s10 bold c" cTeks, "Center")
        Tombol(g, x + 88, y, 28, 28, "+", (*) => this.Ubah(this.st), "sek", latar)
    }

    Ubah(d) {
        n := Min(this.hi, Max(this.lo, this.n + d))
        if (n = this.n)
            return
        this.Set(n)
        this.aksi.Call(n)
    }

    Set(n) {
        this.n := n
        this.val.Text := this.fmt.Call(n)
    }
}

Reg(c*) {
    if (bangunHal < 1)
        return
    if !halamanCtl.Has(bangunHal)
        halamanCtl[bangunHal] := []
    for x in c
        halamanCtl[bangunHal].Push(x)
}

BuatTeks(g, x, y, w, h, teks, gaya, tambah := "") {
    g.SetFont(gaya, "Segoe UI")
    t := g.AddText("x" x " y" y " w" w " h" h " +0x200 BackgroundTrans " tambah, teks)
    Reg(t)
    return t
}

Argb(hex) {
    return 0xFF000000 | Integer("0x" hex)
}

IsiBulat(g, kuas, x, y, w, h, r) {
    d := 2 * r
    DllCall("gdiplus\GdipFillEllipse", "Ptr", g, "Ptr", kuas, "Float", x, "Float", y, "Float", d, "Float", d)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", g, "Ptr", kuas, "Float", x + w - d, "Float", y, "Float", d, "Float", d)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", g, "Ptr", kuas, "Float", x, "Float", y + h - d, "Float", d, "Float", d)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", g, "Ptr", kuas, "Float", x + w - d, "Float", y + h - d, "Float", d, "Float", d)
    DllCall("gdiplus\GdipFillRectangle", "Ptr", g, "Ptr", kuas, "Float", x + r, "Float", y, "Float", w - d, "Float", h)
    DllCall("gdiplus\GdipFillRectangle", "Ptr", g, "Ptr", kuas, "Float", x, "Float", y + r, "Float", w, "Float", h - d)
}

; rounded rectangle as a fresh HBITMAP (sized for the current DPI)
BmpRound(w, h, r, isi, latar) {
    pw := Round(w * D), ph := Round(h * D)
    pr := Min(Round(r * D), pw // 2, ph // 2)
    bmp := 0, g := 0, kuas := 0, hbm := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", pw, "Int", ph, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &g)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", Argb(latar))
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", Argb(isi), "Ptr*", &kuas)
    IsiBulat(g, kuas, 0, 0, pw, ph, pr)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", kuas)
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", bmp, "Ptr*", &hbm, "UInt", Argb(latar))
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    return hbm
}

; checkbox: blue with a white tick when ON
BmpKotak(on, latar) {
    pw := Round(18 * D), ph := pw
    bmp := 0, g := 0, kuas := 0, pena := 0, hbm := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", pw, "Int", ph, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &g)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", Argb(latar))
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", Argb(on ? "0A84FF" : "3A3A40"), "Ptr*", &kuas)
    IsiBulat(g, kuas, 0, 0, pw, ph, Round(4 * D))
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", kuas)
    if on {
        DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFFFFFFFF, "Float", Max(1.6, 1.8 * D), "Int", 2, "Ptr*", &pena)
        DllCall("gdiplus\GdipDrawLine", "Ptr", g, "Ptr", pena, "Float", pw * 0.26, "Float", ph * 0.52, "Float", pw * 0.43, "Float", ph * 0.70)
        DllCall("gdiplus\GdipDrawLine", "Ptr", g, "Ptr", pena, "Float", pw * 0.43, "Float", ph * 0.70, "Float", pw * 0.76, "Float", ph * 0.32)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pena)
    }
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", bmp, "Ptr*", &hbm, "UInt", Argb(latar))
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    return hbm
}

; macOS style switch: green when ON, white knob
BmpToggle(on, latar) {
    pw := Round(44 * D), ph := Round(26 * D)
    bmp := 0, g := 0, kuas := 0, hbm := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", pw, "Int", ph, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &g)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", g, "UInt", Argb(latar))
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", Argb(on ? cHijau : "48484C"), "Ptr*", &kuas)
    IsiBulat(g, kuas, 0, 0, pw, ph, ph // 2)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", kuas)
    pad := Round(2 * D)
    dk := ph - 2 * pad
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFFFFFFF, "Ptr*", &kuas)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", g, "Ptr", kuas, "Float", on ? pw - pad - dk : pad, "Float", pad, "Float", dk, "Float", dk)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", kuas)
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", bmp, "Ptr*", &hbm, "UInt", Argb(latar))
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    return hbm
}

; dark frame, rounded corners and thin border (Windows 11); ignored elsewhere
Bingkai(hwnd) {
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 20, "Int*", 1, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 33, "Int*", 2, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 34, "UInt*", 0x3F3A3A, "Int", 4)
}

Kartu(x, y, w, h) {
    p := menuku.AddPicture("x" x " y" y " w" w " h" h, "HBITMAP:" BmpRound(w, h, 12, cKartu, cWin))
    Reg(p)
    return p
}

Garis(x, y, w) {
    t := menuku.AddText("x" x " y" y " w" w " h1 Background" cGaris, "")
    Reg(t)
}

Seksi(x, y, teks) {
    return BuatTeks(menuku, x, y, 300, 16, teks, "s8 bold c" cRedup)
}

; title (+ optional sub text) of a settings row; returns the sub label
BarisTeks(x, y, w, judul, sub := "", lw := 0) {
    if !lw
        lw := w - 150
    BuatTeks(menuku, x + 16, y + 9, lw, 20, judul, "s10 norm c" cTeks)
    if (sub = "")
        return 0
    return BuatTeks(menuku, x + 16, y + 29, lw, 16, sub, "s8 norm c" cRedup)
}

; =====================================================================
;  Main window
; =====================================================================

menuku := Gui("-Caption +AlwaysOnTop +ToolWindow +Resize", "Roblox Manager")
menuku.BackColor := cWin
menuku.MarginX := 0
menuku.MarginY := 0

; sidebar
sideBg := menuku.AddText("x0 y0 w168 h540 Background" cSide, "")

; Windows style caption buttons (top right):
; pin on top | minimize (hide to tray) | maximize / restore | close (exit)
ikonFont := "Segoe MDL2 Assets"
tombolPin := Tombol(menuku, 542, 0, 40, 32, Chr(0xE718), (*) => PinMenu(), "cap", cWin, false, ikonFont)
tombolMin := Tombol(menuku, 582, 0, 46, 32, Chr(0xE921), (*) => SembunyiMenu(), "cap", cWin, false, ikonFont)
tombolMax := Tombol(menuku, 628, 0, 46, 32, Chr(0xE922), (*) => MaksimalMenu(), "cap", cWin, false, ikonFont)
tombolClose := Tombol(menuku, 674, 0, 46, 32, Chr(0xE8BB), (*) => TutupAplikasi(), "capx", cWin, false, ikonFont)
tombolPin.SetAktif(true)

; page title (also the drag handle)
menuku.SetFont("s18 bold c" cTeks, "Segoe UI")
judulHal := menuku.AddText("x196 y12 w340 h40 +0x200 BackgroundTrans", "Clients")
judulHal.OnEvent("Click", (*) => GeserMenu())

; sidebar navigation
namaHal := ["Clients", "Layout", "Alerts", "Tools", "Anti-AFK", "Memory Cleaner", "Timers", "Upkeep", "Accounts"]
ikonHal := ["▤", "▦", "◉", "✦", "↻", "◐", "⏱", "⚙", "👤"]
PilihHal(n) {
    return (*) => Halaman(n)
}
navBtn := []
Loop 9 {
    nomor := A_Index
    navBtn.Push(Tombol(menuku, 12, 62 + (nomor - 1) * 38, 144, 32, ikonHal[nomor] "   " namaHal[nomor], PilihHal(nomor), "nav", cSide, true))
}

; sidebar footer
menuku.SetFont("s9 norm c" cHijau, "Segoe UI")
statusLbl := menuku.AddText("x18 y482 w140 h20 +0x200 BackgroundTrans", "●  0 connected")
menuku.SetFont("s8 norm c" cRedup, "Segoe UI")
hintInsert := menuku.AddText("x18 y504 w140 h18 +0x200 BackgroundTrans", "Insert  ·  show / hide")

; ---------------- page 1: Clients ----------------
bangunHal := 1
Tombol(menuku, 196, 62, 112, 30, "Arrange", SusunSekarang, "pri", cWin)
Tombol(menuku, 316, 62, 92, 30, "Rename", RenameTerpilih, "sek", cWin)
Tombol(menuku, 416, 62, 124, 30, "Close frozen", TutupMacet, "sek", cWin)
lblJumlah := BuatTeks(menuku, 560, 62, 140, 30, "0 clients", "s9 norm c" cRedup, "Right")

kartuKlien := Kartu(196, 104, 504, 384)
BuatTeks(menuku, 212, 112, 30, 16, "#", "s8 bold c" cRedup)
BuatTeks(menuku, 246, 112, 150, 16, "ACCOUNT", "s8 bold c" cRedup)
hdrRam := BuatTeks(menuku, 422, 112, 70, 16, "RAM", "s8 bold c" cRedup)
hdrCpu := BuatTeks(menuku, 502, 112, 60, 16, "CPU", "s8 bold c" cRedup)
hdrUp := BuatTeks(menuku, 564, 112, 110, 16, "UPTIME", "s8 bold c" cRedup)

menuku.SetFont("s9 norm c" cTeks, "Segoe UI")
lv := menuku.AddListView("x206 y134 w484 h346 -Hdr -Multi -E0x200 Background1B1B1F c" cTeks, ["#", "Account", "RAM", "CPU", "Uptime"])
lv.ModifyCol(1, Round(34 * D))
lv.ModifyCol(2, Round(176 * D))
lv.ModifyCol(3, Round(80 * D))
lv.ModifyCol(4, Round(62 * D))
lv.ModifyCol(5, Round(96 * D))
try DllCall("uxtheme\SetWindowTheme", "Ptr", lv.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
Reg(lv)
lv.OnEvent("DoubleClick", FokusKlik)
lv.OnEvent("ContextMenu", MenuKlik)
lv.OnNotify(-109, MulaiSeret)   ; LVN_BEGINDRAG
hintKlien := BuatTeks(menuku, 196, 498, 504, 18, "Drag a row onto another to swap places  ·  Right-click for more options", "s8 norm c" cRedup)

; ---------------- page 2: Layout ----------------
bangunHal := 2
Seksi(196, 64, "WINDOW SIZE")
Kartu(196, 84, 504, 104)
segPreset := Segmen(menuku, 212, 98, 472, 30, ["Tiny", "Small", "Medium", "Large", "Custom"], IdxPreset(), PilihPreset, cKartu)
lblUkuran := BuatTeks(menuku, 212, 147, 340, 20, "Current size  " ukuranW " × " ukuranH, "s10 norm c" cTeks)
Tombol(menuku, 574, 142, 110, 30, "Arrange now", SusunSekarang, "pri", cKartu)

Seksi(196, 204, "MONITOR")
Kartu(196, 224, 504, 84)
jumlahMon := Min(MonitorGetCount(), 6)
opsiMon := []
Loop jumlahMon
    opsiMon.Push("Display " A_Index)
if (monitorIdx > jumlahMon)
    monitorIdx := MonitorGetPrimary()
segMonitor := Segmen(menuku, 212, 238, 472, 30, opsiMon, monitorIdx, PilihMonitor, cKartu)
lblMonitor := BuatTeks(menuku, 212, 276, 472, 18, "", "s9 norm c" cRedup)

Seksi(196, 324, "BEHAVIOR")
Kartu(196, 344, 504, 104)
saklarAuto := Saklar(menuku, 196, 344, 504, "Auto arrange", "Re-arrange when clients open or close", autoSusun, ToggleAuto, cKartu)
Garis(212, 396, 472)
saklarJaga := Saklar(menuku, 196, 396, 504, "Keep window size", "Restore the size after maximize / restore", jagaUkuranAktif, ToggleJaga, cKartu)

Seksi(196, 464, "PROFILES")
Kartu(196, 484, 504, 44)
lblProfil := BuatTeks(menuku, 212, 492, 236, 28, "", "s10 norm c" cTeks)
Tombol(menuku, 456, 491, 70, 30, "Load", ProfilMuat, "sek", cKartu)
Tombol(menuku, 532, 491, 70, 30, "Save", ProfilSimpan, "sek", cKartu)
Tombol(menuku, 608, 491, 76, 30, "Delete", ProfilHapus, "sek", cKartu)

; ---------------- page 3: Alerts ----------------
bangunHal := 3
Seksi(196, 64, "DISCORD")
Kartu(196, 84, 504, 104)
saklarWebhook := Saklar(menuku, 196, 84, 504, "Webhook alerts", "Closed, crashed or frozen clients  ·  F7", webhookAktif, ToggleWebhook, cKartu)
Garis(212, 136, 472)
lblWebhook := BarisTeks(196, 136, 504, "Webhook URL", "Not set", 260)
Tombol(menuku, 500, 147, 80, 30, "Set URL", AturWebhook, "sek", cKartu)
Tombol(menuku, 588, 147, 96, 30, "Send test", TesWebhook, "sek", cKartu)

Seksi(196, 204, "MONITORING")
Kartu(196, 224, 504, 156)
BarisTeks(196, 224, 504, "Expected clients", "Alert when fewer are running  ·  Off = disabled", 340)
fmtTarget := (n) => (n = 0 ? "Off" : n)
stepTarget := Langkah(menuku, 568, 236, targetKlien, 0, 64, 1, AksiTarget, cKartu, fmtTarget)
Garis(212, 276, 472)
saklarLaporan := Saklar(menuku, 196, 276, 504, "Periodic report", "Status summary sent to Discord", laporanAktif, ToggleLaporan, cKartu)
Garis(212, 328, 472)
BarisTeks(196, 328, 504, "Report interval", "How often the summary is sent", 260)
idxLaporan := (laporanMenit = 15) ? 1 : (laporanMenit = 30) ? 2 : (laporanMenit = 60) ? 3 : 0
segLaporan := Segmen(menuku, 484, 339, 200, 30, ["15 min", "30 min", "60 min"], idxLaporan, AksiInterval, cKartu)

Seksi(196, 396, "RESOURCE ALERTS")
Kartu(196, 416, 504, 104)
saklarRes := Saklar(menuku, 196, 416, 504, "High RAM / CPU alerts", "Discord alert when a client goes over the limits", resAktif, ToggleRes, cKartu)
Garis(212, 468, 472)
BuatTeks(menuku, 212, 480, 76, 28, "RAM limit", "s10 norm c" cTeks)
fmtRam := (n) => Format("{:.1f} GB", n / 1024)
stepRam := Langkah(menuku, 290, 480, resRamMb, 512, 8192, 512, AksiRam, cKartu, fmtRam)
BuatTeks(menuku, 452, 480, 76, 28, "CPU limit", "s10 norm c" cTeks)
fmtCpu := (n) => n "%"
stepCpu := Langkah(menuku, 536, 480, resCpu, 10, 100, 5, AksiCpu, cKartu, fmtCpu)

; ---------------- page 4: Tools ----------------
bangunHal := 4
Seksi(196, 64, "QUICK ACTIONS")
Kartu(196, 84, 504, 156)
BarisTeks(196, 84, 504, "Hide / show all clients", "Hides every Roblox window instantly  ·  F6", 360)
Tombol(menuku, 580, 95, 104, 30, "Hide / Show", SembunyiSemua, "sek", cKartu)
Garis(212, 136, 472)
BarisTeks(196, 136, 504, "Minimize / restore all", "Minimizes or restores every window  ·  F4", 360)
Tombol(menuku, 580, 147, 104, 30, "Toggle", MinimizeSemua, "sek", cKartu)
Garis(212, 188, 472)
BarisTeks(196, 188, 504, "Close frozen clients", "Force-quits clients that are not responding", 360)
Tombol(menuku, 580, 199, 104, 30, "Close frozen", TutupMacet, "sek", cKartu)

Seksi(196, 256, "PRIVACY")
Kartu(196, 276, 504, 52)
saklarSensor := Saklar(menuku, 196, 276, 504, "Streamer mode", "Masks client names in window titles  ·  F8", sensorAktif, Sensor, cKartu)

Seksi(196, 344, "AUTO RELAUNCH")
Kartu(196, 364, 504, 156)
saklarRelaunch := Saklar(menuku, 196, 364, 504, "Relaunch lost clients", "Needs Expected clients above 0 on the Alerts page", relaunchAktif, ToggleRelaunch, cKartu)
Garis(212, 416, 472)
lblLink := BarisTeks(196, 416, 504, "Game link", "Not set", 260)
Tombol(menuku, 596, 427, 88, 30, "Set link", AturLink, "sek", cKartu)
Garis(212, 468, 472)
BarisTeks(196, 468, 504, "Delay between launches", "Wait time before the next relaunch", 340)
fmtDetik := (n) => n "s"
stepJeda := Langkah(menuku, 568, 480, relaunchJeda, 5, 300, 5, AksiJeda, cKartu, fmtDetik)

; ---------------- page 5: Anti-AFK ----------------
bangunHal := 5
Seksi(196, 64, "ANTI-AFK")
Kartu(196, 84, 504, 208)
saklarAfk := Saklar(menuku, 196, 84, 504, "Anti-AFK", "Sends a small input to every client to avoid the idle kick  ·  F10", afkAktif, ToggleAfk, cKartu)
Garis(212, 136, 472)
BarisTeks(196, 136, 504, "Interval", "Time between inputs for each client", 300)
fmtMenit := (n) => n " min"
stepAfk := Langkah(menuku, 568, 148, afkMenit, 1, 15, 1, AksiAfkMenit, cKartu, fmtMenit)
Garis(212, 188, 472)
BarisTeks(196, 188, 504, "Input key", "Key sent to the client", 300)
segAfkKunci := Segmen(menuku, 524, 199, 160, 30, ["Space", "Ctrl"], afkKunci, AksiAfkKunci, cKartu)
Garis(212, 240, 472)
BarisTeks(196, 240, 504, "Method", "Foreground is more reliable but briefly switches window", 330)
segAfkMode := Segmen(menuku, 444, 251, 240, 30, ["Background", "Foreground"], afkMode, AksiAfkMode, cKartu)

Seksi(196, 308, "STATUS")
Kartu(196, 328, 504, 52)
lblAfk := BarisTeks(196, 328, 504, "Last input", "Not sent yet", 330)
Tombol(menuku, 580, 339, 104, 30, "Send now", AfkSekarang, "sek", cKartu)

; ---------------- page 6: Memory Cleaner ----------------
bangunHal := 6
Seksi(196, 64, "MEMORY REGIONS TO BE CLEANED")
Kartu(196, 84, 504, 224)
Loop 8
    memKotak.Push(Kotak(menuku, 212, 92 + (A_Index - 1) * 26, 472, memNama[A_Index], memOn[A_Index], MemPilih(A_Index), cKartu))

Seksi(196, 320, "MEMORY MANAGEMENT")
Kartu(196, 340, 504, 104)
fmtPersen := (n) => n "%"
saklarMemBatas := Saklar(menuku, 196, 340, 504, "Clean when above", "Memory use that starts a clean", memBatasAktif, ToggleMemBatas, cKartu)
stepMemBatas := Langkah(menuku, 508, 352, memBatas, 10, 95, 5, AksiMemBatas, cKartu, fmtPersen)
Garis(212, 392, 472)
saklarMemWaktu := Saklar(menuku, 196, 392, 504, "Clean every", "Cleans on a fixed schedule", memWaktuAktif, ToggleMemWaktu, cKartu)
stepMemWaktu := Langkah(menuku, 508, 404, memMenit, 5, 240, 5, AksiMemMenit, cKartu, fmtMenit)

Kartu(196, 462, 504, 52)
lblMem := BarisTeks(196, 462, 504, "Last clean", "Not cleaned yet", 330)
Tombol(menuku, 580, 473, 104, 30, "Clean now", MemSekarang, "sek", cKartu)

; ---------------- page 7: Timers (RoALT: Recovery / Timers / Stop all) ----------------
bangunHal := 7
Seksi(196, 64, "CLIENT TIMERS")
Kartu(196, 84, 504, 220)
saklarRestart := Saklar(menuku, 196, 84, 504, "Restart clients periodically", "Long runs use more and more memory  ·  skips the client in front", restartOn, ToggleRestart, cKartu)
Garis(212, 136, 472)
BarisTeks(196, 136, 504, "Restart every", "How long a client may run before it restarts", 300)
fmtJam := (n) => n " h"
fmtNol := (n) => (n = 0 ? "Off" : n)
stepRestart := Langkah(menuku, 568, 148, restartJam, 1, 24, 1, AksiRestartJam, cKartu, fmtJam)
Garis(212, 188, 472)
saklarCloseRun := Saklar(menuku, 196, 188, 504, "Close after run length", "Ends a client once it has run this long  ·  skips the client in front", closeRunOn, ToggleCloseRun, cKartu)
Garis(212, 240, 472)
BarisTeks(196, 240, 504, "Close after", "How long a client may stay open", 300)
stepCloseRun := Langkah(menuku, 568, 252, closeRunJam, 1, 48, 1, AksiCloseRunJam, cKartu, fmtJam)

Seksi(196, 320, "CRASH BREAKER")
Kartu(196, 340, 504, 52)
BarisTeks(196, 340, 504, "Max relaunches per 10 minutes", "Pauses auto relaunch when a client crash-loops  ·  0 = off", 340)
stepBreaker := Langkah(menuku, 568, 352, breakerMax, 0, 10, 1, AksiBreaker, cKartu, fmtNol)

Seksi(196, 404, "AUTO SHUTDOWN")
Kartu(196, 424, 504, 92)
saklarShutdown := Saklar(menuku, 196, 424, 504, "Shut the PC down at a set time", "Closes every client, then shuts Windows down  ·  runs once", shutdownOn, ToggleShutdown, cKartu)
Garis(212, 476, 472)
lblShutdown := BuatTeks(menuku, 212, 486, 300, 24, "Shutdown at " shutdownJam, "s10 norm c" cTeks)
Tombol(menuku, 580, 482, 104, 30, "Set time", AturShutdown, "sek", cKartu)

; ---------------- page 8: Upkeep (RoALT: Limits / Automation) ----------------
bangunHal := 8
Seksi(196, 64, "MEMORY TRIM")
Kartu(196, 84, 504, 156)
saklarTrim := Saklar(menuku, 196, 84, 504, "Trim background clients", "Empties the working set of background clients to free RAM", trimOn, ToggleTrim, cKartu)
Garis(212, 136, 472)
BarisTeks(196, 136, 504, "Trim every", "Time between trims", 300)
stepTrim := Langkah(menuku, 568, 148, trimMenit, 5, 240, 5, AksiTrimMenit, cKartu, fmtMenit)
Garis(212, 188, 472)
BarisTeks(196, 188, 504, "Trim now", "The client in front is never trimmed", 330)
Tombol(menuku, 580, 199, 104, 30, "Trim now", (*) => TrimSekarang(true), "sek", cKartu)

Seksi(196, 256, "RESTART ON HIGH MEMORY")
Kartu(196, 276, 504, 104)
saklarRestartMem := Saklar(menuku, 196, 276, 504, "Restart on high memory", "Restarts a client that stays over the limit  ·  Auto relaunch brings it back", restartMemOn, ToggleRestartMem, cKartu)
Garis(212, 328, 472)
BuatTeks(menuku, 212, 340, 76, 28, "RAM limit", "s10 norm c" cTeks)
fmtGb := (n) => Format("{:.1f} GB", n / 1024)
stepRestartMem := Langkah(menuku, 290, 340, restartMemMb, 1024, 32768, 1024, AksiRestartMem, cKartu, fmtGb)

Seksi(196, 396, "HOUSEKEEPING")
Kartu(196, 416, 504, 98)
saklarLogs := Saklar(menuku, 196, 416, 504, "Roblox log cleaner", "Deletes Roblox logs older than a day, checked every hour", logsOn, ToggleLogs, cKartu)
Garis(212, 468, 472)
saklarAutoMin := Saklar(menuku, 196, 468, 504, "Minimize new clients", "Minimizes every client right after it opens", autoMinAktif, ToggleAutoMin, cKartu)

; ---------------- page 9: Accounts (multi-instance launcher) ----------------
bangunHal := 9
Seksi(196, 64, "ACCOUNTS")
kartuAkun := Kartu(196, 84, 504, 300)
menuku.SetFont("s9 norm c" cTeks, "Segoe UI")
lvAkun := menuku.AddListView("x206 y94 w484 h280 -Multi -E0x200 Background1B1B1F c" cTeks, ["Alias", "User", "Target"])
lvAkun.ModifyCol(1, Round(120 * D))
lvAkun.ModifyCol(2, Round(120 * D))
lvAkun.ModifyCol(3, Round(224 * D))
try DllCall("uxtheme\SetWindowTheme", "Ptr", lvAkun.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
Reg(lvAkun)
lvAkun.OnEvent("DoubleClick", AkunKlikLuncir)

Tombol(menuku, 196, 396, 118, 30, "Add login", AkunTambahLogin, "pri", cWin)
Tombol(menuku, 322, 396, 118, 30, "Add cookie", AkunTambahCookie, "sek", cWin)
Tombol(menuku, 448, 396, 78, 30, "Remove", AkunHapus, "sek", cWin)
Tombol(menuku, 534, 396, 78, 30, "Verify", AkunVerifikasi, "sek", cWin)
Tombol(menuku, 620, 396, 80, 30, "Launch", AkunLuncirTerpilih, "pri", cWin)

Tombol(menuku, 196, 434, 140, 30, "Launch queue", AkunAntreMulai, "sek", cWin)
Tombol(menuku, 344, 434, 120, 30, "Set target", AkunAturTarget, "sek", cWin)
hintAkun := BuatTeks(menuku, 196, 472, 504, 18, "Add login opens the Roblox sign-in inside a built-in browser  ·  Target = place ID, game URL or private server link", "s8 norm c" cRedup)

bangunHal := 0

; =====================================================================
;  Start up
; =====================================================================

AturInfoWebhook()
AturInfoLink()
AturInfoMonitor()
AturInfoProfil()
AturInfoMem()
AkunMuat()
IsiDaftarAkun()
Halaman(1)

OnMessage(0x200, GerakMouse)
OnMessage(0x83, NcHitung)      ; WM_NCCALCSIZE: no system frame, the client fills the window
OnMessage(0x84, NcCoba)        ; WM_NCHITTEST: resize from the edges and corners
OnMessage(0x24, UkuranMinimum) ; WM_GETMINMAXINFO: smallest allowed size
OnMessage(0x86, NcAktif)       ; WM_NCACTIVATE: no frame repaint when focus changes
OnMessage(0x85, NcCat)         ; WM_NCPAINT: no system frame painting
menuku.OnEvent("Size", UbahUkuran)
OnExit(SaatKeluar)

A_TrayMenu.Delete()
A_TrayMenu.Add("Show / hide menu", (*) => TampilkanMenu())
A_TrayMenu.Add("Panic stop (hold F12)", (*) => PanicSekarang())
A_TrayMenu.Add("Trim background clients", (*) => TrimSekarang(true))
A_TrayMenu.Add()
A_TrayMenu.Add("Exit", (*) => ExitApp())
A_TrayMenu.Default := "Show / hide menu"
A_TrayMenu.ClickCount := 1
A_IconTip := "Roblox Manager"

sx := Baca("ui", "x", "")
sy := Baca("ui", "y", "")
if (IsInteger(sx) && IsInteger(sy) && TitikDiLayar(Integer(sx) + 40, Integer(sy) + 20)) {
    menuku.Show("x" sx " y" sy " w720 h540")
} else {
    MonitorGetWorkArea(MonitorGetPrimary(), &wl, &wt, &wr, &wb)
    menuku.Show("x" (wr - Round(720 * D) - 24) " y" (wt + 24) " w720 h540")
}
Bingkai(menuku.Hwnd)
menuku.Move(,, Round(720 * D), Round(540 * D))
SiapkanResize()
swSimpan := BacaAngka("ui", "w", Round(720 * D), Round(320 * D), 20000)
shSimpan := BacaAngka("ui", "h", Round(540 * D), Round(240 * D), 20000)
MonitorGetWorkArea(MonitorGetPrimary(), &al, &at, &ar, &ab)
swSimpan := Min(swSimpan, Max(Round(720 * D), ar - al))
shSimpan := Min(shSimpan, Max(Round(540 * D), ab - at))
if (swSimpan != Round(720 * D) || shSimpan != Round(540 * D)) {
    menuku.Move(,, swSimpan, shSimpan)
    TerapkanLayout()
}

SetTimer(Tick, 2000)   ; the ONLY background timer
SetTimer(AkunAntreCek, 1000)   ; account launch queue
Tick()

; =====================================================================
;  Window helpers
; =====================================================================

Halaman(n) {
    global halNow
    halNow := n
    for i, daftar in halamanCtl {
        for c in daftar
            c.Visible := (i = n)
    }
    judulHal.Text := namaHal[n]
    for i, b in navBtn
        b.SetAktif(i = n)
    if miniAktif
        TerapkanLayout()
    DllCall("RedrawWindow", "Ptr", menuku.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
}

TampilkanMenu(paksa := false) {
    terlihat := DllCall("IsWindowVisible", "Ptr", menuku.Hwnd)
    if (terlihat && !paksa) {
        SembunyiMenu()
        return
    }
    if !terlihat {
        menuku.Show()
        IsiDaftar(UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe")))
    }
}

SembunyiMenu() {
    SimpanPosisi()
    menuku.Hide()
}

PinMenu() {
    global menuPin
    menuPin := !menuPin
    menuku.Opt(menuPin ? "+AlwaysOnTop" : "-AlwaysOnTop")
    tombolPin.SetAktif(menuPin)
}

SimpanPosisi() {
    try {
        if menuMaks {
            x := rectAsli[1]
            y := rectAsli[2]
            w := rectAsli[3]
            h := rectAsli[4]
        } else {
            menuku.GetPos(&x, &y, &w, &h)
        }
        Simpan("ui", "x", x)
        Simpan("ui", "y", y)
        Simpan("ui", "w", w)
        Simpan("ui", "h", h)
    }
}

; ---------- window controls and resizing ----------

; drag the window by the page title (not while maximized)
GeserMenu() {
    if !menuMaks
        PostMessage(0xA1, 2,,, "ahk_id " menuku.Hwnd)
}

; no system frame: the client area covers the whole window
NcHitung(wParam, lParam, msg, hwnd) {
    if (hwnd = menuku.Hwnd && wParam)
        return 0
}

; the invisible edges and corners (6 px) resize the window
NcCoba(wParam, lParam, msg, hwnd) {
    static rc := Buffer(16, 0)
    if (hwnd != menuku.Hwnd || menuMaks)
        return
    DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rc)
    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    if (x >= 0x8000)
        x -= 0x10000
    if (y >= 0x8000)
        y -= 0x10000
    kiri := x < NumGet(rc, 0, "Int") + Round(6 * D)
    atas := y < NumGet(rc, 4, "Int") + Round(6 * D)
    kanan := x >= NumGet(rc, 8, "Int") - Round(6 * D)
    bawah := y >= NumGet(rc, 12, "Int") - Round(6 * D)
    if (atas && kiri)
        return 13
    if (atas && kanan)
        return 14
    if (bawah && kiri)
        return 16
    if (bawah && kanan)
        return 17
    if kiri
        return 10
    if kanan
        return 11
    if atas
        return 12
    if bawah
        return 15
}

; smallest allowed size: 320 x 240 (below the full 720 x 540 layout the window switches to compact mode)
UkuranMinimum(wParam, lParam, msg, hwnd) {
    if (hwnd != menuku.Hwnd)
        return
    NumPut("Int", Round(320 * D), "Int", Round(240 * D), lParam, 24)
    return 0
}

; keep the frame dark when the window loses focus (stops the white border)
NcAktif(wParam, lParam, msg, hwnd) {
    if (hwnd != menuku.Hwnd)
        return
    return DllCall("DefWindowProc", "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", -1, "Ptr")
}

; no system frame painting at all
NcCat(wParam, lParam, msg, hwnd) {
    if (hwnd = menuku.Hwnd)
        return 0
}

UbahUkuran(gui, minmax, w, h) {
    global menuMaks
    if (menuMaks && !abaikanSize) {
        menuMaks := false
        IkonMaks()
    }
    SetTimer(TerapkanLayout, -50)   ; wait until the size stops changing
}

MonitorDariTitik(x, y) {
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if (x >= l && x < r && y >= t && y < b)
            return A_Index
    }
    return MonitorGetPrimary()
}

MaksimalMenu(*) {
    global menuMaks, rectAsli, abaikanSize
    menuku.GetPos(&x, &y, &w, &h)
    abaikanSize := true
    if !menuMaks {
        rectAsli := [x, y, w, h]
        MonitorGetWorkArea(MonitorDariTitik(x + w // 2, y + h // 2), &l, &t, &r, &b)
        menuku.Move(l, t, r - l, b - t)
        menuMaks := true
    } else {
        menuku.Move(rectAsli[1], rectAsli[2], rectAsli[3], rectAsli[4])
        menuMaks := false
    }
    abaikanSize := false
    IkonMaks()
    TerapkanLayout()
}

IkonMaks() {
    tombolMax.lbl.Text := Chr(menuMaks ? 0xE923 : 0xE922)
}

; remember where every control is at the base size
SiapkanResize() {
    global dasarW, dasarH, dasarSiap
    menuku.GetClientPos(,, &dasarW, &dasarH)
    jangkarKtl.Push({c: sideBg, m: "h"}, {c: statusLbl, m: "y"}, {c: hintInsert, m: "y"})
    jangkarKtl.Push({c: judulHal, m: "w"})
    for t in [tombolPin, tombolMin, tombolMax, tombolClose]
        jangkarKtl.Push({c: t.pic, m: "x"}, {c: t.lbl, m: "x"})
    jangkarKtl.Push({c: kartuKlien, m: "wh"}, {c: lv, m: "wh"})
    jangkarKtl.Push({c: hdrRam, m: "x"}, {c: hdrCpu, m: "x"}, {c: hdrUp, m: "x"})
    jangkarKtl.Push({c: lblJumlah, m: "x"}, {c: hintKlien, m: "y"})
    for j in jangkarKtl {
        j.c.GetPos(&x, &y, &w, &h)
        dasarKtl[j.c] := [x, y, w, h]
    }
    for i, daftar in halamanCtl {
        if (i = 1)
            continue
        for c in daftar {
            c.GetPos(&x, &y, &w, &h)
            dasarKtl[c] := [x, y, w, h]
        }
    }
    dasarSiap := true
}

; Clients page grows with the window; the other pages stay centered.
; Smaller than the full layout (720 x 540) = compact mode: only the client list.
TerapkanLayout() {
    global miniAktif
    if !dasarSiap
        return
    menuku.GetClientPos(,, &cw, &ch)
    mini := (cw < dasarW || ch < dasarH)
    DllCall("SendMessage", "Ptr", menuku.Hwnd, "UInt", 0xB, "Ptr", 0, "Ptr", 0)   ; stop redrawing
    if mini {
        miniAktif := true
        LayoutMini(cw, ch)
    } else {
        if miniAktif {
            miniAktif := false
            KeluarMini()
        }
        ew := Max(0, cw - dasarW)
        eh := Max(0, ch - dasarH)
        for j in jangkarKtl {
            b := dasarKtl[j.c]
            j.c.Move(b[1] + (InStr(j.m, "x") ? ew : 0), b[2] + (InStr(j.m, "y") ? eh : 0), b[3] + (InStr(j.m, "w") ? ew : 0), b[4] + (InStr(j.m, "h") ? eh : 0))
        }
        geser := ew // 2
        for i, daftar in halamanCtl {
            if (i = 1)
                continue
            for c in daftar {
                if dasarKtl.Has(c) {
                    b := dasarKtl[c]
                    c.Move(b[1] + geser)
                }
            }
        }
        lv.ModifyCol(2, Round(176 * D) + ew)
        kartuKlien.Value := "HBITMAP:" BmpRound(504 + ew / D, 384 + eh / D, 12, cKartu, cWin)
    }
    DllCall("SendMessage", "Ptr", menuku.Hwnd, "UInt", 0xB, "Ptr", 1, "Ptr", 0)   ; redraw again
    DllCall("RedrawWindow", "Ptr", menuku.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
}

; compact mode: no sidebar, no page content; the client list fills the window
LayoutMini(cw, ch) {
    for c in [sideBg, hintInsert, judulHal]
        c.Visible := false
    for b in navBtn {
        b.pic.Visible := false
        b.lbl.Visible := false
    }
    for i, daftar in halamanCtl {
        for c in daftar
            c.Visible := false
    }

    ; caption buttons follow the right edge
    ew := cw - dasarW
    for t in [tombolPin, tombolMin, tombolMax, tombolClose] {
        for c in [t.pic, t.lbl] {
            b := dasarKtl[c]
            c.Move(b[1] + ew)
        }
    }

    ; connected count in the title bar
    statusLbl.Move(Round(12 * D), Round(6 * D), Round(150 * D), Round(20 * D))
    statusLbl.Visible := true

    m := Round(8 * D)
    atas := Round(36 * D)
    kw := cw - 2 * m
    kh := ch - atas - m
    kartuKlien.Move(m, atas, kw, kh)
    kartuKlien.Value := "HBITMAP:" BmpRound(kw / D, kh / D, 12, cKartu, cWin)
    kartuKlien.Visible := true

    pad := Round(6 * D)
    lvw := kw - 2 * pad
    lv.Move(m + pad, atas + pad, lvw, kh - 2 * pad)
    c1 := Round(30 * D)
    c3 := Round(70 * D)
    c4 := 0
    c5 := 0
    if (lvw >= Round(380 * D)) {
        c3 := Round(80 * D)
        c4 := Round(62 * D)
        c5 := Round(96 * D)
    }
    c2 := Max(Round(40 * D), lvw - c1 - c3 - c4 - c5 - Round(22 * D))
    lv.ModifyCol(1, c1)
    lv.ModifyCol(2, c2)
    lv.ModifyCol(3, c3)
    lv.ModifyCol(4, c4)
    lv.ModifyCol(5, c5)
    lv.Visible := true
}

; back to the full layout
KeluarMini() {
    for c in [sideBg, statusLbl, hintInsert, judulHal]
        c.Visible := true
    for b in navBtn {
        b.pic.Visible := true
        b.lbl.Visible := true
    }
    Halaman(halNow)
    lv.ModifyCol(1, Round(34 * D))
    lv.ModifyCol(3, Round(80 * D))
    lv.ModifyCol(4, Round(62 * D))
    lv.ModifyCol(5, Round(96 * D))
}

TutupAplikasi() {
    if Yakin("Exit Roblox Manager?", "Alerts, timers, accounts and auto relaunch will stop.", "Exit")
        ExitApp()
}

; dark confirm dialog. Returns true when the main button is pressed
Yakin(judul, teks, labelYa := "OK") {
    static terbuka := false
    global hoverBtn
    if terbuka
        return false
    terbuka := true
    st := {ok: false, selesai: false}
    btns := []
    g := Gui("-Caption +AlwaysOnTop +ToolWindow +Owner" menuku.Hwnd, judul)
    g.BackColor := cKartu
    g.MarginX := 0
    g.MarginY := 0
    BuatTeks(g, 22, 18, 336, 22, judul, "s11 bold c" cTeks)
    BuatTeks(g, 22, 46, 336, 18, teks, "s9 norm c" cRedup)

    Oke(*) {
        st.ok := true
        st.selesai := true
    }
    Batal(*) {
        st.selesai := true
    }

    btns.Push(Tombol(g, 150, 84, 100, 32, "Cancel", Batal, "sek", cKartu))
    btns.Push(Tombol(g, 258, 84, 100, 32, labelYa, Oke, "pri", cKartu))
    g.OnEvent("Escape", Batal)
    g.OnEvent("Close", Batal)

    menuku.GetPos(&mx, &my, &mw, &mh)
    px := mx + (mw - Round(380 * D)) // 2
    py := my + Round(110 * D)
    g.Show("x" px " y" py " w380 h134")
    Bingkai(g.Hwnd)

    while !st.selesai
        Sleep(40)

    for b in btns {
        if (IsObject(hoverBtn) && ObjPtr(hoverBtn) = ObjPtr(b))
            hoverBtn := ""
        petaTombol.Delete(b.pic.Hwnd)
        petaTombol.Delete(b.lbl.Hwnd)
    }
    g.Destroy()
    terbuka := false
    return st.ok
}

TitikDiLayar(x, y) {
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if (x >= l && x < r && y >= t && y < b)
            return true
    }
    return false
}

SaatKeluar(*) {
    LepasKunciLogin()
    HapusFolderLogin()
    if sembunyi {
        for h in tersembunyi {
            try WinShow(h)
        }
    }
    SimpanPosisi()
    SimpanUrutan()
    DllCall("gdiplus\GdiplusShutdown", "Ptr", gdipToken)
}

; hover effect: event driven, nothing runs while the mouse is idle
GerakMouse(*) {
    global hoverBtn
    MouseGetPos(,,, &ctrl, 2)
    b := petaTombol.Has(ctrl) ? petaTombol[ctrl] : ""
    if (IsObject(hoverBtn) && IsObject(b) && ObjPtr(hoverBtn) = ObjPtr(b))
        return
    if (!IsObject(hoverBtn) && !IsObject(b))
        return
    LepasHover()
    if IsObject(b) {
        hoverBtn := b
        b.SetHover(true)
        SetTimer(CekKeluar, 100)
    }
}

CekKeluar() {
    MouseGetPos(,,, &ctrl, 2)
    if (!IsObject(hoverBtn) || !petaTombol.Has(ctrl) || ObjPtr(petaTombol[ctrl]) != ObjPtr(hoverBtn)) {
        LepasHover()
        SetTimer(CekKeluar, 0)
    }
}

LepasHover() {
    global hoverBtn
    if IsObject(hoverBtn) {
        b := hoverBtn
        hoverBtn := ""
        try b.SetHover(false)
    }
}

Toast(teks, warna := "") {
    static g := 0
    if (warna = "")
        warna := cTeks
    if g {
        try g.Destroy()
    }
    g := Gui("-Caption +AlwaysOnTop +ToolWindow +E0x08000000", "")
    g.BackColor := "2C2C31"
    g.MarginX := 0
    g.MarginY := 0
    lebar := Max(150, 40 + StrLen(teks) * 7)
    g.SetFont("s9 c" warna, "Segoe UI")
    g.AddText("x0 y0 w" lebar " h34 +0x200 Center", teks)
    tw := Round(lebar * D)
    th := Round(34 * D)
    if DllCall("IsWindowVisible", "Ptr", menuku.Hwnd) {
        menuku.GetPos(&mx, &my, &mw, &mh)
        px := mx + (mw - tw) // 2
        py := my + mh - th - 20
    } else {
        MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &r, &b)
        px := (l + r - tw) // 2
        py := b - th - 40
    }
    g.Show("NoActivate x" px " y" py " w" lebar " h34")
    Bingkai(g.Hwnd)
    SetTimer(Hancurkan.Bind(g), -2400)
}

Hancurkan(g) {
    try g.Destroy()
}

; dark input dialog. Returns true on OK (text in hasil), false on cancel.
; pwd = true masks the input (for passwords)
Tanya(&hasil, judul, prompt, awal := "", lebar := 400, pwd := false) {
    static terbuka := false
    global hoverBtn
    if terbuka
        return false
    terbuka := true
    st := {ok: false, selesai: false, val: ""}
    btns := []
    g := Gui("-Caption +AlwaysOnTop +ToolWindow +Owner" menuku.Hwnd, judul)
    g.BackColor := cKartu
    g.MarginX := 0
    g.MarginY := 0
    BuatTeks(g, 22, 18, lebar - 44, 22, judul, "s11 bold c" cTeks)
    BuatTeks(g, 22, 46, lebar - 44, 18, prompt, "s9 norm c" cRedup)
    g.AddPicture("x22 y74 w" (lebar - 44) " h36", "HBITMAP:" BmpRound(lebar - 44, 36, 8, "2C2C31", cKartu))
    g.SetFont("s10 norm c" cTeks, "Segoe UI")
    ed := g.AddEdit("x32 y82 w" (lebar - 64) " h20 -E0x200 Background2C2C31 c" cTeks (pwd ? " Password" : ""), awal)

    Oke(*) {
        st.val := ed.Value
        st.ok := true
        st.selesai := true
    }
    Batal(*) {
        st.selesai := true
    }

    btns.Push(Tombol(g, lebar - 22 - 208, 132, 100, 32, "Cancel", Batal, "sek", cKartu))
    btns.Push(Tombol(g, lebar - 22 - 100, 132, 100, 32, "OK", Oke, "pri", cKartu))
    g.AddButton("Default x-300 y-300 w10 h10", "").OnEvent("Click", Oke)
    g.OnEvent("Escape", Batal)
    g.OnEvent("Close", Batal)

    menuku.GetPos(&mx, &my, &mw, &mh)
    px := mx + (mw - Round(lebar * D)) // 2
    py := my + Round(110 * D)
    g.Show("x" px " y" py " w" lebar " h186")
    Bingkai(g.Hwnd)
    ed.Focus()
    DllCall("SendMessage", "Ptr", ed.Hwnd, "UInt", 0xB1, "Ptr", 0, "Ptr", -1)

    while !st.selesai
        Sleep(40)

    for b in btns {
        if (IsObject(hoverBtn) && ObjPtr(hoverBtn) = ObjPtr(b))
            hoverBtn := ""
        petaTombol.Delete(b.pic.Hwnd)
        petaTombol.Delete(b.lbl.Hwnd)
    }
    g.Destroy()
    terbuka := false
    if st.ok {
        hasil := st.val
        return true
    }
    return false
}

CatatError(e) {
    static n := 0
    n += 1
    if (n > 30)
        return
    try FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " e.Message "  (" e.What ", line " e.Line ")`n", A_ScriptDir "\susun_error.log")
}

; =====================================================================
;  Background work (ONE timer, one shared window list)
; =====================================================================

Tick() {
    static lama := 0
    try {
        if (!singletonH && !ProcessExist("RobloxPlayerBeta.exe"))
            SingletonDiam()   ; hold the lock before the first client starts
        BersihkanKiriman()
        AntiAfkCek()
        MemCek()
        ShutdownCek()
        LogsCek()
        if sembunyi
            return
        mentah := WinGetList("ahk_exe RobloxPlayerBeta.exe")
        PulihkanSlot(mentah)
        senarai := UrutanBaru(mentah)
        ada := Map()
        for h in senarai
            ada[h] := true

        if (senarai.Length != lama) {
            lama := senarai.Length
            if autoSusun
                Susun(senarai)
        }
        if jagaUkuranAktif
            JagaUkuran(ada)
        PantauKlien(senarai, ada)
        NamaOtomatis(senarai)
        TimersCek(senarai, ada)
        TrimCek(senarai)
        RestartMemCek(senarai)
        RelaunchCek(ada.Count)
        LaporanCek(senarai)
        menuTerlihat := DllCall("IsWindowVisible", "Ptr", menuku.Hwnd)
        resSiap := resAktif && webhookAktif
        if (menuTerlihat || resSiap)
            HitungStat(senarai)
        if resSiap
            ResCek(senarai)
        if menuTerlihat
            IsiDaftar(senarai)
        AturStatus(ada.Count)
    } catch as e {
        CatatError(e)
    }
}

AturStatus(n) {
    global jumlahTerakhir
    jumlahTerakhir := n
    teks := "●  " n (targetKlien > 0 ? " / " targetKlien : "") " connected"
    if (statusLbl.Text != teks) {
        warna := (targetKlien > 0 && n < targetKlien) ? cMerah : cHijau
        statusLbl.SetFont("c" warna)
        statusLbl.Text := teks
    }
    jml := n " client" (n = 1 ? "" : "s")
    if (lblJumlah.Text != jml)
        lblJumlah.Text := jml
}

; keeps a stable order: known windows keep their place, new ones go to the end
UrutanBaru(mentah) {
    global urutanKustom
    ada := Map()
    for h in mentah
        ada[h] := true
    hasil := []
    sudah := Map()
    for h in urutanKustom {
        if (ada.Has(h) && !sudah.Has(h)) {
            hasil.Push(h)
            sudah[h] := true
        }
    }
    baru := []
    for h in mentah {
        if !sudah.Has(h)
            baru.Push(h)
    }
    if (baru.Length > 1 && urutanNama.Length) {
        peringkat := []
        for h in baru
            peringkat.Push({r: RankNama(h), h: h})
        Loop peringkat.Length - 1 {
            i := A_Index + 1
            cur := peringkat[i]
            j := i - 1
            while (j >= 1 && peringkat[j].r > cur.r) {
                peringkat[j + 1] := peringkat[j]
                j -= 1
            }
            peringkat[j + 1] := cur
        }
        baru := []
        for p in peringkat
            baru.Push(p.h)
    }
    for h in baru
        hasil.Push(h)
    urutanKustom := hasil
    return hasil
}

RankNama(h) {
    nama := NamaSimpan(h)
    if (nama = "")
        return 9999
    for i, n in urutanNama {
        if (n = nama)
            return i
    }
    return 9999
}

; real name of a window for saving ("" if it has none)
NamaSimpan(h) {
    if asli.Has(h)
        return StrReplace(asli[h], "|", "/")
    try {
        judul := WinGetTitle(h)
        if (judul != "" && judul != "Roblox" && !InStr(judul, "******"))
            return StrReplace(judul, "|", "/")
    }
    return ""
}

SimpanUrutan() {
    teks := ""
    for h in urutanKustom {
        n := NamaSimpan(h)
        if (n != "")
            teks .= (teks = "" ? "" : "|") n
    }
    Simpan("order", "names", teks)
}

NamaKlien(hwnd, pid) {
    if asli.Has(hwnd)
        return asli[hwnd]
    judul := WinGetTitle(hwnd)
    return (judul != "" && judul != "Roblox") ? judul : "Client PID " pid
}

TampilNama(n) {
    return sensorAktif ? SubStr(n, 1, 2) "******" : n
}

; auto-name new clients with the account playing in them, the way RoALT
; does: each client writes its tracker id and user id to the Roblox logs
NamaOtomatis(senarai) {
    for hwnd in senarai {
        if asli.Has(hwnd)
            continue
        if KlienMuda(hwnd)
            continue
        if !namaCoba.Has(hwnd)
            namaCoba[hwnd] := {tries: 60, mulai: A_Now}
        if (namaCoba[hwnd].tries <= 0) {
            namaCoba.Delete(hwnd)
            continue
        }
        namaCoba[hwnd].tries -= 1
        AutoNamaCari(hwnd)
    }
    ada := Map()
    for hwnd in senarai
        ada[hwnd] := true
    for hwnd in namaCoba.Clone()
        if !ada.Has(hwnd)
            namaCoba.Delete(hwnd)
    for hwnd in logTerpakai.Clone()
        if !ada.Has(hwnd)
            logTerpakai.Delete(hwnd)
}

AutoNamaCari(hwnd) {
    global namaCoba, logTerpakai, trackerAlias
    static logsDir := EnvGet("LOCALAPPDATA") "\Roblox\logs"
    if !DirExist(logsDir)
        return
    if !IsSet(trackerAlias)
        trackerAlias := Map()
    info := namaCoba[hwnd]
    dipakai := Map()
    for h2, p in logTerpakai
        dipakai[p] := true
    Loop Files, logsDir "\*.log" {
        if (A_LoopFileTimeModified < info.mulai)
            continue
        if dipakai.Has(A_LoopFileFullPath)
            continue
        try if (FileGetSize(A_LoopFileFullPath) > 20000000)
            continue
        isi := ""
        try isi := FileRead(A_LoopFileFullPath)
        if (isi = "")
            continue
        if RegExMatch(isi, "i)websiteBTId is (\d+)", &bt) {
            if trackerAlias.Has(bt[1]) {
                logTerpakai[hwnd] := A_LoopFileFullPath
                NamaTetapkan(hwnd, trackerAlias[bt[1]])
                return
            }
        }
        if RegExMatch(isi, "i)game_join_loadtime[^\r\n]*userid:\s*(\d+)", &ud) {
            nama := NamaDariUid(ud[1])
            if (nama != "") {
                logTerpakai[hwnd] := A_LoopFileFullPath
                NamaTetapkan(hwnd, nama)
                return
            }
        }
    }
}

NamaTetapkan(hwnd, nama) {
    namaCoba.Delete(hwnd)
    asli[hwnd] := nama
    try WinSetTitle(TampilNama(nama), hwnd)
    SimpanUrutan()
    IsiDaftar(UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe")))
}

NamaDariUid(uid) {
    global uidCache
    if uidCache.Has(uid)
        return uidCache[uid]
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 8000)
        http.Open("GET", "https://users.roblox.com/v1/users/" uid, false)
        http.Send()
        if (http.Status = 200 && RegExMatch(http.ResponseText, '"name"\s*:\s*"((?:[^"\\]|\\.)*)"', &m)) {
            nama := StrReplace(m[1], '\"', '"')
            uidCache[uid] := nama
            return nama
        }
    }
    return ""
}

; a relaunched client takes the name and grid slot of the one that was lost
PulihkanSlot(mentah) {
    if !slotAntrian.Length
        return
    i := slotAntrian.Length
    while (i >= 1) {
        if (A_TickCount - slotAntrian[i].waktu > 900000)
            slotAntrian.RemoveAt(i)
        i -= 1
    }
    for hwnd in mentah {
        if !slotAntrian.Length
            break
        if (dipantau.Has(hwnd) || asli.Has(hwnd))
            continue
        try {
            judul := WinGetTitle(hwnd)
            if (judul != "Roblox" && judul != "")
                continue
        } catch
            continue
        if KlienMuda(hwnd)
            continue
        item := slotAntrian.RemoveAt(1)
        asli[hwnd] := item.nama
        try WinSetTitle(TampilNama(item.nama), hwnd)
        urutanKustom.InsertAt(Min(item.slot, urutanKustom.Length + 1), hwnd)
    }
}

; =====================================================================
;  Arranging windows
; =====================================================================

SusunSekarang(*) {
    senarai := UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe"))
    if !senarai.Length {
        Toast("No Roblox clients found")
        return
    }
    Susun(senarai)
    Toast("Arranged " senarai.Length " clients", cHijau)
}

Susun(senarai := 0) {
    w := ukuranW
    h := ukuranH
    if !senarai
        senarai := UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe"))
    total := senarai.Length
    if !total
        return

    mon := (monitorIdx >= 1 && monitorIdx <= MonitorGetCount()) ? monitorIdx : MonitorGetPrimary()
    MonitorGetWorkArea(mon, &kiri, &atas, &kanan, &bawah)
    maxKolom := Max(1, (kanan - kiri) // w)
    maxBaris := Max(1, (bawah - atas) // h)
    kolom := Min(Ceil(Sqrt(total)), maxKolom)
    if (Ceil(total / kolom) > maxBaris)
        kolom := maxKolom
    perLayar := kolom * maxBaris

    for i, hwnd in senarai {
        try {
            muda := KlienMuda(hwnd)
            if (WinGetMinMax(hwnd) != 0 && !muda)
                WinRestore(hwnd)
            urutan := Mod(i - 1, perLayar)
            ; extra windows are stacked in layers, shifted 30 px
            geser := Mod((i - 1) // perLayar, 10) * 30
            x := kiri + Mod(urutan, kolom) * w + geser
            y := atas + (urutan // kolom) * h + geser
            posisi[hwnd] := [x, y]
            if muda
                DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", 0, "Int", 0, "UInt", 0x15)
            else
                DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x14)
        }
    }
}

; return to the custom size after Maximize then Restore, and forget
; closed windows. New clients are left alone for their first 60 s
; (the join phase), and a window is corrected at most every 30 s.
JagaUkuran(ada) {
    global dipantau
    if !posisi.Count
        return
    hapus := []
    sekarang := A_TickCount
    for hwnd, p in posisi {
        if !ada.Has(hwnd) {
            hapus.Push(hwnd)
            continue
        }
        try {
            if (WinGetMinMax(hwnd) != 0)
                continue
            if (!dipantau.Has(hwnd) || sekarang - dipantau[hwnd].lahir < 60000)
                continue
            if (p.Length >= 3 && sekarang - p[3] < 30000)
                continue
            WinGetPos(,, &lebar, &tinggi, hwnd)
            if (lebar != ukuranW || tinggi != ukuranH) {
                while (p.Length < 3)
                    p.Push(0)
                p[3] := sekarang
                DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", p[1], "Int", p[2], "Int", ukuranW, "Int", ukuranH, "UInt", 0x14)
            }
        }
    }
    for hwnd in hapus
        posisi.Delete(hwnd)
}

IdxPreset() {
    for i, p in presetUkuran {
        if (p[1] = ukuranW && p[2] = ukuranH)
            return i
    }
    return 5
}

TerapkanUkuran(w, h) {
    global ukuranW, ukuranH
    ukuranW := w
    ukuranH := h
    Simpan("layout", "w", w)
    Simpan("layout", "h", h)
    lblUkuran.Text := "Current size  " w " × " h
    Susun()
}

PilihPreset(i) {
    if (i <= 4) {
        TerapkanUkuran(presetUkuran[i][1], presetUkuran[i][2])
        return
    }
    if !Tanya(&v, "Custom size", "Width x height in pixels, for example 400x300", ukuranW "x" ukuranH) {
        segPreset.Pilih(IdxPreset())
        return
    }
    if !RegExMatch(Trim(v), "i)^(\d+)\s*[x×,* ]\s*(\d+)$", &m) {
        Toast("Use a format like 400x300", cMerah)
        segPreset.Pilih(IdxPreset())
        return
    }
    w := Integer(m[1])
    h := Integer(m[2])
    if (w < 100 || h < 100 || w > 3000 || h > 3000) {
        Toast("Size must be between 100 and 3000", cMerah)
        segPreset.Pilih(IdxPreset())
        return
    }
    TerapkanUkuran(w, h)
    segPreset.Pilih(IdxPreset())
}

PilihMonitor(i) {
    global monitorIdx
    monitorIdx := i
    Simpan("layout", "monitor", i)
    AturInfoMonitor()
    Susun()
}

AturInfoMonitor() {
    mon := (monitorIdx >= 1 && monitorIdx <= MonitorGetCount()) ? monitorIdx : MonitorGetPrimary()
    MonitorGetWorkArea(mon, &l, &t, &r, &b)
    lblMonitor.Text := "Work area  " (r - l) " × " (b - t) (mon = MonitorGetPrimary() ? "  ·  primary" : "")
}

ToggleAuto(*) {
    global autoSusun
    autoSusun := !autoSusun
    saklarAuto.Set(autoSusun)
    Simpan("layout", "auto", autoSusun ? "1" : "0")
}

ToggleJaga(*) {
    global jagaUkuranAktif
    jagaUkuranAktif := !jagaUkuranAktif
    saklarJaga.Set(jagaUkuranAktif)
    Simpan("layout", "keep", jagaUkuranAktif ? "1" : "0")
}

; =====================================================================
;  Client list (RAM / CPU / uptime, drag to swap, right-click menu)
; =====================================================================

FmtUp(s) {
    s := Integer(s)
    d := s // 86400
    j := Mod(s, 86400) // 3600
    m := Mod(s, 3600) // 60
    dt := Mod(s, 60)
    if (d > 0)
        return d "d " Format("{:02}", j) "h"
    if (j > 0)
        return j "h " Format("{:02}", m) "m"
    return m "m " Format("{:02}", dt) "s"
}

InfoProses(pid, hitungCpu := true) {
    static cpuLama := Map()
    static nCpu := Max(1, Integer(EnvGet("NUMBER_OF_PROCESSORS") || 1))
    h := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", pid, "Ptr")
    if !h
        return 0
    info := {ram: -1, cpu: -1, up: -1}
    try {
        pmc := Buffer(A_PtrSize = 8 ? 72 : 40, 0)
        NumPut("UInt", pmc.Size, pmc)
        if DllCall("psapi\GetProcessMemoryInfo", "Ptr", h, "Ptr", pmc, "UInt", pmc.Size, "Int")
            info.ram := NumGet(pmc, A_PtrSize = 8 ? 16 : 12, "UPtr") / 1048576
        cre := 0, ext := 0, ker := 0, usr := 0, sekarang := 0
        if DllCall("GetProcessTimes", "Ptr", h, "Int64*", &cre, "Int64*", &ext, "Int64*", &ker, "Int64*", &usr, "Int") {
            DllCall("GetSystemTimeAsFileTime", "Int64*", &sekarang)
            info.up := Max(0, (sekarang - cre) // 10000000)
            if hitungCpu {
                total := ker + usr
                if cpuLama.Has(pid) {
                    lama := cpuLama[pid]
                    dw := sekarang - lama[2]
                    if (dw > 0)
                        info.cpu := Min(100, Max(0, (total - lama[1]) / dw / nCpu * 100))
                }
                if (cpuLama.Count > 200)
                    cpuLama.Clear()
                cpuLama[pid] := [total, sekarang]
            }
        }
    }
    DllCall("CloseHandle", "Ptr", h)
    return info
}

; refresh the client list (called only while the menu is visible)
IsiDaftar(senarai) {
    global klien, cacheBaris
    static kunciLama := ""
    if sedangSeret
        return
    klienBaru := []
    baru := []
    kunci := ""
    for hwnd in senarai {
        try {
            pid := WinGetPID(hwnd)
            nama := TampilNama(NamaKlien(hwnd, pid))
            inf := (statCache.Has(pid) && A_TickCount - statWaktu < 5000) ? statCache[pid] : InfoProses(pid)
            ram := (IsObject(inf) && inf.ram >= 0) ? Format("{:.0f} MB", inf.ram) : "—"
            cpu := (IsObject(inf) && inf.cpu >= 0) ? Format("{:.1f}%", inf.cpu) : "—"
            up := (IsObject(inf) && inf.up >= 0) ? FmtUp(inf.up) : "—"
            klienBaru.Push(hwnd)
            baru.Push([klienBaru.Length, nama, ram, cpu, up])
            kunci .= hwnd ":" nama "|"
        }
    }

    if (kunci != kunciLama || baru.Length != cacheBaris.Length) {
        kunciLama := kunci
        pilihH := 0
        n := lv.GetNext(0)
        if (n && n <= klien.Length)
            pilihH := klien[n]
        klien := klienBaru
        lv.Opt("-Redraw")
        lv.Delete()
        for r in baru
            lv.Add("", r*)
        if pilihH {
            for i, h in klien {
                if (h = pilihH) {
                    lv.Modify(i, "Select Focus")
                    break
                }
            }
        }
        lv.Opt("+Redraw")
    } else {
        for i, r in baru {
            lama := cacheBaris[i]
            if (r[3] != lama[3] || r[4] != lama[4] || r[5] != lama[5])
                lv.Modify(i, "Col3", r[3], r[4], r[5])
        }
    }
    cacheBaris := baru
}

FokusKlik(ctl, baris) {
    if (baris && baris <= klien.Length)
        try WinActivate(klien[baris])
}

IndeksKlien(hwnd) {
    for i, h in klien {
        if (h = hwnd)
            return i
    }
    return 0
}

MenuKlik(ctl, item, isRight, x, y) {
    if (!item || item > klien.Length)
        return
    hwnd := klien[item]
    m := Menu()
    m.Add("Focus", (*) => FokusHwnd(hwnd))
    m.Add("Rename…", (*) => RenameHwnd(hwnd))
    m.Add()
    m.Add("Close window", (*) => TutupHwnd(hwnd))
    m.Add("Force quit", (*) => PaksaHwnd(hwnd))
    m.Show()
}

FokusHwnd(hwnd) {
    try WinActivate(hwnd)
}

TutupHwnd(hwnd) {
    sengaja[hwnd] := true
    try WinClose(hwnd)
}

PaksaHwnd(hwnd) {
    sengaja[hwnd] := true
    try ProcessClose(WinGetPID(hwnd))
}

RenameTerpilih(*) {
    n := lv.GetNext(0)
    if (!n || n > klien.Length) {
        Toast("Select a client in the list first", cKuning)
        return
    }
    RenameHwnd(klien[n])
}

RenameCepat() {
    TampilkanMenu(true)
    Halaman(1)
    RenameTerpilih()
}

RenameHwnd(hwnd) {
    n := IndeksKlien(hwnd)
    awal := asli.Has(hwnd) ? asli[hwnd] : ""
    if !Tanya(&nama, "Rename client", "New name for client " n, awal)
        return
    nama := Trim(nama)
    if (nama = "")
        return
    asli[hwnd] := nama
    try WinSetTitle(TampilNama(nama), hwnd)
    SimpanUrutan()
    IsiDaftar(UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe")))
}

; ---------- drag a row to swap two windows ----------
MulaiSeret(ctl, lParam) {
    global sedangSeret
    asal := NumGet(lParam, A_PtrSize * 3, "Int") + 1   ; NMLISTVIEW.iItem (0-based)
    if (asal < 1 || asal > klien.Length)
        return
    hwndAsal := klien[asal]
    hwndTujuan := 0
    sedangSeret := true
    try {
        while GetKeyState("LButton", "P") {
            baris := BarisDiBawahMouse()
            hwndTujuan := (baris >= 1 && baris <= klien.Length) ? klien[baris] : 0
            if hwndTujuan
                lv.Modify(baris, "Select Vis")
            Sleep(15)
        }
    }
    sedangSeret := false
    if (hwndTujuan && hwndTujuan != hwndAsal)
        TukarPosisi(hwndAsal, hwndTujuan)
    else
        IsiDaftar(UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe")))
}

BarisDiBawahMouse() {
    hti := Buffer(24, 0)                            ; LVHITTESTINFO
    DllCall("GetCursorPos", "Ptr", hti)
    DllCall("ScreenToClient", "Ptr", lv.Hwnd, "Ptr", hti)
    DllCall("SendMessage", "Ptr", lv.Hwnd, "UInt", 0x1012, "Ptr", 0, "Ptr", hti)   ; LVM_HITTEST
    return NumGet(hti, 12, "Int") + 1               ; 0 = no row
}

; swap the grid places of two windows, then re-arrange
TukarPosisi(h1, h2) {
    i := 0
    j := 0
    for n, h in urutanKustom {
        if (h = h1)
            i := n
        else if (h = h2)
            j := n
    }
    if (!i || !j)
        return
    urutanKustom[i] := h2
    urutanKustom[j] := h1
    senarai := UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe"))
    Susun(senarai)
    IsiDaftar(senarai)
    SimpanUrutan()
}

; =====================================================================
;  Streamer mode
; =====================================================================

Sensor(*) {
    global sensorAktif
    sensorAktif := !sensorAktif
    saklarSensor.Set(sensorAktif)
    for hwnd in WinGetList("ahk_exe RobloxPlayerBeta.exe") {
        try {
            judul := WinGetTitle(hwnd)
            ; keep the name already in the window title
            if (!asli.Has(hwnd) && judul != "Roblox" && judul != "" && !InStr(judul, "******"))
                asli[hwnd] := judul
            if asli.Has(hwnd)
                WinSetTitle(TampilNama(asli[hwnd]), hwnd)
        }
    }
    IsiDaftar(UrutanBaru(WinGetList("ahk_exe RobloxPlayerBeta.exe")))
}

; =====================================================================
;  Quick actions
; =====================================================================

SembunyiSemua(*) {
    global sembunyi, tersembunyi
    if sembunyi {
        for h in tersembunyi {
            try WinShow(h)
        }
        tersembunyi := []
        sembunyi := false
        Toast("Clients shown", cHijau)
        return
    }
    daftar := WinGetList("ahk_exe RobloxPlayerBeta.exe")
    if !daftar.Length {
        Toast("No Roblox clients found")
        return
    }
    for h in daftar {
        try WinHide(h)
    }
    tersembunyi := daftar
    sembunyi := true
    Toast("Clients hidden  ·  press F6 to show", cKuning)
}

MinimizeSemua(*) {
    daftar := WinGetList("ahk_exe RobloxPlayerBeta.exe")
    if !daftar.Length {
        Toast("No Roblox clients found")
        return
    }
    adaAktif := false
    for h in daftar {
        try {
            if (WinGetMinMax(h) != -1)
                adaAktif := true
        }
    }
    for h in daftar {
        try {
            if adaAktif
                WinMinimize(h)
            else
                WinRestore(h)
        }
    }
    Toast(adaAktif ? "Clients minimized" : "Clients restored")
}

TutupMacet(*) {
    n := 0
    for h in WinGetList("ahk_exe RobloxPlayerBeta.exe") {
        try {
            if DllCall("IsHungAppWindow", "Ptr", h) {
                ProcessClose(WinGetPID(h))
                n += 1
            }
        }
    }
    Toast(n ? "Closed " n " frozen client(s)" : "No frozen clients", n ? cHijau : cTeks)
}

; =====================================================================
;  Discord webhook
; =====================================================================

ToggleWebhook(*) {
    global webhookAktif
    if (!webhookAktif && webhookUrl = "") {
        AturWebhook()
        if (webhookUrl = "")
            return
    }
    webhookAktif := !webhookAktif
    saklarWebhook.Set(webhookAktif)
    Simpan("webhook", "on", webhookAktif ? "1" : "0")
}

AturWebhook(*) {
    global webhookUrl, webhookAktif
    if !Tanya(&url, "Discord webhook", "Paste your webhook URL", webhookUrl, 560)
        return
    url := Trim(url)
    if (url != "" && !RegExMatch(url, "i)^https://(discord|discordapp)\.com/api/webhooks/")) {
        Toast("That is not a Discord webhook URL", cMerah)
        return
    }
    webhookUrl := url
    Simpan("webhook", "url", url)
    if (url = "" && webhookAktif) {
        webhookAktif := false
        saklarWebhook.Set(false)
        Simpan("webhook", "on", "0")
    }
    AturInfoWebhook()
    Toast("Webhook saved", cHijau)
}

AturInfoWebhook() {
    if (webhookUrl = "") {
        lblWebhook.SetFont("c" cRedup)
        lblWebhook.Text := "Not set"
    } else {
        lblWebhook.SetFont("c" cHijau)
        lblWebhook.Text := "Configured"
    }
}

TesWebhook(*) {
    if (webhookUrl = "") {
        Toast("Set the webhook URL first", cMerah)
        return
    }
    kode := KirimWebhook("✅ Webhook connected", "Test message from Roblox Manager.`nClients now: " jumlahTerakhir, 5763719, true)
    if (kode = 204 || kode = 200)
        Toast("Test message sent", cHijau)
    else
        Toast("Failed to send (" kode ")", cMerah)
}

AksiTarget(n) {
    global targetKlien, dibawahTarget, perluRelaunch
    targetKlien := n
    Simpan("webhook", "target", n)
    if (n = 0) {
        dibawahTarget := false
        perluRelaunch := 0
    }
    AturStatus(jumlahTerakhir)
}

ToggleLaporan(*) {
    global laporanAktif, laporTick
    laporanAktif := !laporanAktif
    laporTick := A_TickCount
    saklarLaporan.Set(laporanAktif)
    Simpan("webhook", "report", laporanAktif ? "1" : "0")
    if (laporanAktif && !webhookAktif)
        Toast("Turn on Webhook alerts to send reports", cKuning)
}

AksiInterval(i) {
    global laporanMenit, laporTick
    laporanMenit := [15, 30, 60][i]
    laporTick := A_TickCount
    Simpan("webhook", "reportmin", laporanMenit)
}

LaporanCek(senarai) {
    global laporTick
    if (!laporanAktif || !webhookAktif || webhookUrl = "")
        return
    if (A_TickCount - laporTick < laporanMenit * 60000)
        return
    laporTick := A_TickCount
    total := 0
    maxUp := 0
    namaUp := "-"
    maxRam := 0
    namaRam := "-"
    for h in senarai {
        try {
            pid := WinGetPID(h)
            inf := InfoProses(pid, false)
            if !IsObject(inf)
                continue
            nama := TampilNama(NamaKlien(h, pid))
            if (inf.ram >= 0) {
                total += inf.ram
                if (inf.ram > maxRam) {
                    maxRam := inf.ram
                    namaRam := nama
                }
            }
            if (inf.up > maxUp) {
                maxUp := inf.up
                namaUp := nama
            }
        }
    }
    isi := "Clients: " senarai.Length (targetKlien > 0 ? " / " targetKlien : "")
    isi .= "`nTotal RAM: " Format("{:.1f} GB", total / 1024)
    isi .= "`nLongest uptime: " namaUp " (" FmtUp(maxUp) ")"
    isi .= "`nMost RAM: " namaRam " (" Format("{:.0f} MB", maxRam) ")"
    KirimWebhook("📊 Status report", isi, 3447003)
}

PantauKlien(senarai, ada) {
    global dibawahTarget, perluRelaunch, remindTick
    static pertama := true
    macetBaru := []
    for i, hwnd in senarai {
        if !dipantau.Has(hwnd) {
            try dipantau[hwnd] := {pid: WinGetPID(hwnd), nama: "", hilang: 0, macet: 0, lapor: false, slot: i, dinamai: false, lahir: A_TickCount, minim: false}
        }
        if !dipantau.Has(hwnd)
            continue
        d := dipantau[hwnd]
        d.hilang := 0
        d.slot := i
        if (autoMinAktif && !sembunyi && !d.minim && A_TickCount - d.lahir >= 20000) {
            try WinMinimize(hwnd)
            d.minim := true
        }
        try {
            d.nama := NamaKlien(hwnd, d.pid)
            d.dinamai := asli.Has(hwnd)
        }
        if DllCall("IsHungAppWindow", "Ptr", hwnd) {
            d.macet += 1
            if (d.macet >= 5 && !d.lapor) {   ; about 10 seconds
                d.lapor := true
                macetBaru.Push("• " TampilNama(d.nama) " — not responding")
            }
        } else {
            d.macet := 0
            d.lapor := false
        }
    }

    hilangBaru := []
    hapus := []
    for hwnd, d in dipantau {
        if ada.Has(hwnd)
            continue
        d.hilang += 1
        if (d.hilang < 2)   ; wait one more check so a short flicker is ignored
            continue
        hapus.Push(hwnd)
        if sengaja.Has(hwnd) {
            sengaja.Delete(hwnd)
            continue
        }
        if ProcessExist("RobloxCrashHandler.exe")
            alasan := "crash (crash handler is running)"
        else if ProcessExist(d.pid)
            alasan := "window disappeared, process still running"
        else
            alasan := "closed / disconnected"
        hilangBaru.Push("• " TampilNama(d.nama) " — " alasan)
        if !pertama {
            perluRelaunch := Min(perluRelaunch + 1, Max(1, targetKlien))
            if d.dinamai
                slotAntrian.Push({nama: d.nama, slot: d.slot, waktu: A_TickCount})
        }
    }
    for hwnd in hapus {
        dipantau.Delete(hwnd)
        if asli.Has(hwnd)
            asli.Delete(hwnd)
    }

    sisa := ada.Count
    waktu := FormatTime(, "yyyy-MM-dd HH:mm:ss")
    if (!pertama && hilangBaru.Length) {
        if (targetKlien > 0) {
            dibawahTarget := (sisa < targetKlien)
            remindTick := A_TickCount
        }
        if webhookAktif {
            judul := "⚠ Client lost (" hilangBaru.Length ")"
            if (targetKlien > 0)
                judul .= "  ·  " sisa "/" targetKlien " running"
            isi := Gabung(hilangBaru) "`n`nRemaining: " sisa " client(s)"
            if (relaunchAktif && relaunchLink != "" && targetKlien > 0)
                isi .= "`nAuto relaunch: on"
            isi .= "`nTime: " waktu
            KirimWebhook(judul, isi, 15548997)
        }
    }
    if (!pertama && webhookAktif && macetBaru.Length)
        KirimWebhook("🟠 Client frozen (" macetBaru.Length ")", Gabung(macetBaru) "`n`nTime: " waktu, 16753920)

    if (!pertama && targetKlien > 0) {
        if (sisa >= targetKlien) {
            if dibawahTarget {
                dibawahTarget := false
                if webhookAktif
                    KirimWebhook("✅ Back to " sisa "/" targetKlien " clients", "All expected clients are running again.`nTime: " waktu, 5763719)
            }
        } else if (dibawahTarget && webhookAktif && A_TickCount - remindTick > 600000) {
            remindTick := A_TickCount
            KirimWebhook("⚠ Still below target", sisa "/" targetKlien " clients running.`nTime: " waktu, 16753920)
        }
    }
    pertama := false
}

Gabung(arr) {
    teks := ""
    for baris in arr
        teks .= (teks = "" ? "" : "`n") baris
    return teks
}

; tunggu = true waits for the answer (used by Send test); otherwise it is sent in the background
KirimWebhook(judul, isi, warna := 15548997, tunggu := false) {
    if (webhookUrl = "")
        return "no URL"
    waktu := FormatTime(A_NowUTC, "yyyy-MM-dd'T'HH:mm:ss'Z'")
    json := '{"embeds":[{"title":"' JsonEsc(judul) '","description":"' JsonEsc(isi) '","color":' warna ',"timestamp":"' waktu '"}]}'
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(5000, 5000, 5000, 8000)
        http.Open("POST", webhookUrl, !tunggu)
        http.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
        http.Send(json)
        if tunggu
            return http.Status
        kiriman.Push({h: http, t: A_TickCount})   ; keep alive until it finishes
        return "sent"
    } catch as e
        return e.Message
}

BersihkanKiriman() {
    i := kiriman.Length
    while (i >= 1) {
        k := kiriman[i]
        if (A_TickCount - k.t > 15000) {          ; give up after 15 s
            kiriman.RemoveAt(i)
        } else {
            try {
                k.h.Status                         ; throws until the answer arrived
                kiriman.RemoveAt(i)
            }
        }
        i -= 1
    }
}

JsonEsc(t) {
    t := StrReplace(t, "\", "\\")
    t := StrReplace(t, '"', '\"')
    t := StrReplace(t, "`r`n", "\n")
    t := StrReplace(t, "`n", "\n")
    t := StrReplace(t, "`t", " ")
    return t
}

; =====================================================================
;  Layout profiles
; =====================================================================

SimpanDaftarProfil() {
    teks := ""
    for n in profilDaftar
        teks .= (teks = "" ? "" : "|") n
    Simpan("profiles", "names", teks)
}

AturInfoProfil() {
    if (profilAktif != "") {
        lblProfil.SetFont("c" cHijau)
        lblProfil.Text := "Active: " profilAktif
    } else {
        lblProfil.SetFont("c" cRedup)
        lblProfil.Text := profilDaftar.Length ? (profilDaftar.Length " saved") : "No profiles yet"
    }
}

ProfilSimpan(*) {
    global profilAktif
    if !Tanya(&nama, "Save profile", "Name for the current layout settings", profilAktif)
        return
    nama := SubStr(Trim(RegExReplace(nama, "[|\[\]=\r\n]", "")), 1, 24)
    if (nama = "")
        return
    ada := false
    for x in profilDaftar {
        if (x = nama) {
            ada := true
            nama := x
            break
        }
    }
    if (!ada && profilDaftar.Length >= 20) {
        Toast("Maximum 20 profiles", cMerah)
        return
    }
    sek := "p_" nama
    Simpan(sek, "w", ukuranW)
    Simpan(sek, "h", ukuranH)
    Simpan(sek, "monitor", monitorIdx)
    Simpan(sek, "auto", autoSusun ? "1" : "0")
    Simpan(sek, "keep", jagaUkuranAktif ? "1" : "0")
    Simpan(sek, "target", targetKlien)
    if !ada {
        profilDaftar.Push(nama)
        SimpanDaftarProfil()
    }
    profilAktif := nama
    Simpan("profiles", "active", nama)
    AturInfoProfil()
    Toast("Profile saved: " nama, cHijau)
}

ProfilMuat(*) {
    if !profilDaftar.Length {
        Toast("No profiles yet. Use Save first", cKuning)
        return
    }
    m := Menu()
    for n in profilDaftar {
        m.Add(n, ProfilTerapkan.Bind(n))
        if (n = profilAktif)
            m.Check(n)
    }
    m.Show()
}

ProfilTerapkan(nama, *) {
    global ukuranW, ukuranH, monitorIdx, autoSusun, jagaUkuranAktif, profilAktif
    sek := "p_" nama
    ukuranW := BacaAngka(sek, "w", ukuranW, 100, 3000)
    ukuranH := BacaAngka(sek, "h", ukuranH, 100, 3000)
    mi := BacaAngka(sek, "monitor", monitorIdx, 1, 16)
    monitorIdx := (mi <= MonitorGetCount()) ? mi : MonitorGetPrimary()
    autoSusun := Baca(sek, "auto", autoSusun ? "1" : "0") = "1"
    jagaUkuranAktif := Baca(sek, "keep", jagaUkuranAktif ? "1" : "0") = "1"
    Simpan("layout", "w", ukuranW)
    Simpan("layout", "h", ukuranH)
    Simpan("layout", "monitor", monitorIdx)
    Simpan("layout", "auto", autoSusun ? "1" : "0")
    Simpan("layout", "keep", jagaUkuranAktif ? "1" : "0")

    segPreset.Pilih(IdxPreset())
    lblUkuran.Text := "Current size  " ukuranW " × " ukuranH
    segMonitor.Pilih(monitorIdx)
    AturInfoMonitor()
    saklarAuto.Set(autoSusun)
    saklarJaga.Set(jagaUkuranAktif)
    t := BacaAngka(sek, "target", targetKlien, 0, 64)
    stepTarget.Set(t)
    AksiTarget(t)

    profilAktif := nama
    Simpan("profiles", "active", nama)
    AturInfoProfil()
    Susun()
    Toast("Profile loaded: " nama, cHijau)
}

ProfilHapus(*) {
    if !profilDaftar.Length {
        Toast("No profiles to delete", cKuning)
        return
    }
    m := Menu()
    for n in profilDaftar
        m.Add(n, ProfilHapusNama.Bind(n))
    m.Show()
}

ProfilHapusNama(nama, *) {
    global profilAktif
    for i, n in profilDaftar {
        if (n = nama) {
            profilDaftar.RemoveAt(i)
            break
        }
    }
    try IniDelete(iniFile, "p_" nama)
    SimpanDaftarProfil()
    if (profilAktif = nama) {
        profilAktif := ""
        Simpan("profiles", "active", "")
    }
    AturInfoProfil()
    Toast("Profile deleted: " nama, cKuning)
}

; =====================================================================
;  High RAM / CPU alerts
; =====================================================================

ToggleRes(*) {
    global resAktif
    resAktif := !resAktif
    resState.Clear()
    saklarRes.Set(resAktif)
    Simpan("resource", "on", resAktif ? "1" : "0")
    if (resAktif && !webhookAktif)
        Toast("Turn on Webhook alerts to send these alerts", cKuning)
}

AksiRam(n) {
    global resRamMb
    resRamMb := n
    resState.Clear()
    Simpan("resource", "ram", n)
}

AksiCpu(n) {
    global resCpu
    resCpu := n
    resState.Clear()
    Simpan("resource", "cpu", n)
}

; sample RAM / CPU / uptime of every client ONCE per tick (shared by the list and the alerts)
HitungStat(senarai) {
    global statWaktu
    statCache.Clear()
    for hwnd in senarai {
        try {
            pid := WinGetPID(hwnd)
            inf := InfoProses(pid)
            if IsObject(inf)
                statCache[pid] := inf
        }
    }
    statWaktu := A_TickCount
}

; RAM: over the limit for 2 checks (~4 s). CPU: over the limit for 5 checks (~10 s).
; One alert per episode, repeated every 10 minutes while it stays high.
ResCek(senarai) {
    sekarang := A_TickCount
    baris := []
    hidup := Map()
    for hwnd in senarai {
        pid := 0
        try pid := WinGetPID(hwnd)
        if !pid
            continue
        hidup[pid] := true
        if !statCache.Has(pid)
            continue
        inf := statCache[pid]
        if !resState.Has(pid)
            resState[pid] := {ramN: 0, cpuN: 0, ramT: 0, cpuT: 0}
        s := resState[pid]
        nama := "Client PID " pid
        try nama := TampilNama(NamaKlien(hwnd, pid))

        if (inf.ram >= resRamMb) {
            s.ramN += 1
            if (s.ramN >= 2 && (s.ramT = 0 || sekarang - s.ramT > 600000)) {
                s.ramT := sekarang
                baris.Push("• " nama " — RAM " Format("{:.2f} GB", inf.ram / 1024) " (limit " Format("{:.1f} GB", resRamMb / 1024) ")")
            }
        } else if (inf.ram < resRamMb * 0.9) {
            s.ramN := 0
            s.ramT := 0
        }

        if (inf.cpu >= resCpu) {
            s.cpuN += 1
            if (s.cpuN >= 5 && (s.cpuT = 0 || sekarang - s.cpuT > 600000)) {
                s.cpuT := sekarang
                baris.Push("• " nama " — CPU " Format("{:.0f}%", inf.cpu) " (limit " resCpu "%)")
            }
        } else if (inf.cpu >= 0 && inf.cpu < resCpu * 0.9) {
            s.cpuN := 0
            s.cpuT := 0
        }
    }

    hapus := []
    for pid in resState {
        if !hidup.Has(pid)
            hapus.Push(pid)
    }
    for pid in hapus
        resState.Delete(pid)

    if baris.Length
        KirimWebhook("🔥 High resource usage (" baris.Length ")", Gabung(baris) "`n`nTime: " FormatTime(, "yyyy-MM-dd HH:mm:ss"), 16753920)
}

; =====================================================================
;  Auto relaunch (with RoALT's crash breaker)
; =====================================================================

ToggleRelaunch(*) {
    global relaunchAktif, perluRelaunch
    if (!relaunchAktif && relaunchLink = "") {
        AturLink()
        if (relaunchLink = "")
            return
    }
    relaunchAktif := !relaunchAktif
    perluRelaunch := 0
    saklarRelaunch.Set(relaunchAktif)
    Simpan("relaunch", "on", relaunchAktif ? "1" : "0")
    if (relaunchAktif && targetKlien = 0)
        Toast("Set Expected clients above 0 on the Alerts page", cKuning)
}

AturLink(*) {
    global relaunchLink, relaunchAktif
    if !Tanya(&link, "Game link", "Place ID, roblox:// link or game URL", relaunchLink, 560)
        return
    relaunchLink := Trim(link)
    Simpan("relaunch", "link", relaunchLink)
    if (relaunchLink = "" && relaunchAktif) {
        relaunchAktif := false
        saklarRelaunch.Set(false)
        Simpan("relaunch", "on", "0")
    }
    AturInfoLink()
    Toast("Link saved", cHijau)
}

AturInfoLink() {
    if (relaunchLink = "") {
        lblLink.SetFont("c" cRedup)
        lblLink.Text := "Not set"
    } else {
        lblLink.SetFont("c" cHijau)
        lblLink.Text := StrLen(relaunchLink) > 42 ? SubStr(relaunchLink, 1, 42) "…" : relaunchLink
    }
}

AksiJeda(n) {
    global relaunchJeda
    relaunchJeda := n
    Simpan("relaunch", "delay", n)
}

LinkRoblox(l) {
    l := Trim(l)
    if (l = "")
        return ""
    if RegExMatch(l, "^\d+$")
        return "roblox://experiences/start?placeId=" l
    if (SubStr(l, 1, 9) = "roblox://")
        return l
    if RegExMatch(l, "i)roblox\.com/games/(\d+)", &m) {
        kode := ""
        if RegExMatch(l, "i)privateServerLinkCode=([\w-]+)", &c)
            kode := "&linkCode=" c[1]
        return "roblox://experiences/start?placeId=" m[1] kode
    }
    return l
}

; one client at a time, only for clients that were lost, never above the expected count
RelaunchCek(n) {
    global perluRelaunch, lastLaunch, countLaunch, breakLuncir, breakTahan
    if (!relaunchAktif || relaunchLink = "" || targetKlien <= 0 || perluRelaunch <= 0 || sembunyi)
        return
    if (n >= targetKlien) {
        perluRelaunch := 0
        return
    }
    sekarang := A_TickCount
    if (sekarang - mulaiScript < 60000)
        return
    if (lastLaunch && sekarang - lastLaunch < relaunchJeda * 1000)
        return
    if (lastLaunch && n <= countLaunch && sekarang - lastLaunch < 90000)
        return
    if !SingletonDiam()   ; never launch while a running client holds the single-instance lock
        return
    ; crash breaker: too many relaunches in 10 minutes pauses the relaunch
    if (breakerMax > 0) {
        if (sekarang < breakTahan)
            return
        i := 1
        while (i <= breakLuncir.Length) {
            if (sekarang - breakLuncir[i] > 600000)
                breakLuncir.RemoveAt(i)
            else
                i += 1
        }
        if (breakLuncir.Length >= breakerMax) {
            breakTahan := sekarang + 600000
            breakLuncir := []
            if webhookAktif
                KirimWebhook("⛔ Crash breaker", "Too many relaunches in 10 minutes — auto relaunch paused for 10 minutes.`nTime: " FormatTime(, "yyyy-MM-dd HH:mm:ss"), 16753920)
            return
        }
        breakLuncir.Push(sekarang)
    }
    KunciLoginMulai()
    SetTimer(LepasKunciLogin, -45000)
    LuncirUri(LinkRoblox(relaunchLink))
    lastLaunch := sekarang
    countLaunch := n
    perluRelaunch -= 1
    if webhookAktif
        KirimWebhook("🔁 Relaunching client", "Running: " n "/" targetKlien "`nTime: " FormatTime(, "yyyy-MM-dd HH:mm:ss"), 3447003)
}

; =====================================================================
;  RoALT-inspired: panic stop, client timers, trim, high-memory restart,
;  auto-shutdown, log cleaner
; =====================================================================

; RoALT's panic hotkey: hold F12, closes every client and stops the relaunch queue
PanicHold() {
    if !WinGetList("ahk_exe RobloxPlayerBeta.exe").Length
        return
    ToolTip("Holding F12 — release to cancel")
    if KeyWait("F12", "T0.5") {
        ToolTip()
        return
    }
    ToolTip()
    PanicSekarang()
}

PanicSekarang() {
    global perluRelaunch, slotAntrian, breakLuncir, breakTahan
    wins := WinGetList("ahk_exe RobloxPlayerBeta.exe")
    if !wins.Length {
        Toast("No Roblox clients found")
        return
    }
    perluRelaunch := 0
    slotAntrian := []
    breakLuncir := []
    breakTahan := 0
    for h in wins {
        sengaja[h] := true
        try WinClose(h)
    }
    Sleep(1500)
    while ProcessExist("RobloxPlayerBeta.exe") {
        ProcessClose("RobloxPlayerBeta.exe")
        Sleep(300)
    }
    Toast("All Roblox clients closed", cMerah)
    if webhookAktif
        KirimWebhook("🛑 Panic stop", wins.Length " client(s) closed, relaunch queue cleared.`nTime: " FormatTime(, "yyyy-MM-dd HH:mm:ss"), 15548997)
}

; close a client on purpose and hand its name and slot to the next launch
KlikUlang(hwnd, alasan) {
    global perluRelaunch
    nama := "Client"
    slot := 0
    try {
        nama := TampilNama(NamaKlien(hwnd, WinGetPID(hwnd)))
        slot := IndeksKlien(hwnd)
    }
    if asli.Has(hwnd)
        slotAntrian.Push({nama: asli[hwnd], slot: slot, waktu: A_TickCount})
    sengaja[hwnd] := true
    try WinClose(hwnd)
    if (relaunchAktif && relaunchLink != "" && targetKlien > 0)
        perluRelaunch := Min(perluRelaunch + 1, Max(1, targetKlien))
    if webhookAktif
        KirimWebhook("🔁 Client restarted", "• " nama " — " alasan "`nTime: " FormatTime(, "yyyy-MM-dd HH:mm:ss"), 3447003)
}

; RoALT's timers: restart every N hours, close after N hours; never the client in front
TimersCek(senarai, ada) {
    global mulaiKlien
    if (!restartOn && !closeRunOn)
        return
    sekarang := A_TickCount
    for hwnd in senarai {
        if !mulaiKlien.Has(hwnd)
            mulaiKlien[hwnd] := sekarang
    }
    hapus := []
    for hwnd in mulaiKlien {
        if !ada.Has(hwnd)
            hapus.Push(hwnd)
    }
    for h in hapus
        mulaiKlien.Delete(h)
    if sembunyi
        return
    aktif := WinExist("A")
    for hwnd in senarai {
        if (hwnd = aktif)
            continue
        usia := sekarang - mulaiKlien[hwnd]
        if (restartOn && usia >= restartJam * 3600000) {
            mulaiKlien[hwnd] := sekarang
            KlikUlang(hwnd, "scheduled restart (" restartJam " h)")
        } else if (closeRunOn && usia >= closeRunJam * 3600000) {
            TutupHwnd(hwnd)
            mulaiKlien.Delete(hwnd)
            Toast("Closed a client after " closeRunJam " h", cKuning)
        }
    }
}

; RoALT's working-set trim: empty the working set of background clients
TrimCek(senarai) {
    global waktuTrim
    if !trimOn
        return
    if (A_TickCount - waktuTrim < trimMenit * 60000)
        return
    waktuTrim := A_TickCount
    TrimSekarang(false)
}

TrimSekarang(manual := false) {
    aktif := WinExist("A")
    n := 0
    for hwnd in WinGetList("ahk_exe RobloxPlayerBeta.exe") {
        if (hwnd = aktif || KlienMuda(hwnd))
            continue
        try {
            h := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", WinGetPID(hwnd), "Ptr")
            if h {
                DllCall("psapi\EmptyWorkingSet", "Ptr", h)
                DllCall("CloseHandle", "Ptr", h)
                n += 1
            }
        }
    }
    if manual
        Toast(n ? "Trimmed " n " client(s)" : "No background clients", cHijau)
    return n
}

; RoALT's "restart on high memory": restart a client that stays over the limit
RestartMemCek(senarai) {
    global memBesar
    if !restartMemOn
        return
    for hwnd in senarai {
        try {
            if KlienMuda(hwnd, 300000)
                continue
            inf := InfoProses(WinGetPID(hwnd), false)
            if (!IsObject(inf) || inf.ram < 0)
                continue
            if (inf.ram >= restartMemMb) {
                n := memBesar.Has(hwnd) ? memBesar[hwnd] + 1 : 1
                if (n >= 2) {
                    memBesar.Delete(hwnd)
                    KlikUlang(hwnd, "RAM " Format("{:.1f} GB", inf.ram / 1024) " (limit " Format("{:.1f} GB", restartMemMb / 1024) ")")
                } else {
                    memBesar[hwnd] := n
                }
            } else if (inf.ram < restartMemMb * 0.9 && memBesar.Has(hwnd)) {
                memBesar.Delete(hwnd)
            }
        }
    }
}

; RoALT's auto-shutdown timer: close the clients, then shut the PC down (once)
ShutdownCek() {
    global shutdownSelesai, perluRelaunch
    if (!shutdownOn || shutdownSelesai)
        return
    if !RegExMatch(shutdownJam, "^(\d{1,2}):(\d{2})$", &m)
        return
    t := FormatTime(, "HHmm")
    cur := Integer(SubStr(t, 1, 2)) * 60 + Integer(SubStr(t, 3, 2))
    if (cur != Integer(m[1]) * 60 + Integer(m[2]))
        return
    shutdownSelesai := true
    for h in WinGetList("ahk_exe RobloxPlayerBeta.exe") {
        sengaja[h] := true
        try WinClose(h)
    }
    perluRelaunch := 0
    if webhookAktif
        KirimWebhook("⏻ Auto shutdown", "All clients closed. The PC shuts down in 60 seconds (shutdown /a cancels).`nTime: " FormatTime(, "yyyy-MM-dd HH:mm:ss"), 15548997)
    Run("shutdown /s /t 60")
}

; RoALT's hourly Roblox log cleaner: logs older than a day
LogsCek() {
    global waktuLogs
    if !logsOn
        return
    if (A_TickCount - waktuLogs < 3600000)
        return
    waktuLogs := A_TickCount
    dir := EnvGet("LOCALAPPDATA") "\Roblox\logs"
    if !DirExist(dir)
        return
    batas := DateAdd(A_Now, -1, "days")
    Loop Files, dir "\*.*" {
        if (A_LoopFileTimeModified < batas)
            try FileDelete(A_LoopFileFullPath)
    }
}

; ---------- page 7 / 8 toggles ----------

ToggleRestart(*) {
    global restartOn
    restartOn := !restartOn
    saklarRestart.Set(restartOn)
    Simpan("timers", "restart", restartOn ? "1" : "0")
}

AksiRestartJam(n) {
    global restartJam
    restartJam := n
    Simpan("timers", "restarth", n)
}

ToggleCloseRun(*) {
    global closeRunOn
    closeRunOn := !closeRunOn
    saklarCloseRun.Set(closeRunOn)
    Simpan("timers", "closerun", closeRunOn ? "1" : "0")
}

AksiCloseRunJam(n) {
    global closeRunJam
    closeRunJam := n
    Simpan("timers", "closerunh", n)
}

AksiBreaker(n) {
    global breakerMax, breakTahan
    breakerMax := n
    breakTahan := 0
    Simpan("timers", "breaker", n)
}

ToggleShutdown(*) {
    global shutdownOn, shutdownSelesai
    shutdownOn := !shutdownOn
    shutdownSelesai := false
    saklarShutdown.Set(shutdownOn)
    Simpan("timers", "shutdown", shutdownOn ? "1" : "0")
}

AturShutdown(*) {
    global shutdownJam
    if !Tanya(&v, "Shutdown time", "24-hour time, for example 02:30", shutdownJam)
        return
    if !RegExMatch(Trim(v), "^([01]?\d|2[0-3]):([0-5]\d)$", &m) {
        Toast("Use a 24-hour time like 02:30", cMerah)
        return
    }
    shutdownJam := Format("{:02}:{:02}", Integer(m[1]), Integer(m[2]))
    Simpan("timers", "shuttime", shutdownJam)
    lblShutdown.Text := "Shutdown at " shutdownJam
    Toast("Shutdown time saved", cHijau)
}

ToggleTrim(*) {
    global trimOn, waktuTrim
    trimOn := !trimOn
    waktuTrim := A_TickCount
    saklarTrim.Set(trimOn)
    Simpan("upkeep", "trim", trimOn ? "1" : "0")
}

AksiTrimMenit(n) {
    global trimMenit
    trimMenit := n
    Simpan("upkeep", "trimmin", n)
}

ToggleRestartMem(*) {
    global restartMemOn, memBesar
    restartMemOn := !restartMemOn
    memBesar := Map()
    saklarRestartMem.Set(restartMemOn)
    Simpan("upkeep", "restartmem", restartMemOn ? "1" : "0")
}

AksiRestartMem(n) {
    global restartMemMb, memBesar
    restartMemMb := n
    memBesar := Map()
    Simpan("upkeep", "restartmemmb", n)
}

ToggleLogs(*) {
    global logsOn, waktuLogs
    logsOn := !logsOn
    waktuLogs := A_TickCount
    saklarLogs.Set(logsOn)
    Simpan("upkeep", "logs", logsOn ? "1" : "0")
}

ToggleAutoMin(*) {
    global autoMinAktif
    autoMinAktif := !autoMinAktif
    saklarAutoMin.Set(autoMinAktif)
    Simpan("upkeep", "automin", autoMinAktif ? "1" : "0")
}

; =====================================================================
;  Accounts page (multi-instance launcher, RoALT-style)
; =====================================================================

; load the saved accounts. The cookie is DPAPI-encrypted, so it can only
; be read by this Windows user on this PC
AkunMuat() {
    global akunDaftar
    akunDaftar := []
    if !FileExist(akunFile)
        return
    isi := ""
    try isi := FileRead(akunFile, "UTF-8")
    if (isi = "")
        return
    baris := StrSplit(isi, "`n", "`r")
    i := 0
    while (i + 4 <= baris.Length) {
        alias := Trim(baris[i + 1])
        target := Trim(baris[i + 2])
        user := Trim(baris[i + 3])
        cookie := Trim(baris[i + 4])
        i += 4
        if (alias = "")
            continue
        akunDaftar.Push({alias: alias, target: target, user: user, cookie: cookie})
    }
}

AkunSimpan() {
    teks := ""
    for a in akunDaftar
        teks .= a.alias "`n" a.target "`n" a.user "`n" a.cookie "`n"
    try FileDelete(akunFile)
    try FileAppend(teks, akunFile, "UTF-8")
    DllCall("CryptProtectData" = "" ? "Sleep" : "Sleep", "UInt", 0)
}

IsiDaftarAkun() {
    lvAkun.Delete()
    for i, a in akunDaftar {
        cek := (a.cookie != "") ? "OK" : "no cookie"
        target := (a.target = "") ? "—" : ((StrLen(a.target) > 24) ? SubStr(a.target, 1, 24) "…" : a.target)
        lvAkun.Add("", i, a.alias, a.user, target, cek)
    }
}

; double-click an account in the list -> queue its launch
AkunKlikLuncir(ctl, item) {
    if !(IsInteger(item) && item >= 1 && item <= akunDaftar.Length)
        return
    AkunAntreMulai(item)
}

; the list row selected in the Accounts page (0 = none selected)
AkunPilihan() {
    sel := lvAkun.GetNext(0)
    if (!sel || sel > akunDaftar.Length) {
        Toast("Select an account in the list first", cKuning)
        return 0
    }
    return sel
}

; button handlers: they act on the selected account
AkunLuncirTerpilih(*) {
    i := AkunPilihan()
    if i
        AkunAntreMulai(i)
}

AkunAntreMulai(i := 0) {
    global akunAntre, akunAntreWaktu
    if (!i || i > akunDaftar.Length) {
        i := AkunPilihan()
        if !i
            return
    }
    akunAntre.Push(i)
    akunAntreWaktu := A_TickCount
    Toast("Queueing launch for " akunDaftar[i].alias " (" akunAntre.Length " in queue)", cKuning)
}

AkunVerifikasi(*) {
    sel := lvAkun.GetNext(0)
    if (sel && sel <= akunDaftar.Length) {
        nama := AkunCek(sel)
        Toast(nama != "" ? nama ": cookie OK" : "Cookie invalid or expired", nama != "" ? cHijau : cMerah)
        return
    }
    n := akunDaftar.Length
    if !n {
        Toast("No accounts yet", cKuning)
        return
    }
    ok := 0
    for i, a in akunDaftar {
        if (AkunCek(i) != "")
            ok += 1
    }
    Toast(ok " / " n " cookies still valid", ok = n ? cHijau : cKuning)
}

AkunAturTarget(*) {
    i := AkunPilihan()
    if !i
        return
    a := akunDaftar[i]
    if !Tanya(&t, "Set target", "Game for " a.alias ": place ID, game URL or share link (empty = home)", a.target, 560)
        return
    t := Trim(t)
    if (t != "" && !RegExMatch(t, "i)^(\d+|roblox://|https?://)")) {
        Toast("That does not look like a game link", cMerah)
        return
    }
    akunDaftar[i].target := t
    AkunSimpan()
    IsiDaftarAkun()
    Toast("Target saved for " a.alias, cHijau)
}

AkunMenu(ctl, item, isRight, x, y) {
    if (!item || item > akunDaftar.Length)
        return
    i := item
    m := Menu()
    m.Add("Launch", (*) => AkunLuncir(i))
    m.Add("Rename…", (*) => AkunGantiNama(i))
    m.Add()
    m.Add("Delete", (*) => AkunHapus(i))
    m.Show()
}

AkunTambahCookie(*) {
    if !Tanya(&isi, "Add account", "Paste the .ROBLOSECURITY cookie value", "", 560, true)
        return
    isi := Trim(isi)
    if (StrLen(isi) < 100) {
        Toast("That does not look like a Roblox cookie", cMerah)
        return
    }
    nama := ""
    info := AkunInfoCookie(isi)
    if (info.nama != "")
        nama := info.nama
    else if !Tanya(&nama, "Account name", "Alias for this account", "", 400)
        return
    nama := Trim(nama)
    if (nama = "")
        return
    akunDaftar.Push({alias: nama, target: info.target, user: info.nama, cookie: DPProtect(isi)})
    AkunSimpan()
    IsiDaftarAkun()
    Toast("Account added: " nama, cHijau)
}

; who the cookie belongs to + optionally a game link to launch
AkunInfoCookie(cookie) {
    global uidCache
    out := {nama: "", target: ""}
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 10000)
        http.Open("GET", "https://users.roblox.com/v1/users/authenticated", false)
        http.SetRequestHeader("Cookie", ".ROBLOSECURITY=" cookie)
        http.Send()
        if (http.Status = 200 && RegExMatch(http.ResponseText, '"name"\s*:\s*"((?:[^"\\]|\\.)*)"', &m))
            out.nama := StrReplace(m[1], '\"', '"')
    }
    if (out.nama != "")
        uidCache[ExtractUid(cookie)] := out.nama
    return out
}

ExtractUid(cookie) {
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 8000)
        http.Open("GET", "https://users.roblox.com/v1/users/authenticated", false)
        http.SetRequestHeader("Cookie", ".ROBLOSECURITY=" cookie)
        http.Send()
        if (http.Status = 200 && RegExMatch(http.ResponseText, '"id"\s*:\s*(\d+)', &m))
            return m[1]
    }
    return ""
}

AkunTambahLogin(*) {
    global loginGui, loginWvc, loginWv, loginDir, loginMulai, loginCookie, loginCekN, loginSalahN, singletonH
    if loginGui {
        try {
            loginGui.Destroy()
        }
        loginGui := 0
        loginWvc := 0
        loginWv := 0
        try DirDelete(loginDir, true)
        loginDir := ""
    }
    loginCookie := ""
    loginCekN := 0
    loginSalahN := 0
    loginDir := A_Temp "\rbxmgr_login_" Random(10000, 99999)
    DirCreate(loginDir)
    loginGui := Gui("+Resize -Caption +AlwaysOnTop", "Roblox login")
    loginGui.BackColor := cKartu
    loginGui.MarginX := 0
    loginGui.MarginY := 0
    BuatTeks(loginGui, 16, 12, 360, 20, "Log in to Roblox — the window closes itself", "s10 bold c" cTeks)
    BuatTeks(loginGui, 16, 34, 360, 16, "Close this window to cancel. 2FA works here.", "s8 norm c" cRedup)
    loginWvc := 0
    loginWv := 0
    loginMulai := A_TickCount
    loginGui.OnEvent("Close", LoginBatal)
    loginGui.OnEvent("Size", LoginSizeGui)
    loginGui.Show("w600 h616")
    Bingkai(loginGui.Hwnd)
    WebView2.create(loginGui.Hwnd, LoginWebSiap, , loginDir)
    SetTimer(LoginCek, 1000)
}

; the WebView2 controller is ready: size it and open the Roblox login
LoginWebSiap(wvc) {
    global loginWvc, loginWv, loginGui
    if !loginGui {
        try wvc.Close()
        return
    }
    loginWvc := wvc
    loginWv := wvc.CoreWebView2
    LoginAturUkuran()
    try loginWv.Navigate("https://www.roblox.com/login")
}

; keep the browser area below the header text, filling the rest
LoginAturUkuran() {
    global loginWvc, loginGui
    if !loginWvc
        return
    try {
        loginGui.GetClientPos(,, &cw, &ch)
        rc := Buffer(16, 0)
        NumPut("Int", 0, "Int", Round(56 * D), "Int", cw, "Int", ch, rc)
        loginWvc.Bounds := rc
    }
}

LoginSizeGui(gui, minmax, w, h) {
    LoginAturUkuran()
}

LoginBatal(*) {
    LoginTutup(false)
}

; poll the browser's cookies; when .ROBLOSECURITY appears, add the account
LoginCek() {
    global loginGui, loginWv, loginMulai, loginCookie, loginCekN
    if !loginGui
        return
    if (A_TickCount - loginMulai > 300000) {   ; 5 minutes
        LoginTutup(true)
        return
    }
    loginCekN += 1
    if (loginWv = 0) {
        if (loginCekN > 30) {   ; the browser never started
            Toast("WebView2 could not start — use Add cookie instead", cMerah)
            LoginTutup(true)
        }
        return
    }
    if (loginCookie != "")
        return
    if (loginCekN < 5)
        return
    loginCekN := 0
    try loginWv.CookieManager.GetCookiesAsync("https://www.roblox.com").then(LoginCookies)
}

LoginCookies(list) {
    global loginCookie
    try {
        n := list.Count
        Loop n {
            c := list.GetValueAtIndex(A_Index - 1)
            if (c.Name = ".ROBLOSECURITY" && c.Value != "") {
                loginCookie := c.Value
                break
            }
        }
    }
    if (loginCookie != "")
        LoginTutup(false)
}

LoginTutup(batal) {
    global loginGui, loginWvc, loginWv, loginDir, loginCookie
    SetTimer(LoginCek, 0)
    try loginWvc.Close()
    loginWvc := 0
    loginWv := 0
    try {
        if loginGui
            loginGui.Destroy()
    }
    loginGui := 0
    loginWvc := 0
    loginWv := 0
    try DirDelete(loginDir, true)
    loginDir := ""
    if (batal || loginCookie = "")
        return
    if (StrLen(loginCookie) < 100) {
        Toast("Login did not produce a valid cookie", cMerah)
        return
    }
    info := AkunInfoCookie(loginCookie)
    nama := info.nama
    if (nama = "")
        nama := "Account " (akunDaftar.Length + 1)
    akunDaftar.Push({alias: nama, target: info.target, user: info.nama, cookie: DPProtect(loginCookie)})
    AkunSimpan()
    IsiDaftarAkun()
    Toast("Account added: " nama, cHijau)
}

AkunGantiNama(i) {
    global akunDaftar
    a := akunDaftar[i]
    if !Tanya(&nama, "Rename account", "New alias", a.alias)
        return
    nama := SubStr(Trim(RegExReplace(nama, "[|\[\]=\r\n]", "")), 1, 32)
    if (nama = "")
        return
    akunDaftar[i].alias := nama
    AkunSimpan()
    IsiDaftarAkun()
    Toast("Renamed to " nama, cHijau)
}

AkunHapus(i := 0) {
    global akunDaftar
    if (!i || i > akunDaftar.Length) {
        i := AkunPilihan()
        if !i
            return
    }
    if !Yakin("Delete account?", akunDaftar[i].alias " will be removed (its cookie stays valid in Roblox).", "Delete")
        return
    nama := akunDaftar[i].alias
    akunDaftar.RemoveAt(i)
    AkunSimpan()
    IsiDaftarAkun()
    Toast("Deleted " nama, cKuning)
}

; one launch per second so two clients never start at the same moment
AkunAntreCek() {
    global akunAntre, akunAntreWaktu
    if !akunAntre.Length
        return
    if (A_TickCount - akunAntreWaktu < 1000)
        return
    i := akunAntre.RemoveAt(1)
    if (i > akunDaftar.Length)
        return
    AkunLuncir(i)
}

; hold the ROBLOX_singletonEvent mutex so this PC can run several
; clients; silent (no dialog) when another tool already holds it
SingletonSiap() {
    global singletonH
    SingletonDiam()
    return singletonH != 0
}

AkunLuncir(i) {
    global akunDaftar, trackerAlias
    if (i > akunDaftar.Length)
        return
    a := akunDaftar[i]
    if (a.cookie = "") {
        Toast("This account has no cookie yet", cMerah)
        return
    }
    cookie := DPUnprotect(a.cookie)
    if (cookie = "") {
        Toast("Could not decrypt the cookie — add the account again", cMerah)
        return
    }
    tiket := TiketAuth(cookie)
    if (tiket = "") {
        Toast("Sign-in failed: " tiketErr, cMerah)
        return
    }
    target := a.target
    uri := ""
    if (target != "") {
        uri := RobloxPlayerUri(tiket, target, a.alias)
        if (uri = "") {
            Toast("Could not read that game link", cMerah)
            return
        }
    } else {
        uri := RobloxPlayerUri(tiket, "0", a.alias)
    }
    if !SingletonDiam()   ; do not disturb a client that is already running
        return
    KunciLoginMulai()
    SetTimer(LepasKunciLogin, -45000)
    LuncirUri(uri)
    Toast("Launching " a.alias, cHijau)
}

TutupSemuaRoblox(*) {
    daftar := WinGetList("ahk_exe RobloxPlayerBeta.exe")
    if !daftar.Length {
        Toast("No Roblox clients found")
        return
    }
    for h in daftar {
        sengaja[h] := true
        try WinClose(h)
    }
    Toast("Closing " daftar.Length " client(s)", cKuning)
}

; =====================================================================
;  Launch helpers: direct client launch + single-instance mutex +
;  shared login files locked during a launch (the crash fix)
; =====================================================================

; run the real RobloxPlayerBeta.exe ourselves instead of the
; roblox-player: protocol, so no bootstrapper (Bloxstrap / Fishstrap /
; Froststrap / Voidstrap) can intercept the launch and signal a running
; client to quit (the "crash" after 5-10 seconds)
RobloxStrap() {
    global strapCache
    if (strapCache != "")
        return strapCache
    for root in ["HKCU", "HKLM", "HKLM\WOW6432Node"] {
        try {
            v := RegRead(root "\Software\ROBLOX Corporation\Environments\roblox-player", "ClientExe")
            if (v != "" && FileExist(v)) {
                strapCache := v
                return v
            }
        }
    }
    kandidat := []
    akar := [EnvGet("LOCALAPPDATA") "\Roblox\Versions", A_ProgramFiles " (x86)\Roblox\Versions", EnvGet("LOCALAPPDATA") "\Bloxstrap\Versions", EnvGet("LOCALAPPDATA") "\Fishstrap\Versions", EnvGet("LOCALAPPDATA") "\Froststrap\Versions", EnvGet("LOCALAPPDATA") "\Voidstrap\Versions"]
    for dir in akar {
        if !DirExist(dir)
            continue
        terbaik := ""
        wTerbaik := 0
        Loop Files, dir "\version-*\RobloxPlayerBeta.exe" {
            w := (InStr(A_LoopFileDir, "Versions\version-") && !InStr(A_LoopFileDir, "Bloxstrap") && !InStr(A_LoopFileDir, "Fishstrap") && !InStr(A_LoopFileDir, "Froststrap") && !InStr(A_LoopFileDir, "Voidstrap")) ? 2 : 1
            if (InStr(A_LoopFileDir, "\Program Files\WindowsApps\") || InStr(A_LoopFileDir, "WindowsApps"))
                continue
            if (w > wTerbaik || (w = wTerbaik && A_LoopFileTimeModified > wTerbaik)) {
                wTerbaik := w
                terbaik := A_LoopFileFullPath
            }
        }
        if (terbaik != "")
            kandidat.Push(terbaik)
    }
    if kandidat.Length {
        strapCache := kandidat[1]
        return kandidat[1]
    }
    for dir in akar {
        if !DirExist(dir)
            continue
        Loop Files, dir "\RobloxPlayerBeta.exe" {
            if InStr(A_LoopFileDir, "WindowsApps")
                continue
            strapCache := A_LoopFileFullPath
            return A_LoopFileFullPath
        }
    }
    return ""
}

; run the client directly; fall back to the URI when the exe is not found
LuncirUri(uri) {
    exe := RobloxStrap()
    if (exe != "") {
        SplitPath(exe, , &dir)
        try {
            Run('"' exe '" "' uri '"', dir)
            return true
        }
    }
    try {
        Run(uri)
        return true
    }
    return false
}

; take the singleton mutex without owning it (open, hold, never release
; while we run). Returns false when another process already holds it.
SingletonDiam() {
    global singletonH
    if (singletonH && !DllCall("GetHandleInformation", "Ptr", singletonH, "UInt*", &tmp := 0)) {
        singletonH := 0
    }
    if singletonH
        return true
    h := DllCall("CreateMutexW", "Ptr", 0, "Int", 0, "Str", "ROBLOX_singletonEvent", "Ptr")
    if (h = 0) {
        return false
    }
    if (DllCall("GetLastError", "UInt") = 183) {   ; ERROR_ALREADY_EXISTS
        DllCall("CloseHandle", "Ptr", h)
        return false
    }
    singletonH := h
    return true
}

; RoALT also locks the shared login files while a client starts, so a
; second client cannot be told to reload them
KunciLoginMulai() {
    global kunciFile
    if kunciFile
        return
    dir := EnvGet("LOCALAPPDATA") "\Roblox"
    files := [dir "\RobloxLocalStorage\RobloxCookies.dat", dir "\appStorage.json"]
    h := 0
    for f in files {
        try {
            hf := DllCall("CreateFileW", "Str", f, "UInt", 0x80000000, "UInt", 0, "Ptr", 0, "UInt", 4, "UInt", 0, "Ptr", 0, "Ptr")
            if (hf != -1 && hf != 0)
                h := hf
        }
    }
    if h
        kunciFile := h
}

LepasKunciLogin() {
    global kunciFile
    if kunciFile {
        DllCall("CloseHandle", "Ptr", kunciFile)
        kunciFile := 0
    }
}

; delete the temporary WebView2 login profile folder if one is left behind
HapusFolderLogin() {
    global loginDir
    if (loginDir != "" && DirExist(loginDir))
        try DirDelete(loginDir, true)
}

; =====================================================================
;  Auth helpers (authentication ticket, 2FA, share links, JSON bits)
; =====================================================================

; check the cookie still works (also refreshes nothing — Roblox cookies
; are only invalidated by the account holder)
AkunCek(i) {
    global akunDaftar
    if (i > akunDaftar.Length)
        return ""
    cookie := DPUnprotect(akunDaftar[i].cookie)
    if (cookie = "")
        return ""
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 10000)
        http.Open("GET", "https://users.roblox.com/v1/users/authenticated", false)
        http.SetRequestHeader("Cookie", ".ROBLOSECURITY=" cookie)
        http.Send()
        if (http.Status = 200)
            return akunDaftar[i].alias
    }
    return ""
}

CsrfToken() {
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 10000)
        http.Open("POST", "https://auth.roblox.com/v2/login", false)
        http.SetRequestHeader("Content-Type", "application/json")
        http.Send("{}")
        if RegExMatch(http.GetAllResponseHeaders(), "im)^X-CSRF-Token:\s*(.+?)\s*$", &m)
            return Trim(m[1])
    }
    return ""
}

LoginKirim(user, pass, cookie := "") {
    global tiketErr
    tiketErr := ""
    csrf := CsrfToken()
    if (csrf = "") {
        return {status: 0, body: "no CSRF token from auth.roblox.com"}
    }
    headers := "Content-Type: application/json`r`nX-CSRF-Token: " csrf
    if (cookie != "")
        headers .= "`r`nCookie: .ROBLOSECURITY=" cookie
    r := Kirim2FA("POST", "https://auth.roblox.com/v2/login", headers, '{"username":"' JsonEsc(user) '","password":"' JsonEsc(pass) '","captchaToken":"","captchaProvider":"PROVIDER_ARKOSE_LABS"}')
    return r
}

ApiPost(csrf, url, body, cookie := "") {
    headers := "Content-Type: application/json"
    if (csrf != "")
        headers .= "`r`nX-CSRF-Token: " csrf
    if (cookie != "")
        headers .= "`r`nCookie: .ROBLOSECURITY=" cookie
    return Kirim2FA("POST", url, headers, body)
}

; POST with WinHttp; the reply headers are needed for X-CSRF-Token and
; Set-Cookie, so the raw WinHttpRequest object is used
Kirim2FA(metode, url, headers, body) {
    r := {status: 0, body: "", headers: "", ticket: ""}
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 12000)
        http.Open(metode, url, false)
        bagi := StrSplit(headers, "`r`n")
        for h in bagi {
            if (h = "")
                continue
            titik := InStr(h, ":")
            if titik
                http.SetRequestHeader(SubStr(h, 1, titik - 1), Trim(SubStr(h, titik + 1)))
        }
        http.Send(body)
        r.status := http.Status
        r.body := http.ResponseText
        r.headers := http.GetAllResponseHeaders()
        if RegExMatch(r.headers, "im)^X-CSRF-Token:\s*(.+?)\s*$", &m)
            r.csrf := Trim(m[1])
        if RegExMatch(r.headers, "im)^RBU-Authentication-Ticket:\s*(.+?)\s*$", &m)
            r.ticket := Trim(m[1])
    } catch as e {
        r.body := e.Message
    }
    return r
}

Verifikasi2FA(kode, ticket := "", challenge := "") {
    global tiketErr
    csrf := CsrfToken()
    if (csrf = "")
        return {status: 0, body: "no CSRF token"}
    headers := "Content-Type: application/json`r`nX-CSRF-Token: " csrf
    if (ticket != "")
        headers .= "`r`nTwoStepTicket: " ticket
    if (challenge != "")
        headers .= "`r`nRbu-TwoStep-Challenge-Id: " challenge
    isi := '{"code":"' JsonEsc(kode) '","action":"login"}'
    r := Kirim2FA("POST", "https://twostepverification.roblox.com/v1/users/0/challenges/totp/verify", headers, isi)
    return r
}

ResolveShare(link) {
    global shareInfo
    shareInfo := ""
    if RegExMatch(link, "i)share\.roblox\.com/(\w+)/experience/([0-9a-f-]+)", &m) {
        r := SharePost("/v1/experiences/" m[2] "/link")
        return ShareTargetJoin(r.body)
    }
    if RegExMatch(link, "i)share\.roblox\.com/(\w+)/place/(\d+)", &m) {
        r := SharePost("/v1/places/" m[2] "/link")
        return ShareTargetJoin(r.body)
    }
    if (RegExMatch(link, "i)privateServerLinkCode=([\w-]+)", &c) || RegExMatch(link, "i)roblox\.com/games/(\d+)", &g)) {
        return link
    }
    shareInfo := "not a share link"
    return ""
}

SharePost(jalur) {
    r := {status: 0, body: ""}
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 10000)
        http.Open("POST", "https://share.roblox.com" jalur, false)
        http.SetRequestHeader("Content-Type", "application/json")
        http.Send("{}")
        r.status := http.Status
        r.body := http.ResponseText
    } catch as e {
        r.body := e.Message
    }
    return r
}

; text of the object stored at "name": {...} (nested braces handled)
ShareTargetJoin(body) {
    global shareInfo
    obj := ""
    for nama in ["privateServerInviteData", "experienceInviteData", "notificationExperienceInviteData", "screenshotInviteData", "experienceDetailsInviteData", "experienceAffiliateData", "experienceEventData"] {
        obj := JsonAmbilObjek(body, nama)
        if (obj != "")
            break
    }
    if (obj = "") {
        shareInfo := "the link is no longer valid"
        return ""
    }
    status := JsonCari(obj, "status")
    if (status = "Invalid") {
        shareInfo := "the link is no longer valid"
        return ""
    }
    place := JsonAngka(obj, "placeId")
    if (place = "") {
        uni := JsonAngka(obj, "universeId")
        if (uni != "")
            place := RootPlace(uni)
        if (place = "") {
            shareInfo := "no place in the answer"
            return ""
        }
    }
    if (status = "Expired")
        shareInfo := "the link has expired; Roblox may refuse the join"
    kode := JsonCari(obj, "linkCode")
    if (kode != "")
        return place "?privateServerLinkCode=" kode
    return place
}

JsonAmbilObjek(teks, nama) {
    pos := InStr(teks, '"' nama '"')
    if !pos
        return ""
    mulai := InStr(teks, "{", , pos)
    if !mulai
        return ""
    antara := SubStr(teks, pos + StrLen(nama) + 2, mulai - pos - StrLen(nama) - 2)
    if !RegExMatch(antara, '^\s*:\s*$')
        return ""
    dalam := 0
    dalamStr := false
    i := mulai
    while (i <= StrLen(teks)) {
        c := SubStr(teks, i, 1)
        if (c = '"') {
            dalamStr := !dalamStr
        } else if !dalamStr {
            if (c = "{")
                dalam += 1
            else if (c = "}") {
                dalam -= 1
                if (dalam = 0)
                    return SubStr(teks, mulai, i - mulai + 1)
            }
        }
        i += 1
    }
    return ""
}

JsonAngka(t, kunci) {
    if RegExMatch(t, '"' kunci '"\s*:\s*(-?\d+)', &m)
        return m[1]
    return ""
}

; root place of a universe (start place of the game)
RootPlace(uni) {
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(8000, 8000, 8000, 10000)
        http.Open("GET", "https://develop.roblox.com/v1/universes/" uni "/places?limit=1", false)
        http.Send()
        if (http.Status = 200) {
            if RegExMatch(http.ResponseText, '"placeId"\s*:\s*(\d+)', &m)
                return m[1]
            if RegExMatch(http.ResponseText, '"id"\s*:\s*(\d+)', &m)
                return m[1]
        }
    }
    return ""
}

Potong(t) {
    t := StrReplace(StrReplace(StrReplace(Trim(t), "`r`n", " "), "`n", " "), '"', "'")
    return StrLen(t) > 60 ? SubStr(t, 1, 60) "…" : t
}

TiketAuth(cookie) {
    global tiketErr
    tiketErr := ""
    r := ApiPost("", "https://auth.roblox.com/v1/authentication-ticket/", "{}", cookie)
    if (r.status = 200 && r.ticket != "")
        return r.ticket
    csrf := ""
    if RegExMatch(r.headers, "im)^X-CSRF-Token:\s*(.+?)\s*$", &m)
        csrf := Trim(m[1])
    if (csrf = "")
        csrf := CsrfToken()
    if (csrf = "") {
        tiketErr := "no CSRF token from auth.roblox.com"
        return ""
    }
    r := ApiPost(csrf, "https://auth.roblox.com/v1/authentication-ticket/", "{}", cookie)
    if (r.status = 200 && r.ticket != "")
        return r.ticket
    pesan := ""
    if RegExMatch(r.body, '"message"\s*:\s*"((?:[^"\\]|\\.)*)"', &m)
        pesan := StrReplace(m[1], '\"', '"')
    tiketErr := "HTTP " r.status (pesan != "" ? ": " pesan : "")
    return ""
}

LoginAlasan(r) {
    if (r.status = 0)
        return "Could not reach auth.roblox.com"
    if RegExMatch(r.body, '"code"\s*:\s*6\b')
        return "Roblox wants a captcha — use Add cookie for this account"
    if RegExMatch(r.body, '"message"\s*:\s*"((?:[^"\\]|\\.)*)"', &m)
        return StrReplace(m[1], '\"', '"')
    return "Sign-in failed (" r.status ")"
}

CookieDari(headers) {
    if RegExMatch(headers, "im)^Set-Cookie:[^\r\n]*?\.ROBLOSECURITY=([^;\r\n]+)", &m)
        return m[1]
    return ""
}

JsonCari(t, kunci) {
    if RegExMatch(t, '"' kunci '"\s*:\s*"((?:[^"\\]|\\.)*)"', &m)
        return StrReplace(m[1], '\"', '"')
    return ""
}

; ---------- roblox-player URI (with a tracker id per account) ----------

RobloxPlayerUri(tiket, target, alias := "") {
    global trackerAlias
    tracker := 0
    url := PlaceLauncherUrl(target, &tracker)
    if (url = "")
        return ""
    if (alias != "")
        trackerAlias[String(tracker)] := alias
    ms := DateDiff(A_NowUTC, "19700101000000", "Seconds") * 1000
    s := "roblox-player:1+launchmode:play+gameinfo:" EncUri(tiket)
    s .= "+launchtime:" ms "+placelauncherurl:" EncUri(url)
    s .= "+browsertrackerid:" tracker "+robloxLocale:en_us+gameLocale:en_us+LaunchExp:InApp"
    return s
}

PlaceLauncherUrl(target, &tracker) {
    t := Trim(target)
    if (t = "")
        return ""
    tracker := 1000000000000000 + Random(1, 899999999999999)
    base := "https://www.roblox.com/Game/PlaceLauncher.ashx?browserTrackerId=" tracker
    base .= "&joinAttemptId=" GuidBaru() "&joinAttemptOrigin=PlayButton&isPlayTogetherGame=false"
    if RegExMatch(t, "^\d+$")
        return base "&request=RequestGame&placeId=" t
    if RegExMatch(t, "^(\d+)\?(.+)$", &m) {
        params := m[2]
        if RegExMatch(params, "i)privateServerLinkCode=([\w-]+)", &c)
            return base "&request=RequestPrivateGame&placeId=" m[1] "&linkCode=" c[1]
        if (RegExMatch(params, "i)privateServerId=([\w-]+)", &s) && RegExMatch(params, "i)accessCode=([\w-]+)", &a))
            return base "&request=RequestPrivateGame&placeId=" m[1] "&privateServerId=" s[1] "&accessCode=" a[1]
        return base "&request=RequestGame&placeId=" m[1]
    }
    if RegExMatch(t, "i)placeId=(\d+)", &m) {
        if RegExMatch(t, "i)privateServerLinkCode=([\w-]+)", &c)
            return base "&request=RequestPrivateGame&placeId=" m[1] "&linkCode=" c[1]
        if RegExMatch(t, "i)accessCode=([\w-]+)", &c)
            return base "&request=RequestPrivateGame&placeId=" m[1] "&accessCode=" c[1]
        return base "&request=RequestGame&placeId=" m[1]
    }
    if RegExMatch(t, "i)roblox\.com/games/(\d+)", &m) {
        if RegExMatch(t, "i)privateServerLinkCode=([\w-]+)", &c)
            return base "&request=RequestPrivateGame&placeId=" m[1] "&linkCode=" c[1]
        return base "&request=RequestGame&placeId=" m[1]
    }
    return ""
}

GuidBaru() {
    g := Buffer(16, 0)
    DllCall("ole32\CoCreateGuid", "Ptr", g)
    d := []
    Loop 16
        d.Push(NumGet(g, A_Index - 1, "UChar"))
    return Format("{:02x}{:02x}{:02x}{:02x}-{:02x}{:02x}-{:02x}{:02x}-{:02x}{:02x}-{:02x}{:02x}{:02x}{:02x}{:02x}{:02x}"
        , d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8], d[9], d[10], d[11], d[12], d[13], d[14], d[15], d[16])
}

EncUri(s) {
    aman := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()"
    out := ""
    Loop Parse s {
        c := A_LoopField
        if InStr(aman, c, true)
            out .= c
        else {
            b := StrPut(c, "UTF-8") - 1
            buf := Buffer(Max(b, 1), 0)
            StrPut(c, buf, "UTF-8")
            Loop Max(b, 1)
                out .= Format("%{:02X}", NumGet(buf, A_Index - 1, "UChar"))
        }
    }
    return out
}

; ---------- DPAPI: cookies never leave this PC in plain text ----------

DPProtect(teks) {
    len := StrPut(teks, "UTF-16")
    buf := Buffer(len * 2, 0)
    StrPut(teks, buf, "UTF-16")
    inB := Buffer(16, 0), outB := Buffer(16, 0)
    NumPut("UInt", len * 2, inB, 0)
    NumPut("Ptr", buf.Ptr, inB, A_PtrSize)
    if !DllCall("crypt32\CryptProtectData", "Ptr", inB, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0, "Ptr", outB, "Int")
        return ""
    cb := NumGet(outB, 0, "UInt")
    p := NumGet(outB, A_PtrSize, "Ptr")
    size := 0
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", p, "UInt", cb, "UInt", 1, "Ptr", 0, "UInt*", &size)
    out := Buffer(size * 2)
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", p, "UInt", cb, "UInt", 1, "Ptr", out, "UInt*", &size)
    DllCall("LocalFree", "Ptr", p)
    s := StrGet(out, size, "UTF-16")
    return StrReplace(StrReplace(s, "`r`n"), "`n")
}

DPUnprotect(b64) {
    b64 := StrReplace(StrReplace(b64, "`r`n"), "`n")
    cb := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "Ptr", StrPtr(b64), "UInt", StrLen(b64), "UInt", 7, "Ptr", 0, "UInt*", &cb, "Ptr", 0, "Ptr", 0, "Int")
        return ""
    bin := Buffer(cb, 0)
    if !DllCall("crypt32\CryptStringToBinaryW", "Ptr", StrPtr(b64), "UInt", StrLen(b64), "UInt", 7, "Ptr", bin, "UInt*", &cb, "Ptr", 0, "Ptr", 0, "Int")
        return ""
    inB := Buffer(16, 0), outB := Buffer(16, 0)
    NumPut("UInt", cb, inB, 0)
    NumPut("Ptr", bin.Ptr, inB, A_PtrSize)
    if !DllCall("crypt32\CryptUnprotectData", "Ptr", inB, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0, "Ptr", outB, "Int")
        return ""
    n := NumGet(outB, 0, "UInt")
    p := NumGet(outB, A_PtrSize, "Ptr")
    s := StrGet(p, n // 2, "UTF-16")
    DllCall("LocalFree", "Ptr", p)
    return s
}

; =====================================================================
;  Anti-AFK
; =====================================================================

ToggleAfk(*) {
    global afkAktif
    afkAktif := !afkAktif
    afkWaktu.Clear()
    saklarAfk.Set(afkAktif)
    Simpan("afk", "on", afkAktif ? "1" : "0")
    Toast(afkAktif ? "Anti-AFK on" : "Anti-AFK off", afkAktif ? cHijau : cKuning)
}

AksiAfkMenit(n) {
    global afkMenit
    afkMenit := n
    Simpan("afk", "min", n)
}

AksiAfkKunci(i) {
    global afkKunci
    afkKunci := i
    Simpan("afk", "key", i)
}

AksiAfkMode(i) {
    global afkMode
    afkMode := i
    Simpan("afk", "mode", i)
}

; send one input to every client right now
AfkSekarang(*) {
    daftar := WinGetList("ahk_exe RobloxPlayerBeta.exe")
    if !daftar.Length {
        Toast("No Roblox clients found", cKuning)
        return
    }
    for h in daftar {
        AfkKirim(h, afkMode)
        afkWaktu[h] := A_TickCount
    }
    AfkCatat(daftar.Length " clients")
    Toast("Input sent to " daftar.Length " clients", cHijau)
}

; called every tick: at most one client per tick, each client once per interval
AntiAfkCek() {
    if !afkAktif
        return
    sekarang := A_TickCount
    daftar := []
    if sembunyi {
        for h in tersembunyi
            daftar.Push(h)
    } else {
        daftar := WinGetList("ahk_exe RobloxPlayerBeta.exe")
    }
    hidup := Map()
    jatuhTempo := 0
    for h in daftar {
        hidup[h] := true
        if !afkWaktu.Has(h) {
            afkWaktu[h] := sekarang
            continue
        }
        if KlienMuda(h) {
            afkWaktu[h] := sekarang
            continue
        }
        if (!jatuhTempo && sekarang - afkWaktu[h] >= afkMenit * 60000)
            jatuhTempo := h
    }
    hapus := []
    for h in afkWaktu {
        if !hidup.Has(h)
            hapus.Push(h)
    }
    for h in hapus
        afkWaktu.Delete(h)
    if !jatuhTempo
        return
    afkWaktu[jatuhTempo] := sekarang
    ; hidden clients can only get background input (foreground would show them)
    AfkKirim(jatuhTempo, sembunyi ? 1 : afkMode)
    nama := "Client"
    try nama := TampilNama(NamaKlien(jatuhTempo, WinGetPID(jatuhTempo)))
    AfkCatat(nama)
}

AfkCatat(teks) {
    try lblAfk.Text := FormatTime(, "HH:mm:ss") "  ·  " teks
}

AfkKirim(hwnd, mode) {
    vk := (afkKunci = 1) ? 0x20 : 0x11
    if (mode = 1) {
        sc := DllCall("MapVirtualKey", "UInt", vk, "UInt", 0, "UInt")
        DllCall("PostMessage", "Ptr", hwnd, "UInt", 0x100, "Ptr", vk, "Ptr", 1 | (sc << 16))
        SetTimer(AfkLepas.Bind(hwnd, vk, sc), -80)
        return
    }
    ; a minimized client is restored for the press and minimized again
    wasMin := false
    try wasMin := (WinGetMinMax(hwnd) = -1)
    prev := WinExist("A")
    try {
        WinActivate("ahk_id " hwnd)
        if WinWaitActive("ahk_id " hwnd,, 1) {
            kunciNama := (afkKunci = 1) ? "Space" : "Ctrl"
            Send("{" kunciNama " down}")
            Sleep(80)
            Send("{" kunciNama " up}")
            Sleep(40)
        }
    }
    if wasMin {
        try WinMinimize(hwnd)
    } else if (prev && prev != hwnd) {
        try WinActivate("ahk_id " prev)
    }
}

AfkLepas(hwnd, vk, sc) {
    DllCall("PostMessage", "Ptr", hwnd, "UInt", 0x101, "Ptr", vk, "Ptr", 1 | (sc << 16) | (1 << 30) | (1 << 31))
}

; =====================================================================
;  Memory cleaner (system memory regions, like Mem Reduct)
; =====================================================================

MemPilih(i) {
    return (*) => MemUbah(i)
}

MemUbah(i) {
    memOn[i] := !memOn[i]
    memKotak[i].Set(memOn[i])
    Simpan("mem", memKunci[i], memOn[i] ? "1" : "0")
}

ToggleMemBatas(*) {
    global memBatasAktif
    memBatasAktif := !memBatasAktif
    saklarMemBatas.Set(memBatasAktif)
    Simpan("mem", "above", memBatasAktif ? "1" : "0")
}

AksiMemBatas(n) {
    global memBatas
    memBatas := n
    Simpan("mem", "abovepct", n)
}

ToggleMemWaktu(*) {
    global memWaktuAktif, memTerakhir
    memWaktuAktif := !memWaktuAktif
    memTerakhir := A_TickCount
    saklarMemWaktu.Set(memWaktuAktif)
    Simpan("mem", "every", memWaktuAktif ? "1" : "0")
}

AksiMemMenit(n) {
    global memMenit
    memMenit := n
    Simpan("mem", "everymin", n)
}

AturInfoMem() {
    if !A_IsAdmin {
        lblMem.SetFont("c" cKuning)
        lblMem.Text := "Run as administrator to clean memory"
    }
}

MemCatat(teks) {
    try lblMem.Text := FormatTime(, "HH:mm:ss") "  ·  " teks
}

MemInfo() {
    buf := Buffer(64, 0)
    NumPut("UInt", 64, buf)
    DllCall("GlobalMemoryStatusEx", "Ptr", buf)
    return {load: NumGet(buf, 4, "UInt"), avail: NumGet(buf, 16, "UInt64")}
}

; every tick: scheduled clean, or clean when memory use is above the limit (at most once a minute)
MemCek() {
    if !A_IsAdmin
        return
    sekarang := A_TickCount
    if (sekarang - memTerakhir < 60000)
        return
    jatuhTempo := memWaktuAktif && (sekarang - memTerakhir >= memMenit * 60000)
    if (!jatuhTempo && memBatasAktif && MemInfo().load > memBatas)
        jatuhTempo := true
    if jatuhTempo
        MemBersihkan(false)
}

MemSekarang(*) {
    MemBersihkan(true)
}

MemRestartAdmin() {
    try {
        if A_IsCompiled
            Run('*RunAs "' A_ScriptFullPath '"')
        else
            Run('*RunAs "' A_AhkPath '" "' A_ScriptFullPath '"')
        ExitApp()
    }
}

MemBersihkan(manual := false) {
    global memTerakhir
    if !A_IsAdmin {
        if (manual && Yakin("Administrator needed", "Memory cleaning requires administrator rights. Restart as administrator?", "Restart"))
            MemRestartAdmin()
        return false
    }
    for hwnd in WinGetList("ahk_exe RobloxPlayerBeta.exe") {
        if KlienMuda(hwnd) {
            if manual
                Toast("A client is still loading — wait a minute", cKuning)
            return false
        }
    }
    memTerakhir := A_TickCount
    n := 0
    for i, aktif in memOn {
        if aktif
            n += 1
    }
    if !n {
        if manual
            Toast("Select at least one region", cKuning)
        return false
    }
    MemHak("SeProfileSingleProcessPrivilege")
    MemHak("SeIncreaseQuotaPrivilege")
    sebelum := MemInfo()
    for i, k in memKunci {
        if memOn[i]
            try MemOp(k)
    }
    sesudah := MemInfo()
    bebas := Max(0, (sesudah.avail - sebelum.avail) / 1048576)
    MemCatat("freed " Format("{:.0f} MB", bebas) "  ·  memory use " sebelum.load "% → " sesudah.load "%")
    if manual
        Toast("Freed " Format("{:.0f} MB", bebas), cHijau)
    return true
}

MemOp(kunci) {
    switch kunci {
        case "ws":
            MemDaftar(2)    ; empty working sets
        case "fc":
            DllCall("SetSystemFileCacheSize", "UPtr", -1, "UPtr", -1, "UInt", 0)
        case "mfc":
            MemFlushVolume()
        case "reg":
            DllCall("ntdll\NtSetSystemInformation", "Int", 155, "Ptr", 0, "UInt", 0, "UInt")
        case "comb":
            buf := Buffer(24, 0)
            DllCall("ntdll\NtSetSystemInformation", "Int", 130, "Ptr", buf, "UInt", buf.Size, "UInt")
        case "ml":
            MemDaftar(3)    ; flush modified page list
        case "slp":
            MemDaftar(5)    ; purge low priority standby list
        case "sl":
            MemDaftar(4)    ; purge standby list
    }
}

; SystemMemoryListInformation commands
MemDaftar(perintah) {
    buf := Buffer(4, 0)
    NumPut("Int", perintah, buf)
    return DllCall("ntdll\NtSetSystemInformation", "Int", 80, "Ptr", buf, "UInt", 4, "UInt")
}

; write the modified file cache of every fixed drive to disk
MemFlushVolume() {
    for huruf in StrSplit(DriveGetList("FIXED")) {
        h := DllCall("CreateFileW", "Str", "\\." huruf ":", "UInt", 0xC0000000, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")
        if (h = -1 || h = 0)
            continue
        DllCall("FlushFileBuffers", "Ptr", h)
        DllCall("CloseHandle", "Ptr", h)
    }
}

MemHak(nama) {
    tok := 0
    if !DllCall("advapi32\OpenProcessToken", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "UInt", 0x28, "Ptr*", &tok)
        return false
    luid := Buffer(8, 0)
    ok := false
    if DllCall("advapi32\LookupPrivilegeValueW", "Ptr", 0, "Str", nama, "Ptr", luid) {
        tp := Buffer(16, 0)
        NumPut("UInt", 1, tp, 0)
        NumPut("Int64", NumGet(luid, 0, "Int64"), tp, 4)
        NumPut("UInt", 2, tp, 12)
        ok := DllCall("advapi32\AdjustTokenPrivileges", "Ptr", tok, "Int", 0, "Ptr", tp, "UInt", 0, "Ptr", 0, "Ptr", 0)
    }
    DllCall("CloseHandle", "Ptr", tok)
    return ok
}

; =====================================================================
;  Hotkeys (keep at the end of the file)
; =====================================================================

Insert::TampilkanMenu()
F4::MinimizeSemua()
F6::SembunyiSemua()
F7::ToggleWebhook()
F8::Sensor()
F9::SusunSekarang()
F10::ToggleAfk()
F11::RenameCepat()
F12::PanicHold()
