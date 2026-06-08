# IDE Font Kit — Operational Guide

## Overview

IDE Font Kit adalah sistem font terpusat untuk VS Code-family editors (VS Code, Antigravity, Cursor) dan webview extensions. Sistem ini beroperasi dari direktori home, bukan dari dalam project manapun.

Direktori root:

```
C:\Users\farha\.ide-font-kit
```

Source of truth terdiri dari dua file saja:

- `font-config.json` — definisi font aktif
- `scripts\sync-font-kit.ps1` — runtime engine dan semua host adapter

Semua file lain di `out\` adalah generated output. Jangan edit manual.

---

## Struktur Direktori

```
C:\Users\farha\.ide-font-kit\
├── font-config.json
├── README.md
├── docs\
│   ├── AGENTS.md
│   └── font-kit-language.md
|   └── font-kit-operational-guide.md
├── out\
│   ├── customAgentFont.css          <- generated, jangan diedit
│   └── fixAgentFont.js              <- generated, jangan diedit
└── scripts\
    ├── apply-font-kit.cmd
    └── sync-font-kit.ps1
```

---

## Prasyarat

### 1. Instalasi Font

Font harus ter-install di sistem sebelum sync dijalankan. IDE Font Kit mendukung dua lokasi instalasi:

**System-wide** (untuk semua user):
```
C:\Windows\Fonts
```

**Per-user** (hanya untuk user aktif):
```
C:\Users\farha\AppData\Local\Microsoft\Windows\Fonts
```

Untuk memverifikasi font sudah ter-install, jalankan salah satu command berikut:

```powershell
# Cek di system fonts
Get-ChildItem "C:\Windows\Fonts" | Where-Object { $_.Name -match "NamaFont" }

# Cek di per-user fonts
Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Fonts" | Where-Object { $_.Name -match "NamaFont" }
```

Untuk memverifikasi nama family yang terdaftar di Windows (nama ini harus cocok persis dengan nilai di `font-config.json`):

```powershell
[System.Reflection.Assembly]::LoadWithPartialName("System.Drawing") | Out-Null
[System.Drawing.FontFamily]::Families | Where-Object { $_.Name -match "NamaFont" } | Select-Object Name
```

**Catatan penting untuk per-user fonts:** Electron (engine di balik VS Code-family) terkadang tidak dapat me-resolve per-user fonts tanpa deklarasi `@font-face` eksplisit dengan `src: local()`. Script `sync-font-kit.ps1` harus mengandung deklarasi `@font-face` untuk setiap font yang digunakan agar font per-user dapat di-render dengan benar. Tanpa ini, Electron akan fallback ke font default tanpa menampilkan error apapun.

### 2. PowerShell Execution Policy

Windows secara default memblokir eksekusi script `.ps1` yang tidak disign. Inilah mengapa command berikut **tidak akan berjalan**:

```powershell
# TIDAK BERFUNGSI — akan error "not recognized" atau "execution policy"
.\scripts\sync-font-kit.ps1
sync-font-kit.ps1
```

Command yang benar menggunakan flag `-ExecutionPolicy Bypass` secara eksplisit.

---

## Command Referensi

Semua command diasumsikan dijalankan dari direktori mana saja di PowerShell. Command menggunakan `$HOME` yang otomatis resolve ke `C:\Users\farha`.

### Sync tanpa mengubah konfigurasi

Gunakan ini setelah update script, setelah install font baru, atau setelah update IDE.

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1"
```

### Ganti font UI dan code sekaligus

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1" `
  -UiFontFamily "Nama Font UI" `
  -CodeFontFamily "Nama Font Code"
```

### Ganti hanya font UI

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1" `
  -UiFontFamily "Nama Font UI"
```

### Ganti hanya font code

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1" `
  -CodeFontFamily "Nama Font Code"
```

### Ganti fallback stack UI

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1" `
  -UiFallbacks "Segoe UI","sans-serif"
```

### Ganti fallback stack code

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1" `
  -CodeFallbacks "Consolas","Courier New","monospace"
```

---

## Workflow Standar: Ganti Font

Urutan yang benar setiap kali ingin mengganti font:

**Langkah 1 — Install font di sistem**

Download file `.ttf` atau `.otf`, lalu install dengan klik kanan pada file font dan pilih "Install for all users" (system-wide) atau "Install" (per-user). Verifikasi nama family yang terdaftar:

```powershell
[System.Reflection.Assembly]::LoadWithPartialName("System.Drawing") | Out-Null
[System.Drawing.FontFamily]::Families | Where-Object { $_.Name -match "NamaFont" } | Select-Object Name
```

Gunakan nama yang muncul dari command di atas — bukan nama file `.ttf`.

**Langkah 2 — Update `font-config.json`**

Edit file `C:\Users\farha\.ide-font-kit\font-config.json`:

```json
{
    "ui": {
        "fontFamily": "Nama Family UI Sesuai Output Command",
        "fallbacks": [
            "Segoe UI",
            "sans-serif"
        ]
    },
    "code": {
        "fontFamily": "Nama Family Code Sesuai Output Command",
        "fallbacks": [
            "Courier New",
            "monospace"
        ]
    },
    "version": 1
}
```

**Langkah 3 — Pastikan `@font-face` untuk font baru ada di script**

Jika font ter-install per-user, buka `scripts\sync-font-kit.ps1` dan cari blok `@font-face` di bagian `$fusionCss`. Tambahkan deklarasi untuk font baru:

```css
@font-face { font-family: 'Nama Family UI'; src: local('Nama Family UI Regular'), local('Nama Family UI'); font-weight: normal; }
@font-face { font-family: 'Nama Family UI'; src: local('Nama Family UI Bold'), local('Nama Family UI Bold'); font-weight: bold; }
@font-face { font-family: 'Nama Family Code'; src: local('Nama Family Code Regular'), local('Nama Family Code'); font-weight: normal; }
@font-face { font-family: 'Nama Family Code'; src: local('Nama Family Code Bold'), local('Nama Family Code Bold'); font-weight: bold; }
```

Deklarasi ini harus ditambahkan di **lima tempat** dalam script: `$fusionCss`, template CSS di dalam `$shadowJs`, `$codexWebviewCss`, `$claudeWebviewCss`, dan `$antigravityWebviewCss`.

**Langkah 4 — Jalankan sync**

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1"
```

**Langkah 5 — Restart IDE penuh**

"Reload Window" tidak cukup untuk perubahan workbench HTML. Quit IDE sepenuhnya lalu buka kembali. Untuk Antigravity atau VS Code: tutup semua window, pastikan proses tidak ada di Task Manager, baru relaunch.

---

## Membaca Output Sync

Setelah sync dijalankan, output akan muncul di terminal. Berikut cara membacanya:

```
Generated outputs: customAgentFont.css=True, fixAgentFont.js=True
```
`True` berarti file di-regenerate karena ada perubahan. `False` berarti file tidak berubah (konten sama).

```
  [Settings] C:\Users\farha\AppData\Roaming\Antigravity IDE\User\settings.json => changed=True
```
Settings.json ditemukan dan diupdate.

```
  [Settings] C:\Users\farha\AppData\Roaming\Cursor\User\settings.json => changed=False
```
Settings.json ditemukan tapi tidak ada perubahan (font sudah sama).

```
Syncing Antigravity at C:\Users\farha\AppData\Local\Programs\Antigravity IDE...
  [Antigravity] CSS=[...] HTML=True (workbench.html)
```
Workbench HTML berhasil di-patch.

```
  [Antigravity] HTML NOT FOUND
```
Install root ditemukan tapi workbench HTML tidak ada di path yang diharapkan. Ini bisa terjadi setelah update IDE yang mengubah struktur direktori internal.

```
  [Antigravity] Agent Panel (cascade-panel.html) patched successfully
```
Panel webview Antigravity berhasil di-patch.

```
  [Antigravity] Agent Panel (cascade-panel.html) not found or skipped
```
File `cascade-panel.html` tidak ditemukan. Font untuk agent panel tidak akan aktif.

```
  [Codex Webview] No openai.chatgpt-* extension found
  [Claude Webview] No anthropic.claude-code-* extension found
```
Extension tidak ter-install. Bukan error — hanya skip.

---

## Verifikasi Setelah Sync

Setelah restart IDE, lakukan verifikasi manual:

**Cek settings.json langsung:**

```powershell
# Antigravity
Get-Content "$HOME\AppData\Roaming\Antigravity IDE\User\settings.json" | ConvertFrom-Json | Select-Object "editor.fontFamily", "vscode_custom_css.imports"

# VS Code
Get-Content "$HOME\AppData\Roaming\Code\User\settings.json" | ConvertFrom-Json | Select-Object "editor.fontFamily", "vscode_custom_css.imports"
```

Output yang benar akan menampilkan font stack Ghost Text dan path ke `customAgentFont.css`.

**Cek apakah workbench.html sudah ter-patch:**

```powershell
# Antigravity — cari marker IDE-FONT-KIT
Select-String -Path "$env:LOCALAPPDATA\Programs\Antigravity IDE\resources\app\out\vs\code\electron-sandbox\workbench\workbench.html" -Pattern "IDE-FONT-KIT-START"
```

Jika ada hasil, workbench sudah ter-patch.

**Cek generated CSS berisi font yang benar:**

```powershell
Select-String -Path "$HOME\.ide-font-kit\out\customAgentFont.css" -Pattern "Ghost Text"
```

---

## Troubleshooting

### Font ter-apply di editor tapi tidak di panel agent atau webview

Workbench adapter dan webview adapter adalah dua pipeline terpisah. Cek apakah `cascade-panel.html` ter-patch:

```powershell
Select-String -Path "$env:LOCALAPPDATA\Programs\Antigravity IDE\resources\app\extensions\antigravity\cascade-panel.html" -Pattern "IDE-FONT-KIT-ANTIGRAVITY-START"
```

Jika tidak ada hasil, jalankan sync ulang lalu restart IDE penuh (bukan Reload Window).

### Sync menampilkan `HTML NOT FOUND` untuk Antigravity atau VS Code

IDE mungkin ter-install di path yang berbeda, atau struktur direktori berubah setelah update. Cari workbench.html secara manual:

```powershell
# Cari workbench.html di seluruh direktori Antigravity
Get-ChildItem -Path "$env:LOCALAPPDATA\Programs\Antigravity IDE" -Recurse -Filter "workbench.html" -ErrorAction SilentlyContinue | Select-Object FullName
```

Jika ditemukan di path yang berbeda, update bagian `Find-WorkbenchHtml` di dalam `sync-font-kit.ps1` untuk menambahkan path baru ke array `$paths`.

### Font berubah di settings tapi tidak ada efek visual

Kemungkinan penyebab:

1. Nama font di `font-config.json` tidak cocok persis dengan nama family yang terdaftar di Windows. Verifikasi:

```powershell
[System.Reflection.Assembly]::LoadWithPartialName("System.Drawing") | Out-Null
[System.Drawing.FontFamily]::Families | Where-Object { $_.Name -match "NamaFont" } | Select-Object Name
```

2. Font ter-install per-user tanpa `@font-face` di script. Tambahkan deklarasi `@font-face` seperti dijelaskan di bagian Workflow Standar langkah 3.

3. IDE belum di-restart penuh. Pastikan proses IDE tidak ada di Task Manager sebelum relaunch.

### Extension update menghapus patch webview

Setiap kali extension Codex atau Claude Code di-update, direktori extension berubah dan patch hilang. Solusi: jalankan sync ulang setelah setiap update extension.

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1"
```

### Error `Invalid JSON` pada settings.json

Settings.json corrupt atau mengandung komentar (`//`) yang tidak valid di JSON standar. Buka file, perbaiki format, lalu jalankan sync ulang. Backup otomatis tersedia di `settings.json.bak-font-kit`.

---

## Rollback

Sync script membuat backup otomatis setiap kali memodifikasi file dengan suffix `.bak-font-kit`. Untuk rollback:

**Rollback settings.json:**

```powershell
# Antigravity
Copy-Item "$HOME\AppData\Roaming\Antigravity IDE\User\settings.json.bak-font-kit" `
          "$HOME\AppData\Roaming\Antigravity IDE\User\settings.json" -Force

# VS Code
Copy-Item "$HOME\AppData\Roaming\Code\User\settings.json.bak-font-kit" `
          "$HOME\AppData\Roaming\Code\User\settings.json" -Force
```

**Rollback workbench.html:**

```powershell
$wbPath = "$env:LOCALAPPDATA\Programs\Antigravity IDE\resources\app\out\vs\code\electron-sandbox\workbench\workbench.html"
Copy-Item "$wbPath.bak-font-kit" $wbPath -Force
```

Setelah rollback, restart IDE penuh.

---

## Catatan Tambahan

- Jangan simpan atau edit file di `out\` secara manual. File tersebut di-overwrite setiap sync.
- Jangan pindahkan direktori `.ide-font-kit` ke dalam project. Sistem ini dirancang untuk berjalan dari home directory.
- Setiap update IDE (VS Code, Antigravity) berpotensi menghapus patch di `workbench.html`. Jalankan sync ulang setelah setiap update IDE.
- Untuk agent workflow, lihat `docs\AGENTS.md` dan `docs\font-kit-language.md`.