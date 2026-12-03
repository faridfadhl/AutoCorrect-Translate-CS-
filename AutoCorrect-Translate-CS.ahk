#Requires AutoHotkey v2.0
#SingleInstance Force

; ==============================================================================
; INISIALISASI VARIABEL & KONFIGURASI LOKAL
; ==============================================================================
IniFile    := A_ScriptDir "\config.ini"
SopFile    := A_ScriptDir "\sop_cs.txt"
AppRegName := "AutoCorrectTranslateCS_Gemini"
RegRunPath := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"

; Buat file SOP default jika belum ada
EnsureDefaultSopFile(SopFile)

SavedApiKey     := IniRead(IniFile, "Settings", "ApiKey", "")
SavedHotkey     := IniRead(IniFile, "Settings", "Hotkey", "^+x")
SavedModes      := IniRead(IniFile, "Settings", "Modes", "0,0,1,0")
SavedStyle      := IniRead(IniFile, "Settings", "Style", "2")
SavedModel      := IniRead(IniFile, "Settings", "Model", "gemini-2.0-flash-lite-latest")
SavedDelay      := IniRead(IniFile, "Settings", "AutoDelay", "10")
SavedAppMode    := IniRead(IniFile, "Settings", "AppMode", "correct")  ; "correct", "translate", atau "cs"
SavedLangFrom   := IniRead(IniFile, "Settings", "LangFrom", "auto")
SavedLangTo     := IniRead(IniFile, "Settings", "LangTo", "id")

; Pengaturan khusus Mode CS
SavedCsStyle    := IniRead(IniFile, "Settings", "CsStyle", "2")
SavedCsAction   := IniRead(IniFile, "Settings", "CsAction", "2")
SavedCsCustType := IniRead(IniFile, "Settings", "CsCustType", "1") ; 1 = Langganan/Klien Tetap, 2 = Pelanggan Baru/Umum
SavedCsGreet    := IniRead(IniFile, "Settings", "CsGreet", "Otomatis")
SavedCsBrand    := IniRead(IniFile, "Settings", "CsBrand", "")

; Cek status aktual di Registry Windows untuk Startup
IsStartupEnabled := CheckStartupRegistry()

CurrentHotkey := ""
AvailableModels := ["gemini-2.0-flash-lite-latest", "gemini-2.0-flash", "gemini-1.5-flash", "gemini-1.5-flash-8b"]

modeArr := StrSplit(SavedModes, ",")
chkVal1 := (modeArr.Length >= 1 && modeArr[1] = "1") ? 1 : 0
chkVal2 := (modeArr.Length >= 2 && modeArr[2] = "1") ? 1 : 0
chkVal3 := (modeArr.Length >= 3 && modeArr[3] = "1") ? 1 : 0
chkVal4 := (modeArr.Length >= 4 && modeArr[4] = "1") ? 1 : 0

; Daftar bahasa default (fallback)
LangOptionsDefault := [
    "auto|🔍 Deteksi Otomatis",
    "id|🇮🇩 Indonesia",
    "en|🇬🇧 Inggris (English)",
    "ms|🇲🇾 Melayu (Malay)",
    "jv|☕ Jawa",
    "su|🌺 Sunda",
    "min|🏔️ Minangkabau",
    "ban|🌴 Bali",
    "bug|⚓ Bugis",
    "mad|🎯 Madura",
    "ar|🕌 Arab (Arabic)",
    "zh|🇨🇳 Mandarin (Chinese)",
    "ja|🇯🇵 Jepang (Japanese)",
    "ko|🇰🇷 Korea (Korean)",
    "fr|🇫🇷 Prancis (French)",
    "de|🇩🇪 Jerman (German)",
    "es|🇪🇸 Spanyol (Spanish)",
    "pt|🇵🇹 Portugis (Portuguese)",
    "ru|🇷🇺 Rusia (Russian)",
    "hi|🇮🇳 Hindi",
    "th|🇹🇭 Thai",
    "vi|🇻🇳 Vietnam"
]

; Coba load bahasa yang sudah pernah di-fetch dari cache
LangOptions := LoadCachedLanguages(IniFile, LangOptionsDefault)

LangFromIdx := 1
LangToIdx   := 2
for i, entry in LangOptions {
    code := StrSplit(entry, "|")[1]
    if (code = SavedLangFrom)
        LangFromIdx := i
    if (code = SavedLangTo)
        LangToIdx := i
}

; ==============================================================================
; SETUP SYSTEM TRAY
; ==============================================================================
A_TrayMenu.Delete()
A_TrayMenu.Add("Buka Pengaturan", (*) => MyGui.Show())
A_TrayMenu.Add("Edit SOP Customer Service", (*) => OpenSopEditor())
A_TrayMenu.Add("Panduan Penggunaan", (*) => ShowGuide())
A_TrayMenu.Add()
A_TrayMenu.Add("Keluar", (*) => ExitApp())
A_TrayMenu.Default := "Buka Pengaturan"
A_IconTip := "Auto Correct / Translate / CS — Gemini AI"

; ==============================================================================
; MEMBUAT GUI UTAMA
; ==============================================================================
MyGui := Gui("+Resize", "Auto Correct / Translate / CS — Gemini AI")
MyGui.SetFont("s9", "Segoe UI")

; --- Bagian 1: API Key & Model ---
MyGui.Add("GroupBox", "x15 y10 w430 h100", "1. Google AI Studio API Key & Model (Otomatis Tersimpan)")
EditApi := MyGui.Add("Edit", "x25 y32 w350 h24 Password", SavedApiKey)
BtnToggleApi := MyGui.Add("Button", "x380 y31 w55 h26", "Lihat")

MyGui.Add("Text", "x25 y68 w80", "Model cepat:")
CmbModel := MyGui.Add("ComboBox", "x105 y64 w225", AvailableModels)
CmbModel.Text := SavedModel
BtnFetchModels := MyGui.Add("Button", "x335 y63 w100 h26", "Cek Model")

; --- Bagian 2: Custom Hotkey & Startup ---
MyGui.Add("GroupBox", "x15 y120 w430 h92", "2. Atur Hotkey (Blok teks lalu tekan hotkey)")
HkControl := MyGui.Add("Hotkey", "x25 y142 w280 h24", SavedHotkey)
TxtHkInfo := MyGui.Add("Text", "x315 y146 w120 cGray", "Aktif: " FormatHotkeyText(SavedHotkey))

ChkStartup := MyGui.Add("CheckBox", "x25 y178 w390" (IsStartupEnabled ? " Checked" : ""), "Jalankan otomatis saat Windows startup (Registry)")
ChkStartup.OnEvent("Click", ToggleStartupRegistry)

; --- Bagian 3: Auto-Timer ---
MyGui.Add("GroupBox", "x15 y222 w430 h65", "3. Auto-Koreksi/Terjemah/CS Otomatis (Tekan hotkey → tunda N detik)")
ChkAutoTimer := MyGui.Add("CheckBox", "x25 y244 w200", "Aktifkan Auto-Timer")
ChkAutoTimer.Value := (IniRead(IniFile, "Settings", "AutoTimerOn", "0") = "1") ? 1 : 0
MyGui.Add("Text", "x235 y246 w80", "Tunda (detik):")
EditDelay := MyGui.Add("Edit", "x325 y244 w50 h22 Number", SavedDelay)
MyGui.Add("UpDown", "Range1-60", SavedDelay)
ChkAutoTimer.OnEvent("Click", (*) => SaveSettings())
EditDelay.OnEvent("Change", (*) => SaveSettings())

; --- TOGGLE MODE BUTTON (3 MODE CYCLING) ---
BtnToggleMode := MyGui.Add("Button", "x15 y297 w430 h36", GetModeButtonLabel(SavedAppMode))
BtnToggleMode.SetFont("s10 Bold", "Segoe UI")
BtnToggleMode.OnEvent("Click", ToggleAppMode)

; ============================================================
; PANEL AUTO CORRECT (Bagian 4 & 5)
; ============================================================
GrpCorrect := MyGui.Add("GroupBox", "x15 y343 w430 h130", "4. Jenis Koreksi (boleh pilih beberapa, kecuali: Mode 3 && 4 tidak bisa bersamaan)")
ChkMode1 := MyGui.Add("CheckBox", "x25 y365 w390" (chkVal1 ? " Checked" : ""), "1. Koreksi Tata Bahasa — struktur kalimat (SPOK), imbuhan, keefektifan")
ChkMode2 := MyGui.Add("CheckBox", "x25 y390 w390" (chkVal2 ? " Checked" : ""), "2. Koreksi EYD V — ejaan, tanda baca, huruf kapital, kata baku KBBI")
ChkMode3 := MyGui.Add("CheckBox", "x25 y415 w390" (chkVal3 ? " Checked" : ""), "3. Penyuntingan Menyeluruh — EYD + tata bahasa + haluskan diksi")
ChkMode4 := MyGui.Add("CheckBox", "x25 y440 w390" (chkVal4 ? " Checked" : ""), "4. Swasunting / Anti-AI — HANYA typo & tanda baca, gaya asli dipertahankan")
BtnGuide := MyGui.Add("Button", "x340 y463 w95 h26", "[?] Panduan")

GrpStyle := MyGui.Add("GroupBox", "x15 y483 w430 h65", "5. Gaya / Laras Bahasa Output")
DdlStyle := MyGui.Add("DropDownList", "x25 y505 w410 Choose" SavedStyle, [
    "Ilmiah / Akademik (Skripsi, Jurnal, Formal Tinggi)",
    "Bahasa Baku Standar (Surat Resmi, Artikel, Profesional)",
    "Bahasa Sehari-hari / Santai (Chat, Media Sosial, Rapi)",
    "B4h4s4 4L4y / G4uL (CmungT ea, angka ganti huruf, campur caps)"
])

; ============================================================
; PANEL AUTO TRANSLATE (Bagian 4T) — awalnya hidden
; ============================================================
GrpTranslate := MyGui.Add("GroupBox", "x15 y343 w430 h205", "4. Pengaturan Terjemahan")

TxtLangFrom := MyGui.Add("Text", "x25 y367 w100", "Bahasa Sumber:")
LangFromItems := []
for _, entry in LangOptions
    LangFromItems.Push(StrSplit(entry, "|")[2])
DdlLangFrom := MyGui.Add("DropDownList", "x130 y364 w300 Choose" LangFromIdx, LangFromItems)

TxtLangTo := MyGui.Add("Text", "x25 y399 w100", "Bahasa Tujuan:")
LangToOptionsFiltered := []
for _, entry in LangOptions {
    code := StrSplit(entry, "|")[1]
    if (code != "auto")
        LangToOptionsFiltered.Push(StrSplit(entry, "|")[2])
}
DdlLangTo := MyGui.Add("DropDownList", "x130 y396 w300 Choose" LangToIdx, LangToOptionsFiltered)

BtnSwapLang   := MyGui.Add("Button", "x25 y427 w130 h28", "⇄ Tukar Bahasa")
BtnFetchLangs := MyGui.Add("Button", "x165 y427 w130 h28", "🔄 Fetch Bahasa")
BtnSwapLang.OnEvent("Click", SwapLanguages)
BtnFetchLangs.OnEvent("Click", FetchLanguagesFromGemini)

TxtTranslateTip := MyGui.Add("Text", "x25 y467 w410 cGray",
    "Tips: Blok teks di mana saja lalu tekan hotkey." . "`n" .
    "Deteksi Otomatis akan mengenali bahasa sumber secara AI." . "`n" .
    "Gaya/laras bahasa mengikuti register bahasa tujuan yang wajar.")

; ============================================================
; PANEL PERCAKAPAN CUSTOMER SERVICE (Bagian 4CS) — awalnya hidden
; ============================================================
GrpCs := MyGui.Add("GroupBox", "x15 y343 w430 h205", "4. Pengaturan Percakapan Customer Service (CS) & SOP")

TxtCsAction := MyGui.Add("Text", "x25 y366 w105", "Mode Teks:")
DdlCsAction := MyGui.Add("DropDownList", "x130 y363 w300 Choose" SavedCsAction, [
    "1. Poles Draf CS (Ubah draf/poin kita jadi balasan CS rapi)",
    "2. Buat Balasan dari Chat Pelanggan (Blok chat customer)"
])

TxtCsCustType := MyGui.Add("Text", "x25 y396 w105", "Tipe Pelanggan:")
DdlCsCustType := MyGui.Add("DropDownList", "x130 y393 w300 Choose" SavedCsCustType, [
    "1. Langganan / Klien Tetap (WA/B2B — Tanpa tanya resi/order)",
    "2. Pelanggan Baru / Umum (Marketplace — Butuh verifikasi)"
])

TxtCsStyle := MyGui.Add("Text", "x25 y426 w105", "Gaya Bahasa CS:")
DdlCsStyle := MyGui.Add("DropDownList", "x130 y423 w225 Choose" SavedCsStyle, [
    "1. Formal & Profesional (Bapak/Ibu, B2B/Korporat)",
    "2. Ramah & Hangat (Kak, E-commerce/Ritel)",
    "3. Empatik & Solutif (Komplain/Keluhan/Refund)",
    "4. Singkat, Padat & Inti (Live Chat/Instruksi)",
    "5. Kasual & Kekinian (Gen Z/Milenial, Santai)",
    "6. Adaptif / Mirroring (Ikuti gaya chat lawan)"
])
BtnCsGuide := MyGui.Add("Button", "x360 y422 w70 h24", "[?] Info")

TxtCsGreet := MyGui.Add("Text", "x25 y456 w105", "Sapaan Default:")
CmbCsGreet := MyGui.Add("ComboBox", "x130 y453 w115", ["Otomatis", "Bu", "Pak", "Kak", "Bapak/Ibu", "Kakak", "Agan/Sista", "Bestie"])
CmbCsGreet.Text := SavedCsGreet

TxtCsBrand := MyGui.Add("Text", "x255 y456 w65", "Info Toko:")
EditCsBrand := MyGui.Add("Edit", "x320 y453 w110 h23", SavedCsBrand)

BtnEditSop := MyGui.Add("Button", "x25 y486 w205 h28", "📋 Edit SOP && Pantangan AI")
BtnEditSop.SetFont("s9 Bold", "Segoe UI")
BtnEditSop.OnEvent("Click", (*) => OpenSopEditor())

TxtCsTip := MyGui.Add("Text", "x238 y485 w195 cGray",
    "Atur SOP wajib, alur komplain, &`nlarangan agar kesalahan tak berulang.")

TxtCsTip2 := MyGui.Add("Text", "x25 y518 w405 cGray",
    "• Tips: Copy chat WA beserta timestamp-nya pun otomatis dipahami AI.")

; Dummies untuk posisi y sama dengan panel correct
GrpStyleDummy := MyGui.Add("GroupBox", "x15 y557 w430 h0", "")

; --- Tombol Kontrol & Status ---
BtnTray := MyGui.Add("Button", "x15 y560 w210 h35", "Hide to Tray (Jalan di Background)")
BtnTest := MyGui.Add("Button", "x235 y560 w210 h35", "Simpan & Terapkan")
StatusBar := MyGui.Add("StatusBar",, " Siap digunakan. Blok teks di mana saja lalu tekan hotkey.")

; ==============================================================================
; EVENT HANDLERS
; ==============================================================================
EditApi.OnEvent("LoseFocus", (*) => SaveSettings())
EditApi.OnEvent("Change", (*) => SaveSettings())
CmbModel.OnEvent("Change", (*) => SaveSettings())
CmbModel.OnEvent("LoseFocus", (*) => SaveSettings())

HkControl.OnEvent("Change", OnHotkeyChange)

DdlStyle.OnEvent("Change", (*) => SaveSettings())
DdlLangFrom.OnEvent("Change", (*) => SaveSettings())
DdlLangTo.OnEvent("Change", (*) => SaveSettings())

; Event Handler Panel CS
DdlCsAction.OnEvent("Change", (*) => SaveSettings())
DdlCsCustType.OnEvent("Change", (*) => SaveSettings())
DdlCsStyle.OnEvent("Change", (*) => SaveSettings())
CmbCsGreet.OnEvent("Change", (*) => SaveSettings())
CmbCsGreet.OnEvent("LoseFocus", (*) => SaveSettings())
EditCsBrand.OnEvent("Change", (*) => SaveSettings())
EditCsBrand.OnEvent("LoseFocus", (*) => SaveSettings())
BtnCsGuide.OnEvent("Click", (*) => ShowCsGuide())

ChkMode1.OnEvent("Click", (*) => (SaveSettings()))
ChkMode2.OnEvent("Click", (*) => (SaveSettings()))
ChkMode3.OnEvent("Click", OnMode3Click)
ChkMode4.OnEvent("Click", OnMode4Click)

BtnToggleApi.OnEvent("Click", ToggleApiVisibility)
BtnFetchModels.OnEvent("Click", FetchAvailableModels)
BtnGuide.OnEvent("Click", (*) => ShowGuide())
BtnTray.OnEvent("Click", (*) => HideToTray())
BtnTest.OnEvent("Click", (*) => (SaveSettings(), TrayTip("Pengaturan berhasil disimpan dan diterapkan!", "Auto Correct/Translate/CS", 1)))

; Event tombol Close (X) -> Muncul pilihan Hide, Exit, atau Cancel
MyGui.OnEvent("Close", OnGuiClose)

; Terapkan state awal
UpdateModeConflictState()
ApplyHotkey(SavedHotkey)
ApplyAppModeUI(SavedAppMode)
MyGui.Show("w460 h638")

; ==============================================================================
; MANAJEMEN SOP CS (FILE & EDITOR GUI)
; ==============================================================================
EnsureDefaultSopFile(filePath) {
    if !FileExist(filePath) {
        defaultSop :=
            (
                "# =====================================================================
# SOP WAJIB & ATURAN ANTI-KESALAHAN BERULANG (MODE CUSTOMER SERVICE)
# Aturan di bawah ini akan selalu dibaca AI sebagai instruksi tertinggi.
# Tambahkan baris baru kapan saja jika AI melakukan kesalahan yang tidak diinginkan.
# =====================================================================

1. KONTEKS KOMUNIKASI WHATSAPP LANGSUNG:
   - Chat ini berlangsung langsung di WhatsApp personal/bisnis, BUKAN chat bot marketplace massal.
   - DILARANG KERAS meminta [Nomor Pesanan], [Nomor Resi], atau bukti invoice kepada pelanggan.
   - Jika butuh verifikasi fisik (misal barang cacat/salah cetak/nomor salah), cukup minta foto/video bagian yang bermasalah saja secara ringkas.

2. GAYA PENULISAN & PANJANG CHAT:
   - Tulis secara ringkas, manusiawi, lugas, dan langsung ke solusi (maksimal 2-3 paragraf pendek).
   - DILARANG mengulang kalimat permintaan maaf di awal dan di akhir pesan (cukup 1 kali di awal secara tulus).
   - Jika pelanggan sudah menyapa dengan panggilan tertentu di chat (misal 'Bu' atau 'Pak'), ikuti konteks panggilan tersebut jika Sapaan Default diset ke 'Otomatis'.

3. ALUR PENANGANAN KOMPLAIN KUALITAS / QC / SALAH CETAK:
   - Jangan langsung menjanjikan refund dana kecuali pelanggan yang meminta.
   - Prioritaskan solusi cepat: minta foto bagian yang salah/berantakan -> langsung koordinasikan ke tim produksi/QC untuk revisi atau proses ulang secepatnya.

4. CATATAN PANTANGAN TAMBAHAN (Tulis kesalahan AI sebelumnya di sini agar tidak terulang):
   - Jangan gunakan bahasa template robot yang terlalu panjang dan bertele-tele.
"
            )
        FileAppend(defaultSop, filePath, "UTF-8")
    }
}

LoadSopContent() {
    global SopFile
    EnsureDefaultSopFile(SopFile)
    try {
        return Trim(FileRead(SopFile, "UTF-8"))
    } catch {
        return ""
    }
}

OpenSopEditor(*) {
    global SopFile, MyGui
    EnsureDefaultSopFile(SopFile)
    currentSop := FileRead(SopFile, "UTF-8")

    SopGui := Gui("+Owner" MyGui.Hwnd " +Resize", "Editor SOP & Pantangan AI — Mode Customer Service")
    SopGui.SetFont("s9", "Segoe UI")

    SopGui.Add("Text", "x15 y12 w630",
        "Tulis SOP wajib, kebijakan komplain/retur, dan catatan kesalahan chat sebelumnya agar AI tidak mengulanginya:")

    EditSop := SopGui.Add("Edit", "x15 y36 w630 h340 Multi WantTab VScroll", currentSop)
    EditSop.SetFont("s9", "Consolas")

    BtnSaveSop := SopGui.Add("Button", "x15 y388 w180 h32", "💾 Simpan SOP")
    BtnSaveSop.SetFont("s9 Bold", "Segoe UI")

    BtnOpenNotepad := SopGui.Add("Button", "x205 y388 w160 h32", "📄 Buka di Notepad")
    BtnResetSop := SopGui.Add("Button", "x375 y388 w140 h32", "↺ Reset Default")
    BtnCloseSop := SopGui.Add("Button", "x525 y388 w120 h32", "Tutup")

    BtnSaveSop.OnEvent("Click", SaveSopAction)
    BtnOpenNotepad.OnEvent("Click", (*) => Run('notepad.exe "' SopFile '"'))
    BtnResetSop.OnEvent("Click", ResetSopAction)
    BtnCloseSop.OnEvent("Click", (*) => SopGui.Destroy())

    SopGui.Show("w660 h435")

    SaveSopAction(*) {
        try {
            if FileExist(SopFile)
                FileDelete(SopFile)
            FileAppend(EditSop.Value, SopFile, "UTF-8")
            StatusBar.SetText(" SOP Customer Service berhasil disimpan (" FormatTime(, "HH:mm:ss") ")")
            TrayTip("SOP Customer Service diperbarui dan langsung aktif!", "SOP Tersimpan", 1)
            SopGui.Destroy()
        } catch as err {
            MsgBox("Gagal menyimpan file SOP:`n" err.Message, "Error", 16)
        }
    }

    ResetSopAction(*) {
        res := MsgBox("Kembalikan isi SOP ke template bawaan?", "Konfirmasi Reset", 4 + 32)
        if (res = "Yes") {
            if FileExist(SopFile)
                FileDelete(SopFile)
            EnsureDefaultSopFile(SopFile)
            EditSop.Value := FileRead(SopFile, "UTF-8")
        }
    }
}

; ==============================================================================
; FUNGSI CLOSE DIALOG & STARTUP REGISTRY
; ==============================================================================
OnGuiClose(*) {
    MyGui.Opt("+OwnDialogs")
    msg := "Pilih tindakan saat menutup jendela:`n`n"
         . "• [Yes]    →  Hide to System Tray (tetap berjalan di background)`n"
         . "• [No]     →  Exit (keluar sepenuhnya dari aplikasi)`n"
         . "• [Cancel] →  Batal"
    
    res := MsgBox(msg, "Konfirmasi Tutup Aplikasi", 3 + 32)
    if (res = "Yes") {
        HideToTray()
    } else if (res = "No") {
        ExitApp()
    }
    return true
}

CheckStartupRegistry() {
    global RegRunPath, AppRegName
    try {
        val := RegRead(RegRunPath, AppRegName)
        return (val != "")
    } catch {
        return false
    }
}

ToggleStartupRegistry(*) {
    global RegRunPath, AppRegName
    startupCmd := A_IsCompiled ? ('"' A_ScriptFullPath '"') : ('"' A_AhkPath '" "' A_ScriptFullPath '"')

    if (ChkStartup.Value = 1) {
        try {
            RegWrite(startupCmd, "REG_SZ", RegRunPath, AppRegName)
            StatusBar.SetText(" Startup Windows diaktifkan (Registry ditambahkan).")
        } catch as err {
            ChkStartup.Value := 0
            MsgBox("Gagal menulis ke Registry Startup:`n" err.Message, "Registry Error", 16)
        }
    } else {
        try {
            RegDelete(RegRunPath, AppRegName)
            StatusBar.SetText(" Startup Windows dinonaktifkan (Registry dihapus).")
        } catch {
            StatusBar.SetText(" Startup Windows dinonaktifkan.")
        }
    }
}

; ==============================================================================
; FUNGSI KHUSUS HOTKEY
; ==============================================================================
NormalizeHotkey(hk) {
    return StrLower(Trim(hk))
}

OnHotkeyChange(*) {
    global SavedHotkey, CurrentHotkey
    rawHk := HkControl.Value
    normHk := NormalizeHotkey(rawHk)

    if (normHk = "" || RegExMatch(normHk, "^[\^!+#]+$")) {
        return
    }

    if (normHk != NormalizeHotkey(CurrentHotkey)) {
        SavedHotkey := normHk
        IniWrite(SavedHotkey, IniFile, "Settings", "Hotkey")
        ApplyHotkey(SavedHotkey)
        StatusBar.SetText(" Hotkey diubah ke " FormatHotkeyText(SavedHotkey) " (" FormatTime(, "HH:mm:ss") ")")
    }
}

ApplyHotkey(hk) {
    global CurrentHotkey
    normNew := NormalizeHotkey(hk)

    if (CurrentHotkey != "") {
        try Hotkey(CurrentHotkey, ProcessText, "Off")
        try Hotkey(CurrentHotkey, "Off")
        try Hotkey(StrUpper(CurrentHotkey), ProcessText, "Off")
        try Hotkey(StrUpper(CurrentHotkey), "Off")
        CurrentHotkey := ""
    }

    if (normNew != "" && !RegExMatch(normNew, "^[\^!+#]+$")) {
        try {
            Hotkey(normNew, ProcessText, "On")
            CurrentHotkey := normNew
            TxtHkInfo.Text := "Aktif: " FormatHotkeyText(normNew)
        } catch {
            TxtHkInfo.Text := "Hotkey tidak valid!"
        }
    }
}

FormatHotkeyText(hk) {
    result := ""
    if InStr(hk, "^")
        result .= "Ctrl+"
    if InStr(hk, "!")
        result .= "Alt+"
    if InStr(hk, "+")
        result .= "Shift+"
    if InStr(hk, "#")
        result .= "Win+"
    key := StrUpper(RegExReplace(hk, "[\^!+#]", ""))
    return result . key
}

; ==============================================================================
; FUNGSI TOGGLE APP MODE (CORRECT -> TRANSLATE -> CS)
; ==============================================================================
GetModeButtonLabel(appMode) {
    switch appMode {
        case "translate":
            return "🌐  MODE: AUTO TRANSLATE  ←  Klik ganti ke Customer Service"
        case "cs":
            return "🎧  MODE: CUSTOMER SERVICE (CS)  ←  Klik ganti ke Auto Correct"
        default:
            return "✏️  MODE: AUTO CORRECT  ←  Klik ganti ke Auto Translate"
    }
}

ToggleAppMode(*) {
    global SavedAppMode
    if (SavedAppMode = "correct")
        SavedAppMode := "translate"
    else if (SavedAppMode = "translate")
        SavedAppMode := "cs"
    else
        SavedAppMode := "correct"

    IniWrite(SavedAppMode, IniFile, "Settings", "AppMode")
    ApplyAppModeUI(SavedAppMode)
}

SetCorrectControlsVisible(isVisible) {
    opt := isVisible ? "-Hidden" : "+Hidden"
    GrpCorrect.Opt(opt)
    ChkMode1.Opt(opt)
    ChkMode2.Opt(opt)
    ChkMode3.Opt(opt)
    ChkMode4.Opt(opt)
    BtnGuide.Opt(opt)
    GrpStyle.Opt(opt)
    DdlStyle.Opt(opt)
}

SetTranslateControlsVisible(isVisible) {
    opt := isVisible ? "-Hidden" : "+Hidden"
    GrpTranslate.Opt(opt)
    TxtLangFrom.Opt(opt)
    DdlLangFrom.Opt(opt)
    TxtLangTo.Opt(opt)
    DdlLangTo.Opt(opt)
    BtnSwapLang.Opt(opt)
    BtnFetchLangs.Opt(opt)
    TxtTranslateTip.Opt(opt)
}

SetCsControlsVisible(isVisible) {
    opt := isVisible ? "-Hidden" : "+Hidden"
    GrpCs.Opt(opt)
    TxtCsAction.Opt(opt)
    DdlCsAction.Opt(opt)
    TxtCsCustType.Opt(opt)
    DdlCsCustType.Opt(opt)
    TxtCsStyle.Opt(opt)
    DdlCsStyle.Opt(opt)
    BtnCsGuide.Opt(opt)
    TxtCsGreet.Opt(opt)
    CmbCsGreet.Opt(opt)
    TxtCsBrand.Opt(opt)
    EditCsBrand.Opt(opt)
    BtnEditSop.Opt(opt)
    TxtCsTip.Opt(opt)
    TxtCsTip2.Opt(opt)
}

ApplyAppModeUI(appMode) {
    BtnToggleMode.Text := GetModeButtonLabel(appMode)

    if (appMode = "translate") {
        SetCorrectControlsVisible(false)
        SetCsControlsVisible(false)
        SetTranslateControlsVisible(true)
        StatusBar.SetText(" Mode Translate aktif. Blok teks lalu tekan hotkey untuk menerjemahkan.")
        A_IconTip := "Auto Translate — Gemini AI"
    } else if (appMode = "cs") {
        SetCorrectControlsVisible(false)
        SetTranslateControlsVisible(false)
        SetCsControlsVisible(true)
        StatusBar.SetText(" Mode Customer Service + SOP aktif. Blok chat lalu tekan hotkey.")
        A_IconTip := "Auto Customer Service — Gemini AI"
    } else {
        SetTranslateControlsVisible(false)
        SetCsControlsVisible(false)
        SetCorrectControlsVisible(true)
        StatusBar.SetText(" Mode Correct aktif. Blok teks lalu tekan hotkey untuk mengoreksi.")
        A_IconTip := "Auto Correct — Gemini AI"
    }
}

SwapLanguages(*) {
    fromCode := GetLangCode(DdlLangFrom.Text)
    toCode   := GetLangCode(DdlLangTo.Text)

    if (fromCode = "auto") {
        ToolTip("Tidak bisa swap dari Deteksi Otomatis.")
        SetTimer(() => ToolTip(), -1800)
        return
    }

    newFromIdx := 1
    for i, entry in LangOptions {
        code := StrSplit(entry, "|")[1]
        if (code = toCode)
            newFromIdx := i
    }

    toListIdx := 1
    for i, entry in LangOptions {
        code := StrSplit(entry, "|")[1]
        if (code = fromCode && code != "auto") {
            toListIdx := i - 1
            break
        }
    }

    DdlLangFrom.Choose(newFromIdx)
    DdlLangTo.Choose(toListIdx)
    SaveSettings()
}

GetLangCode(displayText) {
    for _, entry in LangOptions {
        parts := StrSplit(entry, "|")
        if (parts[2] = displayText)
            return parts[1]
    }
    return "auto"
}

; ==============================================================================
; FETCH BAHASA DARI GEMINI
; ==============================================================================
FetchLanguagesFromGemini(*) {
    global LangOptions, SavedLangFrom, SavedLangTo

    if (SavedApiKey = "") {
        MsgBox("Isi API Key terlebih dahulu!", "API Key Kosong", 48)
        return
    }

    BtnFetchLangs.Opt("+Disabled")
    BtnFetchLangs.Text := "⏳ Fetching..."
    StatusBar.SetText(" Menanyakan daftar bahasa ke Gemini...")

    prompt := 'Berikan daftar bahasa yang kamu dukung untuk penerjemahan dalam format JSON array.'
           . ' Setiap item harus berisi "code" (kode BCP-47/ISO 639) dan "name" (nama bahasa dalam Bahasa Indonesia).'
           . ' Prioritaskan: bahasa-bahasa daerah Indonesia (Jawa, Sunda, Minangkabau, Bali, Bugis, Madura, Batak, Dayak, Sasak, Makassar, Aceh, Banjar, Lampung, dll), bahasa nasional Asia Tenggara, dan bahasa internasional utama.'
           . ' Format output HANYA JSON valid, tidak ada teks lain, tidak ada markdown, tidak ada pengantar.'
           . ' Contoh format: [{"code":"id","name":"Indonesia"},{"code":"jv","name":"Jawa"},{"code":"en","name":"Inggris"}]'
           . ' Targetkan minimal 40 bahasa.'

    sysPrompt := "Kamu adalah asisten yang mengembalikan data JSON murni tanpa penjelasan apapun."

    rawJson := SendGeminiFastHidden(SavedApiKey, SavedModel, sysPrompt, prompt)

    BtnFetchLangs.Opt("-Disabled")
    BtnFetchLangs.Text := "🔄 Fetch Bahasa"

    if (rawJson = "") {
        StatusBar.SetText(" Fetch bahasa gagal — koneksi atau timeout.")
        return
    }

    rawJson := RegExReplace(rawJson, "^```[a-z]*\s*", "")
    rawJson := RegExReplace(rawJson, "\s*```$", "")
    rawJson := Trim(rawJson)

    parsed := []
    pos := 1
    while (pos := RegExMatch(rawJson, '"code"\s*:\s*"([^"]+)"\s*,\s*"name"\s*:\s*"([^"]+)"', &m, pos)) {
        parsed.Push({code: m[1], name: m[2]})
        pos += m.Len
    }
    if (parsed.Length = 0) {
        pos := 1
        while (pos := RegExMatch(rawJson, '"name"\s*:\s*"([^"]+)"\s*,\s*"code"\s*:\s*"([^"]+)"', &m, pos)) {
            parsed.Push({code: m[2], name: m[1]})
            pos += m.Len
        }
    }

    if (parsed.Length = 0) {
        MsgBox("Gagal parse daftar bahasa dari Gemini.`nResponse:`n" SubStr(rawJson, 1, 300), "Parse Error", 48)
        StatusBar.SetText(" Fetch bahasa gagal — parse error.")
        return
    }

    newOptions := ["auto|🔍 Deteksi Otomatis"]
    for _, item in parsed {
        if (item.code != "auto")
            newOptions.Push(item.code "|" item.name)
    }
    LangOptions := newOptions

    cacheStr := ""
    for i, entry in LangOptions
        cacheStr .= (i > 1 ? "||" : "") entry
    IniWrite(cacheStr, IniFile, "Languages", "Cache")
    IniWrite(FormatTime(, "yyyy-MM-dd HH:mm:ss"), IniFile, "Languages", "FetchedAt")

    RebuildLangDropdowns()

    StatusBar.SetText(" Berhasil fetch " (LangOptions.Length - 1) " bahasa dari Gemini (" FormatTime(, "HH:mm:ss") ")")
    TrayTip("Ditemukan " (LangOptions.Length - 1) " bahasa yang didukung.", "Fetch Bahasa Sukses", 1)
}

LoadCachedLanguages(iniFile, defaultList) {
    cacheStr := IniRead(iniFile, "Languages", "Cache", "")
    if (cacheStr = "")
        return defaultList

    entries := StrSplit(cacheStr, "||")
    if (entries.Length < 2)
        return defaultList

    result := []
    for _, entry in entries {
        if (Trim(entry) != "")
            result.Push(entry)
    }
    return (result.Length >= 2) ? result : defaultList
}

RebuildLangDropdowns() {
    global SavedLangFrom, SavedLangTo

    prevFromCode := GetLangCode(DdlLangFrom.Text)
    prevToDisplay := DdlLangTo.Text
    prevToCode := ""
    for _, entry in LangOptions {
        parts := StrSplit(entry, "|")
        if (parts[2] = prevToDisplay) {
            prevToCode := parts[1]
            break
        }
    }

    fromItems := []
    for _, entry in LangOptions
        fromItems.Push(StrSplit(entry, "|")[2])

    toItems := []
    for _, entry in LangOptions {
        code := StrSplit(entry, "|")[1]
        if (code != "auto")
            toItems.Push(StrSplit(entry, "|")[2])
    }

    DdlLangFrom.Delete()
    DdlLangFrom.Add(fromItems)

    DdlLangTo.Delete()
    DdlLangTo.Add(toItems)

    newFromIdx := 1
    for i, entry in LangOptions {
        if (StrSplit(entry, "|")[1] = prevFromCode) {
            newFromIdx := i
            break
        }
    }
    DdlLangFrom.Choose(newFromIdx)

    newToIdx := 1
    toOffset := 0
    for i, entry in LangOptions {
        code := StrSplit(entry, "|")[1]
        if (code = "auto")
            continue
        toOffset++
        if (code = prevToCode) {
            newToIdx := toOffset
            break
        }
    }
    DdlLangTo.Choose(newToIdx)

    SaveSettings()
}

; ==============================================================================
; FUNGSI-FUNGSI LOGIKA
; ==============================================================================
OnMode3Click(*) {
    if (ChkMode3.Value = 1 && ChkMode4.Value = 1) {
        ChkMode4.Value := 0
        ToolTip("Mode 3 & 4 tidak bisa bersamaan — Mode 4 dinonaktifkan.")
        SetTimer(() => ToolTip(), -2000)
    }
    UpdateModeConflictState()
    SaveSettings()
}

OnMode4Click(*) {
    if (ChkMode4.Value = 1 && ChkMode3.Value = 1) {
        ChkMode3.Value := 0
        ToolTip("Mode 3 & 4 tidak bisa bersamaan — Mode 3 dinonaktifkan.")
        SetTimer(() => ToolTip(), -2000)
    }
    UpdateModeConflictState()
    SaveSettings()
}

UpdateModeConflictState() {
    if (ChkMode3.Value = 1) {
        ChkMode4.Opt("+Disabled")
    } else {
        ChkMode4.Opt("-Disabled")
    }
    if (ChkMode4.Value = 1) {
        ChkMode3.Opt("+Disabled")
    } else {
        ChkMode3.Opt("-Disabled")
    }
}

ToggleApiVisibility(*) {
    static isShown := false
    isShown := !isShown
    EditApi.Opt(isShown ? "-Password" : "+Password")
    BtnToggleApi.Text := isShown ? "Sembunyi" : "Lihat"
}

HideToTray() {
    MyGui.Hide()
    TrayTip("Aplikasi berjalan di System Tray. Klik ikon di pojok kanan bawah.", "Auto Correct/Translate/CS Aktif", 1)
}

SaveSettings() {
    global SavedApiKey, SavedHotkey, SavedModes, SavedStyle, SavedModel, SavedDelay, SavedLangFrom, SavedLangTo
    global SavedCsStyle, SavedCsAction, SavedCsCustType, SavedCsGreet, SavedCsBrand, CurrentHotkey

    SavedApiKey := Trim(EditApi.Value)
    IniWrite(SavedApiKey, IniFile, "Settings", "ApiKey")

    if (Trim(CmbModel.Text) != "") {
        SavedModel := Trim(CmbModel.Text)
        IniWrite(SavedModel, IniFile, "Settings", "Model")
    }

    normHk := NormalizeHotkey(HkControl.Value)
    if (normHk != "" && !RegExMatch(normHk, "^[\^!+#]+$") && normHk != NormalizeHotkey(CurrentHotkey)) {
        SavedHotkey := normHk
        IniWrite(SavedHotkey, IniFile, "Settings", "Hotkey")
        ApplyHotkey(SavedHotkey)
    }

    SavedModes := ChkMode1.Value "," ChkMode2.Value "," ChkMode3.Value "," ChkMode4.Value
    IniWrite(SavedModes, IniFile, "Settings", "Modes")

    SavedStyle := DdlStyle.Value
    IniWrite(SavedStyle, IniFile, "Settings", "Style")

    SavedDelay := EditDelay.Value != "" ? EditDelay.Value : "10"
    IniWrite(SavedDelay, IniFile, "Settings", "AutoDelay")
    IniWrite(ChkAutoTimer.Value ? "1" : "0", IniFile, "Settings", "AutoTimerOn")

    ; Simpan pilihan bahasa
    SavedLangFrom := GetLangCode(DdlLangFrom.Text)
    IniWrite(SavedLangFrom, IniFile, "Settings", "LangFrom")

    toLangDisplay := DdlLangTo.Text
    for _, entry in LangOptions {
        parts := StrSplit(entry, "|")
        if (parts[2] = toLangDisplay) {
            SavedLangTo := parts[1]
            break
        }
    }
    IniWrite(SavedLangTo, IniFile, "Settings", "LangTo")

    ; Simpan pengaturan Mode CS
    SavedCsAction := DdlCsAction.Value
    IniWrite(SavedCsAction, IniFile, "Settings", "CsAction")

    SavedCsCustType := DdlCsCustType.Value
    IniWrite(SavedCsCustType, IniFile, "Settings", "CsCustType")

    SavedCsStyle := DdlCsStyle.Value
    IniWrite(SavedCsStyle, IniFile, "Settings", "CsStyle")

    SavedCsGreet := Trim(CmbCsGreet.Text) != "" ? Trim(CmbCsGreet.Text) : "Otomatis"
    IniWrite(SavedCsGreet, IniFile, "Settings", "CsGreet")

    SavedCsBrand := Trim(EditCsBrand.Value)
    IniWrite(SavedCsBrand, IniFile, "Settings", "CsBrand")

    StatusBar.SetText(" Pengaturan otomatis tersimpan (" FormatTime(, "HH:mm:ss") ")")
}

FetchAvailableModels(*) {
    global AvailableModels
    SaveSettings()
    if (SavedApiKey = "") {
        MsgBox("Isi API Key terlebih dahulu!", "API Key Kosong", 48)
        return
    }

    StatusBar.SetText(" Mengambil daftar model aktif dari akun Google AI Studio...")
    url := "https://generativelanguage.googleapis.com/v1beta/models?key=" SavedApiKey
    tempOut := A_Temp "\gemini_models.json"
    if FileExist(tempOut)
        FileDelete(tempOut)

    cmd := 'curl.exe -s -m 15 "' url '" -o "' tempOut '"'
    RunSilentProcess(cmd)

    if !FileExist(tempOut) {
        MsgBox("Gagal terhubung ke server Google via curl.", "Koneksi Error", 16)
        return
    }

    resp := FileRead(tempOut, "UTF-8")
    FileDelete(tempOut)

    modelList := []
    pos := 1
    while (pos := RegExMatch(resp, '"name"\s*:\s*"models/([^"]+)"', &m, pos)) {
        mName := m[1]
        if InStr(mName, "flash") && !InStr(mName, "embedding") && !InStr(mName, "vision") && !InStr(mName, "audio") && !InStr(mName, "image")
            modelList.Push(mName)
        pos += m.Len
    }

    if (modelList.Length > 0) {
        AvailableModels := modelList
        CmbModel.Delete()
        CmbModel.Add(modelList)

        chosenIdx := 1
        for i, name in modelList {
            if InStr(name, "lite-latest") {
                chosenIdx := i
                break
            } else if InStr(name, "flash-lite") || InStr(name, "lite") {
                chosenIdx := i
            }
        }
        CmbModel.Choose(chosenIdx)
        SaveSettings()
        StatusBar.SetText(" Berhasil memuat " modelList.Length " model Flash aktif!")
        MsgBox("Ditemukan " modelList.Length " model aktif.`nModel diset ke: " CmbModel.Text, "Sukses", 64)
    } else {
        StatusBar.SetText(" Tidak ada model Flash yang ditemukan.")
        MsgBox("Tidak ada model Flash yang tersedia di akun ini. Cek API Key.", "Model Tidak Ditemukan", 48)
    }
}

ShowGuide(*) {
    GuideGui := Gui("+Owner" MyGui.Hwnd, "Panduan Jenis Koreksi")
    GuideGui.SetFont("s9", "Segoe UI")
    GuideGui.Add("Text", "x15 y15 w740", "Panduan lengkap pilihan Jenis Koreksi (bisa dicentang lebih dari satu, kecuali Mode 3 && 4):")

    lv := GuideGui.Add("ListView", "x15 y35 w740 h220 -Multi", ["Jenis Koreksi", "Fungsi", "Cocok untuk"])
    f1 := "Perbaiki struktur kalimat (SPOK), imbuhan (me-, ber-, ke-an), dan kalimat tidak efektif."
    k1 := "Tulisan yang kalimatnya berantakan atau tidak gramatikal."
    lv.Add("", "1. Koreksi Tata Bahasa", f1, k1)

    f2 := "Perbaiki ejaan, tanda baca, huruf kapital, kata depan di/ke, dan kata baku KBBI."
    k2 := "Tulisan cepat/chat yang banyak typo atau tidak ikuti EYD."
    lv.Add("", "2. Koreksi EYD V", f2, k2)

    f3 := "Gabungan lengkap: EYD + Tata Bahasa + perapian diksi agar enak dibaca."
    k3 := "Dokumen, email kerja, artikel. Tidak bisa dipakai barengan Mode 4."
    lv.Add("", "3. Penyuntingan Menyeluruh", f3, k3)

    f4 := "Hanya perbaiki typo dan tanda baca TANPA mengubah gaya kalimat asli."
    k4 := "Tulisan yang ingin tetap natural dan lolos deteksi AI. Tidak bisa barengan Mode 3."
    lv.Add("", "4. Swasunting (Anti-AI)", f4, k4)

    lv.ModifyCol(1, 165)
    lv.ModifyCol(2, 300)
    lv.ModifyCol(3, 255)

    tips := "Tips Kombinasi:`n• Mode 1 + 2 = koreksi standar lengkap`n• Mode 1 + 2 + 3 = proofreading profesional`n• Mode 1 + 2 + 4 = rapi tapi gaya tetap asli (Anti-AI)`n• Mode 3 && 4 tidak bisa bersamaan (saling bertentangan)"
    GuideGui.Add("Text", "x15 y270 w740", tips)
    BtnCloseGuide := GuideGui.Add("Button", "x650 y330 w105 h30", "Tutup")
    BtnCloseGuide.OnEvent("Click", (*) => GuideGui.Destroy())

    GuideGui.Show("w770 h375")
}

ShowCsGuide(*) {
    CsGui := Gui("+Owner" MyGui.Hwnd, "Panduan Gaya Bahasa Customer Service")
    CsGui.SetFont("s9", "Segoe UI")
    CsGui.Add("Text", "x15 y15 w760", "Panduan 6 Gaya Bahasa Customer Service & Sistem SOP:")

    lv := CsGui.Add("ListView", "x15 y35 w760 h230 -Multi", ["Gaya Bahasa", "Ciri Khas", "Industri & Situasi Tepat"])
    lv.Add("", "1. Formal & Profesional", "Kalimat baku, sopan, sapaan Bapak/Ibu, tanpa slang/singkatan.", "Perbankan, Kesehatan, Korporat, B2B, Legal.")
    lv.Add("", "2. Ramah & Hangat", "Sopan, cair, sapaan Kak/Bu/Pak, apresiatif, boleh emoji relevan.", "E-commerce, Ritel, Hospitality, tanya produk/order.")
    lv.Add("", "3. Empatik & Solutif", "Minta maaf tulus, validasi emosi tanpa menyalahkan, beri solusi.", "Semua industri saat komplain, refund, paket telat.")
    lv.Add("", "4. Singkat, Padat & Inti", "Kalimat pendek, poin/penomoran (1,2,3), minim basa-basi.", "Tech/Telco, live chat padat, panduan troubleshooting.")
    lv.Add("", "5. Kasual & Kekinian", "Seperti teman sebaya, bahasa santai, humor ringan, slang wajar.", "Lifestyle, F&B, Gaming, Gen Z/Milenial, info promo.")
    lv.Add("", "6. Adaptif (Mirroring)", "Menyesuaikan register bahasa mengikuti gaya chat pelanggan.", "Semua situasi agar lawan bicara langsung nyaman.")

    lv.ModifyCol(1, 155)
    lv.ModifyCol(2, 315)
    lv.ModifyCol(3, 270)

    tips := "Tips Penggunaan SOP & Tipe Pelanggan:`n"
          . "• Langganan / Klien Tetap (WA/B2B): AI tidak akan meminta nomor resi/order dan memakai bahasa yang lebih akrab & langsung eksekusi.`n"
          . "• Klik 'Edit SOP & Pantangan AI' untuk menulis aturan baku toko atau mencatat kesalahan chat sebelumnya agar tidak terulang."
    CsGui.Add("Text", "x15 y275 w760", tips)
    BtnCloseCs := CsGui.Add("Button", "x670 y345 w105 h30", "Tutup")
    BtnCloseCs.OnEvent("Click", (*) => CsGui.Destroy())

    CsGui.Show("w790 h390")
}

; ==============================================================================
; PROSES UTAMA: AMBIL TEKS -> KIRIM KE GEMINI -> TEMPEL HASIL
; ==============================================================================
ProcessText(*) {
    static isBusy := false
    if (isBusy) {
        ToolTip("Sedang memproses, harap tunggu...")
        SetTimer(() => ToolTip(), -1500)
        return
    }

    if (SavedApiKey = "") {
        MsgBox("API Key Google AI Studio belum diisi!", "API Key Kosong", 48)
        MyGui.Show()
        return
    }

    if (SavedAppMode = "correct") {
        if (ChkMode1.Value = 0 && ChkMode2.Value = 0 && ChkMode3.Value = 0 && ChkMode4.Value = 0) {
            MsgBox("Pilih minimal satu jenis koreksi!", "Mode Belum Dipilih", 48)
            MyGui.Show()
            return
        }
    }

    ; === AUTO-TIMER ===
    if (ChkAutoTimer.Value = 1) {
        delayMs := Integer(SavedDelay) * 1000
        loop delayMs // 100 {
            remaining := Ceil((delayMs - (A_Index - 1) * 100) / 1000)
            modeLabel := (SavedAppMode = "translate") ? "terjemah" : (SavedAppMode = "cs" ? "CS" : "koreksi")
            ToolTip("⏱ Auto-" modeLabel " dalam " remaining " detik...  (Esc = batal)")
            if GetKeyState("Escape", "P") {
                ToolTip()
                return
            }
            Sleep(100)
        }
        ToolTip()
    }

    isBusy := true

    KeyWait("Ctrl", "T0.5")
    KeyWait("Shift", "T0.5")
    KeyWait("Alt", "T0.5")

    ClipSaved := ClipboardAll()
    A_Clipboard := ""
    Send("^c")
    if !ClipWait(1) {
        A_Clipboard := ClipSaved
        ToolTip("Tidak ada teks yang diblok!")
        SetTimer(() => ToolTip(), -1500)
        isBusy := false
        return
    }

    SelectedText := A_Clipboard
    if (Trim(SelectedText) = "") {
        A_Clipboard := ClipSaved
        isBusy := false
        return
    }

    if (SavedAppMode = "translate") {
        fromCode := GetLangCode(DdlLangFrom.Text)
        toCode   := ""
        toLangDisplay := DdlLangTo.Text
        for _, entry in LangOptions {
            parts := StrSplit(entry, "|")
            if (parts[2] = toLangDisplay) {
                toCode := parts[1]
                break
            }
        }
        if (toCode = "")
            toCode := "id"

        ToolTip("🌐 Menerjemahkan...")
        SystemPrompt := BuildTranslatePrompt(fromCode, toCode)
    } else if (SavedAppMode = "cs") {
        SaveSettings()
        ToolTip("🎧 Menyusun respons CS sesuai SOP...")
        SystemPrompt := BuildCsPrompt(SavedCsAction, SavedCsCustType, SavedCsStyle, SavedCsGreet, SavedCsBrand)
    } else {
        ToolTip("✏️ Mengoreksi...")
        SystemPrompt := BuildPrompt(ChkMode1.Value, ChkMode2.Value, ChkMode3.Value, ChkMode4.Value, DdlStyle.Value)
    }

    ResultText := SendGeminiFastHidden(SavedApiKey, SavedModel, SystemPrompt, SelectedText)
    ToolTip()

    if (ResultText != "") {
        A_Clipboard := ResultText
        ClipWait(0.8)
        Send("^v")
        Sleep(150)
    }

    A_Clipboard := ClipSaved
    isBusy := false
}

; ==============================================================================
; BUILD PROMPT CUSTOMER SERVICE (CS) DENGAN SOP & NEGATIVE CONSTRAINTS
; ==============================================================================
BuildCsPrompt(csAction, csCustType, csStyle, csGreet, csBrand) {
    cleanGreet := Trim(csGreet)
    isAutoGreet := (cleanGreet = "" || cleanGreet = "Otomatis")

    ; 1. Aturan Sapaan
    greetRule := ""
    if (!isAutoGreet) {
        greetRule := "ATURAN SAPAAN WAJIB: "
            . "Pengguna mengatur sapaan menjadi '" cleanGreet "'. "
            . "Anda WAJIB menyapa dan menyebut pelanggan dengan '" cleanGreet "' (contoh: 'Halo " cleanGreet "...', 'Terima kasih " cleanGreet "...'). "
            . "DILARANG menggunakan kata sapaan lain yang bertentangan dengan '" cleanGreet "'. "
    } else {
        greetRule := "ATURAN SAPAAN: Deteksi panggilan yang relevan dari isi chat pelanggan (misalnya jika pelanggan menyebut 'Bu' atau 'Pak', sapa kembali dengan 'Bu' atau 'Pak'; jika tidak ada petunjuk, gunakan 'Kak' atau 'Bapak/Ibu' sesuai gaya bahasa). "
    }

    ; 2. Aturan Tipe Pelanggan (Langganan vs Umum)
    custTypeRule := ""
    if (csCustType = 1) {
        custTypeRule := "TIPE PELANGGAN: LANGGANAN / KLIEN TETAP (WHATSAPP / B2B LANGSUNG). "
            . "Pelanggan ini sudah sering bertransaksi dan dikenal secara personal. "
            . "DILARANG KERAS bertanya nomor pesanan, nomor resi, nomor invoice, atau meminta bukti pembelian karena terasa kaku, jauh, dan memperlambat proses. "
            . "Gunakan pendekatan yang akrab, personal, dan langsung fokus pada penyelesaian masalah atau tindak lanjut operasional. "
    } else {
        custTypeRule := "TIPE PELANGGAN: PELANGGAN BARU / UMUM (MARKETPLACE / CS UMUM). "
            . "Jika memang dibutuhkan untuk pelacakan sistem, boleh meminta nomor pesanan/resi secara sopan dan singkat. "
    }

    ; 3. Gaya Bahasa
    styleInstruction := ""
    switch csStyle {
        case 1:
            styleInstruction := "GAYA BAHASA: FORMAL DAN PROFESIONAL. "
                . "Gunakan struktur kalimat yang baku, sopan, dan menjaga jarak profesional. Hindari singkatan/bahasa gaul dan jangan gunakan emoji."
        case 2:
            styleInstruction := "GAYA BAHASA: RAMAH DAN HANGAT (Friendly & Warm). "
                . "Tetap sopan namun terasa cair, bersahabat, dan manusiawi. Boleh menggunakan maksimal 1 emoji yang relevan jika situasinya bukan komplain marah."
        case 3:
            styleInstruction := "GAYA BAHASA: EMPATIK DAN SOLUTIF (Empathetic & Apologetic). "
                . "Validasi keluhan pelanggan dan minta maaf dengan tulus tanpa menyalahkan pelanggan, lalu langsung berikan langkah solusi yang konkret dan cepat."
        case 4:
            styleInstruction := "GAYA BAHASA: SINGKAT, PADAT, DAN LANGSUNG KE INTI. "
                . "Gunakan kalimat pendek, langsung pada inti jawaban, dan minimalkan basa-basi tanpa terdengar ketus."
        case 5:
            styleInstruction := "GAYA BAHASA: KASUAL DAN KEKINIAN. "
                . "Gunakan bahasa sehari-hari yang santai, akrab, dan tidak kaku seperti robot."
        case 6:
            styleInstruction := "GAYA BAHASA: ADAPTIF / MIRRORING. "
                . "Analisis nada chat pelanggan. Jika terlihat kesal/komplain kualitas, gunakan gaya Empatik & Solutif yang ringkas. Jika santai, balas dengan Ramah & Hangat."
    }

    ; 4. Negative Constraints (Pagar Anti-Robot & Anti-Wall of Text)
    negativeConstraints := "ATURAN LARANGAN KERAS (NEGATIVE CONSTRAINTS): "
        . "1) DILARANG menulis balasan bertele-tele atau panjang seperti template bot e-commerce (maksimal 2 hingga 3 paragraf pendek). "
        . "2) DILARANG mengulang permintaan maaf di awal dan di akhir pesan (cukup 1 kali permintaan maaf di awal). "
        . "3) DILARANG mencantumkan ulang timestamp/nama pengirim WhatsApp (seperti '[12.49, 11/11/2026] Acc:') ke dalam teks balasan. "
        . "4) JANGAN membuat placeholder dalam kurung siku [...] kecuali benar-benar darurat dan tidak melanggar SOP di bawah. "

    ; 5. Load SOP Kustom dari sop_cs.txt
    sopContent := LoadSopContent()
    sopRule := ""
    if (sopContent != "") {
        sopRule := "`n=== SOP WAJIB & CATATAN PANTANGAN TOKO (PATUHI 100%) ===`n"
                 . sopContent
                 . "`n=== AKHIR SOP ===`n"
    }

    brandInfo := ""
    if (Trim(csBrand) != "") {
        brandInfo := "Identitas/Konteks Toko/CS: " Trim(csBrand) ". "
    }

    actionInstruction := ""
    if (csAction = 2) {
        actionInstruction := "TUGAS: Teks input adalah pesan/chat dari PELANGGAN (bisa berupa copy-paste riwayat chat WhatsApp). "
            . "Susunkan draf BALASAN Customer Service yang siap kirim untuk merespons pesan pelanggan tersebut."
    } else {
        actionInstruction := "TUGAS: Teks input adalah DRAF KASAR atau POIN-POIN catatan dari agen Customer Service. "
            . "Tulis ulang dan sempurnakan draf tersebut menjadi pesan balasan yang utuh, rapi, sopan, dan siap kirim tanpa menghilangkan fakta penting dari draf asli."
    }

    return "Kamu adalah spesialis komunikasi Customer Service profesional di Indonesia. "
         . actionInstruction " "
         . custTypeRule
         . greetRule
         . styleInstruction " "
         . brandInfo
         . negativeConstraints
         . sopRule
         . "Pertahankan format paragraf/baris baru yang rapi dan natural untuk chat WhatsApp. "
         . "Output HANYA teks pesan balasan CS hasil akhir, tanpa pengantar, penjelasan, tanda kutip pembungkus, atau formatting markdown."
}

; ==============================================================================
; BUILD PROMPT TRANSLATE
; ==============================================================================
BuildTranslatePrompt(fromCode, toCode) {
    langNames := Map(
        "auto", "bahasa sumber (deteksi otomatis)",
        "id",   "Bahasa Indonesia",
        "en",   "English",
        "ms",   "Bahasa Melayu",
        "jv",   "Bahasa Jawa",
        "su",   "Bahasa Sunda",
        "min",  "Bahasa Minangkabau",
        "ban",  "Bahasa Bali",
        "bug",  "Bahasa Bugis",
        "mad",  "Bahasa Madura",
        "ar",   "Bahasa Arab",
        "zh",   "Bahasa Mandarin",
        "ja",   "Bahasa Jepang",
        "ko",   "Bahasa Korea",
        "fr",   "Bahasa Prancis",
        "de",   "Bahasa Jerman",
        "es",   "Bahasa Spanyol",
        "pt",   "Bahasa Portugis",
        "ru",   "Bahasa Rusia",
        "hi",   "Bahasa Hindi",
        "th",   "Bahasa Thai",
        "vi",   "Bahasa Vietnam"
    )

    fromName := langNames.Has(fromCode) ? langNames[fromCode] : fromCode
    toName   := langNames.Has(toCode)   ? langNames[toCode]   : toCode

    if (fromCode = "auto") {
        srcInstruction := "Deteksi bahasa sumber secara otomatis."
    } else {
        srcInstruction := "Bahasa sumber: " fromName "."
    }

    return "Kamu adalah penerjemah profesional. " srcInstruction " Terjemahkan teks berikut ke " toName ". "
         . "Pertahankan format paragraf, baris baru, dan tanda baca asli. "
         . "Gunakan register bahasa yang wajar dan alami sesuai konteks teks. "
         . "Output HANYA teks terjemahan, tanpa pengantar, penjelasan, atau markdown."
}

; ==============================================================================
; BUILD PROMPT CORRECT
; ==============================================================================
BuildPrompt(m1, m2, m3, m4, style) {
    styleDesc := ""
    switch style {
        case 1: styleDesc := "Laras: ILMIAH / AKADEMIK (formal tinggi, standar skripsi/jurnal)."
        case 2: styleDesc := "Laras: BAHASA BAKU standar (profesional, sopan, sesuai KBBI)."
        case 3: styleDesc := "Laras: BAHASA SEHARI-HARI yang santai namun tetap rapi dan jelas."
        case 4: styleDesc := "Laras: BAHASA ALAY / GAUL. Ubah teks menjadi gaya alay khas Indonesia: (1) Ganti huruf tertentu dengan angka: a→4, e→3, i→1, o→0, s→5, g→9; (2) Campur huruf kapital dan kecil secara acak di tiap kata; (3) Singkat kata: 'tidak'→'kga'/'gak', 'banget'→'bgt', 'sangat'→'bgt', 'kamu'→'lu'/'km', 'saya'→'aku'/'gw', 'aku'→'gw'; (4) Tambah ekspresi gaul di akhir kalimat jika cocok: 'ea', 'mah', 'deh', 'ygy', 'anjir', 'wkwk', 'hehe'; (5) Apostrof boleh dipakai untuk pemenggalan kata (CmungT, bgt, etc). CONTOH: 'semangat jangan menyerah' → 'CmunG'T 34 jGN Pty4h Cmng'T wkwk'. Output tetap bisa dibaca dan dipahami maksudnya."
    }

    tasks := []

    if (m4 = 1) {
        tasks.Push("SWASUNTING MINIMALIS: HANYA perbaiki typo, tanda baca, dan ejaan fatal. DILARANG menulis ulang kalimat, mengganti diksi, atau mengubah gaya asli penulis.")
    } else {
        if (m3 = 1) {
            tasks.Push("PENYUNTINGAN BAHASA menyeluruh: perbaiki ejaan (EYD V), kata baku (KBBI), tanda baca, struktur tata bahasa (SPOK), dan haluskan diksi.")
        } else {
            if (m1 = 1)
                tasks.Push("KOREKSI TATA BAHASA: perbaiki struktur kalimat (SPOK), keefektifan kalimat, dan imbuhan tanpa mengubah makna asli.")
            if (m2 = 1)
                tasks.Push("KOREKSI EYD V: perbaiki tanda baca (titik, koma, titik dua, titik koma), huruf kapital, kata depan (di/ke dipisah vs imbuhan digabung), dan kata baku KBBI.")
        }
    }

    taskStr := ""
    for i, t in tasks
        taskStr .= i ". " t " "

    return "Penyunting bahasa Indonesia profesional. Tugas kamu: " taskStr styleDesc " Output HANYA teks hasil koreksi tanpa pengantar/penjelasan/kutipan/markdown, pertahankan enter dan paragraf asli."
}

; ==============================================================================
; API & UTILITY
; ==============================================================================
SendGeminiFastHidden(apiKey, modelName, systemInstruction, userText) {
    baseUrl := "https://generativelanguage.googleapis.com/v1beta/models/"
    url := baseUrl modelName ":generateContent?key=" apiKey

    escapedSys  := JsonEscape(systemInstruction)
    escapedUser := JsonEscape(userText)

    jsonPayload := '{"systemInstruction":{"parts":[{"text":"' escapedSys '"}]},'
    jsonPayload .= '"contents":[{"parts":[{"text":"' escapedUser '"}]}],'
    jsonPayload .= '"generationConfig":{"temperature":0.2}}'

    tempReq  := A_Temp "\gemini_req.json"
    tempResp := A_Temp "\gemini_resp.json"

    try {
        if FileExist(tempReq)
            FileDelete(tempReq)
        if FileExist(tempResp)
            FileDelete(tempResp)

        FileAppend(jsonPayload, tempReq, "UTF-8-RAW")

        cmd := 'curl.exe -s -m 20 -X POST "' url '" -H "Content-Type: application/json" --data-binary "@' tempReq '" -o "' tempResp '"'
        RunSilentProcess(cmd)

        respText := FileExist(tempResp) ? FileRead(tempResp, "UTF-8") : ""

        if FileExist(tempReq)
            FileDelete(tempReq)
        if FileExist(tempResp)
            FileDelete(tempResp)

        if (respText = "") {
            MsgBox("Koneksi terputus atau timeout. Coba lagi.", "Timeout", 48)
            return ""
        }

        if InStr(respText, '"error"') {
            errMsg := SubStr(respText, 1, 400)
            MsgBox("Respons Error dari API:`n" errMsg "`n`nPastikan model yang dipilih tersedia di akun kamu.", "API Error", 48)
            return ""
        }

        return ExtractTextFromGeminiJson(respText)
    } catch as err {
        MsgBox("Error: " err.Message, "Error", 16)
        return ""
    }
}

RunSilentProcess(cmdLine) {
    si := Buffer(A_PtrSize = 8 ? 104 : 68, 0)
    NumPut("UInt", si.Size, si, 0)
    pi := Buffer(A_PtrSize = 8 ? 24 : 16, 0)

    if !DllCall("CreateProcessW", "Ptr", 0, "Str", cmdLine, "Ptr", 0, "Ptr", 0, "Int", false, "UInt", 0x08000000, "Ptr", 0, "Ptr", 0, "Ptr", si, "Ptr", pi)
        return false

    hProcess := NumGet(pi, 0, "Ptr")
    hThread  := NumGet(pi, A_PtrSize, "Ptr")

    DllCall("WaitForSingleObject", "Ptr", hProcess, "UInt", 20000)
    DllCall("CloseHandle", "Ptr", hThread)
    DllCall("CloseHandle", "Ptr", hProcess)
    return true
}

JsonEscape(str) {
    str := StrReplace(str, "\", "\\")
    str := StrReplace(str, '"', '\"')
    str := StrReplace(str, "`r", "\r")
    str := StrReplace(str, "`n", "\n")
    str := StrReplace(str, "`t", "\t")
    return str
}

ExtractTextFromGeminiJson(jsonStr) {
    pos := InStr(jsonStr, '"text":')
    if !pos
        return ""

    startQuote := InStr(jsonStr, '"', , pos + 7)
    if !startQuote
        return ""

    curr := startQuote + 1
    result := ""
    len := StrLen(jsonStr)

    while (curr <= len) {
        ch := SubStr(jsonStr, curr, 1)
        if (ch = "\") {
            nextCh := SubStr(jsonStr, curr + 1, 1)
            if (nextCh = "n")
                result .= "`n"
            else if (nextCh = "r")
                result .= "`r"
            else if (nextCh = "t")
                result .= "`t"
            else if (nextCh = '"')
                result .= '"'
            else if (nextCh = "\")
                result .= "\"
            else
                result .= nextCh
            curr += 2
        } else if (ch = '"') {
            break
        } else {
            result .= ch
            curr += 1
        }
    }
    return RTrim(result, "`r`n ")
}