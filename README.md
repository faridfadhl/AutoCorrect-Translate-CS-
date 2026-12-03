# AutoCorrect-Translate-CS-
Asisten desktop ringan berbasis AutoHotkey v2 &amp; Google Gemini AI untuk koreksi EYD/KBBI, terjemahan bahasa daerah/internasional, dan balas chat Customer Service sesuai SOP.

# Auto Correct / Translate / CS — Gemini AI (AutoHotkey v2)

Asisten produktivitas berbasis **AutoHotkey v2** untuk Windows yang terintegrasi dengan **Google Gemini API**. Cukup blok teks di aplikasi mana saja (WhatsApp Desktop, Browser, Word, Excel, Notepad), tekan *hotkey*, dan teks akan otomatis dikoreksi, diterjemahkan, atau dibalas sesuai SOP Customer Service.

## ✨ Fitur Utama

1. **✏️ Mode Auto Correct (Bahasa Indonesia)**
   - Koreksi Tata Bahasa (struktur SPOK & keefektifan kalimat).
   - Koreksi **EYD V** & kata baku **KBBI**.
   - Penyuntingan Menyeluruh vs **Swasunting / Anti-AI** (hanya memperbaiki *typo* & tanda baca tanpa mengubah gaya bahasa asli).
   - Pilihan laras bahasa: Ilmiah, Baku Standar, Santai, hingga Bahasa Gaul.

2. **🌐 Mode Auto Translate**
   - Deteksi bahasa sumber otomatis.
   - Mendukung bahasa internasional serta **bahasa daerah Indonesia** (Jawa, Sunda, Minangkabau, Bali, Bugis, Madura, dll.) dengan fitur *Fetch Bahasa* langsung dari Gemini.

3. **🎧 Mode Customer Service (CS) + SOP Kustom**
   - Menyusun balasan dari *copy-paste* chat pelanggan atau memoles draf kasar agen CS.
   - Membedakan konteks **Pelanggan Tetap/WA/B2B** (tanpa menanyakan nomor resi) dan **Pelanggan Baru/Marketplace**.
   - Mendukung file aturan `sop_cs.txt` yang bisa diedit langsung dari aplikasi untuk mencegah kesalahan berulang.

4. **⚡ Ringan & Tanpa Dependensi Eksternal**
   - Berjalan murni menggunakan AutoHotkey v2 dan `curl.exe` bawaan Windows 10/11 (tanpa perlu instal Python atau Node.js).
   - Mendukung *System Tray*, *Auto-Timer*, dan opsi *Windows Startup*.

## 🛠️ Cara Menggunakan

1. Instal **[AutoHotkey v2.0](https://www.autohotkey.com/)** di Windows.
2. Unduh file `AutoCorrect-Translate-CS.ahk` dari repositori ini, lalu klik dua kali untuk menjalankannya.
3. Dapatkan API Key gratis di **[Google AI Studio](https://aistudio.google.com/)**, lalu tempelkan ke kolom **API Key** di aplikasi.
4. Blok teks di aplikasi mana saja, lalu tekan hotkey default **`Ctrl + Shift + X`** (bisa diubah sesuai keinginan).

## 📸 Tampilan Aplikasi

<img width="570" height="834" alt="image" src="https://github.com/user-attachments/assets/69a84d10-86b9-46de-a35c-2b383d59f35d" />
<img width="573" height="835" alt="image" src="https://github.com/user-attachments/assets/0e67eeea-5178-4d06-99d5-96de0a98835e" />



## 📄 Lisensi

Proyek ini dirilis di bawah lisensi [MIT](LICENSE) — bebas digunakan, dimodifikasi, dan didistribusikan secara gratis.
