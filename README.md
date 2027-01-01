# Ninja Heroes: New Era — Godot 4.8 Offline Rewrite

[![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Desktop-3DDC84?logo=android&logoColor=white)](#download-apk-releases)
[![Mode](https://img.shields.io/badge/Mode-100%25%20Offline-orange)](#fitur)
[![Latest Release](https://img.shields.io/github/v/release/Rexfortiz/Ninja-Heroes-Godot-Rewrite?label=APK%20Release)](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest)

> **English documentation & installation instructions are available below** → [Jump to English Version](#english-version)

Versi rebuild **Godot 4.8 (GDScript)** single-player **100% offline** untuk preservasi **Ninja Heroes: New Era (`v2.6.4`)** di Android dan Desktop. Tanpa server backend dan tanpa izin internet.

---

## Download APK (Releases)

- **APK Rilis Terbaru:** [Download dari Releases (latest)](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest)
- **Semua Rilis:** [Lihat semua releases](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases)

| Properti | Nilai |
|---|---|
| Nama Paket | `com.ninjaheroes.offline` |
| Versi | `v2.6.4-offline` |
| Arsitektur | `arm64-v8a` |
| Minimum Android | Android 7.0+ (`minSdkVersion 24`, `targetSdkVersion 36`) |
| Ukuran APK | ~248 MB |
| Izin Internet | Tidak ada (`100% offline`) |

### Cara Instal di Android
1. Download `NinjaHeroesOffline.apk` dari halaman [Latest Release](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest).
2. Aktifkan **Izinkan dari sumber tidak dikenal (Install from unknown sources)** saat diminta.
3. Instal lalu buka **Ninja Heroes Offline**.
4. Pilih salah satu dari 4 slot server save lokal (atau impor save data lama lewat fitur save tools di layar login).

### Cara Instal di iOS / iPhone (`.ipa` Sideload)
Build **`.ipa` unsigned** otomatis dibuat lewat GitHub Actions (`macos-latest` — lihat [`.github/workflows/build-ios.yml`](.github/workflows/build-ios.yml)) dan dilampirkan pada halaman [Releases](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases) (`iOS 14.0+`, `arm64`).

> **Catatan:** Karena tidak lewat App Store, pengguna Apple ID gratis perlu **refresh aplikasi setiap 7 hari** (kecuali memakai **SideStore** yang bisa auto-refresh di HP, **TrollStore**, atau akun Apple Developer berbayar).

#### Opsi A — Sideloadly (Windows / Mac, paling mudah)
1. Download file `NinjaHeroesOffline-*-unsigned.ipa` dari [Latest Release](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest).
2. Instal & buka **Sideloadly** di PC/Mac, lalu sambungkan iPhone dengan kabel USB *(di Windows pastikan iTunes & iCloud dari situs resmi Apple, bukan Microsoft Store, sudah terinstal)*.
3. Seret file `.ipa` ke Sideloadly, masukkan **Apple ID** kamu (aman untuk signing lokal; bisa juga pakai Apple ID cadangan), lalu klik **Start**.
4. Setelah selesai terinstal di iPhone:
   - Buka **Settings → General → VPN & Device Management**, pilih email Apple ID kamu, lalu ketuk **Trust**.
   - **Khusus iOS 16+:** buka **Settings → Privacy & Security → Developer Mode**, aktifkan lalu restart iPhone saat diminta.
5. Buka **Ninja Heroes Offline** dan pilih salah satu slot save lokal. *(Aktifkan opsi Wi-Fi refresh di Sideloadly agar otomatis diperpanjang setiap 7 hari saat satu jaringan.)*

#### Opsi B — AltStore / SideStore
1. Download file `NinjaHeroesOffline-*-unsigned.ipa` langsung di Safari iPhone.
2. Buka aplikasi **AltStore** atau **SideStore** → tab **My Apps** → ketuk ikon **`+`** di pojok kiri atas.
3. Pilih file `.ipa` yang baru diunduh dan tunggu proses instalasi selesai.
4. *(Keunggulan **SideStore**: bisa refresh sertifikat 7 hari langsung di iPhone via Wi-Fi tanpa perlu menyalakan PC.)*

#### Opsi C — TrollStore (Khusus iOS yang mendukung)
1. Download file `NinjaHeroesOffline-*-unsigned.ipa` di iPhone.
2. Bagikan/buka file `.ipa` dengan **TrollStore** → **Install** *(permanen, tanpa batas refresh 7 hari)*.

#### Backup & Pindahkan Save Data di iPhone
Buka aplikasi **Files → On My iPhone → Ninja Heroes Offline** — seluruh file save lokal tersimpan di folder `saves/` (`slot_1.json` sampai `slot_4.json`) dan bisa langsung di-backup atau dipindahkan antar perangkat.

---

## Gambaran Umum

Proyek ini membangun ulang client **Ninja Heroes: New Era (`v2.6.4`)** langsung di **Godot 4.8**, memuat layout, tabel data, animasi skeletal, VFX, dan audio asli secara lokal:

- Mem-parse layout Cocos2d-x `.ccbi` asli melalui `CCBLoader` dan `CCBAnimator`.
- Memutar animasi chibi skeletal `ExportJson` (`ChibiArmature`) dan efek skill VFX (`EffectArmature`).
- Memakai tabel data JSON hasil ekstraksi (`Role`, `Skill`, `Item`, `Material`, `Accessory`, `Adventure`, `Beast`, `Costume`, `Vip`, dll.).
- Berjalan penuh secara offline dengan penyimpanan JSON lokal tanpa koneksi ke server luar.

---

## Fitur

### Arsitektur Offline & Sistem Save
- **4 Slot Server Save Lokal Terpisah** — mainkan save baru di server berbeda atau simpan progres terpisah.
- **Import / Translate Save Bawaan** — konversi save data dari APK Ninja Heroes asli menjadi slot save offline terpisah.
- **Tanpa Izin Internet** — 100% offline di Android maupun Desktop.

### Visual Asli, Battle Engine & Audio
- **UI & Desa 1:1** — desa Konoha parallax yang bisa digeser, chibi berjalan, NPC pembawa silver, panen silver bangunan, dan menu Upgrade/Enter.
- **Animasi Battle Skeletal Penuh** — gerakan maju saat basic attack, animasi skill, screen shake/dimming, substitution, counter, dan VFX armature lengkap.
- **Audio & Musik Looping Lengkap** — routing BGM asli per halaman (`homeSound0`, `start01`, `gameSound`, `specialmusic`, `casual`, `cute`, `invadeadventure`, `monsterinvade`) dengan auto-loop, SFX pool 8 channel (tidak saling memotong), lookup case-insensitive aman di Android, dan tombol mute tersimpan.
- **Layar Loading Asli** — animasi Naruto berlari di atas bola dunia disertai suara drum.

### Mode Game & Konten
- **Story Mode (Normal & Hard)** — Chapter 1–14 lengkap dengan hadiah stage dan fitur auto/sweep.
- **Unlimited Ninja Trial & God Shinobi Tower** — scaling tak terbatas melewati lantai 150 dengan Fast Battle dan animasi naik tangga.
- **Tailed Beast Invasion Selalu Aktif** — pemilih beast manual (tanpa mengubah latar desa menjadi Obito) dan hadiah kontribusi dikirim ke Mailbox.
- **PvP & Tantangan** — Arena, Battleground 3 ronde (lawan bot), Shadow Hall, Kage Ninja Hall, dan Great Ninja War.
- **Bangunan & Progresi** — Ninja Hut & Special Claw (termasuk 10x / Guarantee UR Picker), Ninjutsu School (scroll sesuai tier), mesin slot Summon School, Ramen, Hot Spring, minigame Dig, Beast Altar, Forge (Enhance, Disassemble, Refine, Reinforce, Reforge), Laboratory / Soul Fusion, Costume Shop & Preview, Deploy & Combo Skill, VIP & Level Package, Daily/Hot Event, Quest, dan Mailbox.
- **Free Gold Shop (Free Top-Up)** — klaim paket Gold gratis tanpa batas serta buka level VIP & hadiah mailbox VIP secara offline tanpa transaksi uang asli.

### Peningkatan Quality-of-Life (QoL)
- **Inventory Sorting** — sortir equipment 4 mode (Grade, Level, Part, Name) langsung di dalam Inventory/Warehouse.
- **Ninja Sorting** — pengurutan daftar ninja di menu Ninja dan daftar pemilihan ninja.
- **Save Scroll Value Saat Menu Ditutup** — posisi scroll tersimpan saat popup/menu ditutup lalu dibuka kembali (Choose Ninja, Soul Fusion Lab, Gold/VIP Shop, dll.), dilengkapi smooth touch-scroll di Android.
- **Toko & Stamina Diperluas** — paket material jumlah besar (`x50`, `x100`, `x1000` termasuk bahan kotak SSS/UR dan God Refining Stone) dengan diskon kuantitas, serta isi ulang `500 stamina` tanpa batas.
- **Aksi Weapon & Inventory Lengkap** — tombol langsung `Equip`, `Enhance`, dan `Sell` dari inventory, overflow hadiah ke mailbox, serta popup hadiah yang bisa di-scroll.

---

## Mekanik Gacha & Cara Mengubah Rate Gacha

**Ninja Hut (`bid = 1`)**, **Special Claw (`bid = 17`)**, dan **Ninjutsu School (`bid = 2`)** memakai tabel probabilitas berbasis tier yang mengikuti distribusi high-tier asli `Catchninja.json` (`SS 9,00%`, `SSS 2,00%`, `UR 0,60%` maks), dengan **semua 220 ninja D–UR** aktif di pool (`gacha = 1`).

- **UR Rate Progresif per Level Bangunan:** Di **Lv.1**, peluang UR mulai dari **0,06%** dan naik bertahap **+0,06% setiap naik level** sampai penuh **0,60%** di **Lv.10** secara terpisah untuk Ninja Hut, Special Claw, dan Ninjutsu School. Selisih bobot `(60 - ur_w)` otomatis ditambahkan ke tier terbawah di pool tersebut agar total bobot selalu tepat `10.000` (`100,00%`). Rate aktif ditampilkan langsung di halaman Upgrade bangunan.
- **Jaminan & Pity:** 10-combo Ninja Hut menjamin minimal 1 ninja **Class A+**; **pity 50 pull** selalu memberi ninja **UR** tanpa terpengaruh level bangunan; Special Claw `50x` memberi 5 jaminan UR + 45 pull memakai tabel Special Claw.
- **Sistem Terpisah (Tidak Berubah):** **Summon School** (`roll_summon_skill`) memakai logika tersendiri, dan **Scroll Train** (`roll_scroll_skill`) selalu **100%** sesuai grade scroll.

### Tabel Drop Rate Default (Skala `10.000 = 100,00%`, Bangunan Lv.10)

| Mode | D (`1`) | C (`2`) | B (`3`) | A (`4`) | S (`5`) | SS (`6`) | SSS (`7`) | UR (`8`) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Basic** (Ninja Hut & Ninjutsu School) | 45,00% (`4500`) | 35,00% (`3500`) | 15,00% (`1500`) | 4,00% (`400`) | 1,00% (`100`) | — | — | — |
| **Advanced** (Ninja Hut & Ninjutsu School) | — | — | 40,00% (`4000`) | 32,00% (`3200`) | 16,40% (`1640`) | **9,00%** (`900`) | **2,00%** (`200`) | **0,60%** (`60`) |
| **Adv 10-Combo Jaminan A+** (slot ke-10) | — | — | — | 40,00% (`4000`) | 48,40% (`4840`) | **9,00%** (`900`) | **2,00%** (`200`) | **0,60%** (`60`) |
| **Special Claw** (`Catchninja.json` asli) | — | — | — | — | **88,40%** (`8840`) | **9,00%** (`900`) | **2,00%** (`200`) | **0,60%** (`60`) |

**Progresi Peluang UR (`Lv.1` → `Lv.10`):**
`Lv.1: 0,06%` · `Lv.2: 0,12%` · `Lv.3: 0,18%` · `Lv.4: 0,24%` · `Lv.5: 0,30%` · `Lv.6: 0,36%` · `Lv.7: 0,42%` · `Lv.8: 0,48%` · `Lv.9: 0,54%` · `Lv.10: 0,60%`

### File & Konstanta yang Diubah untuk Otak-Atik Rate Gacha

| File | Konstanta / Fungsi | Fungsi |
|---|---|---|
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_BASIC` | Bobot tier Basic Capture (Ninja Hut) & Basic Train (Ninjutsu School) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_ADV` | Bobot tier Advanced Capture / 10-combo (Ninja Hut) & Advanced Train (Ninjutsu School) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_ADV_GUARANTEE_A` | Bobot cadangan slot ke-10 jaminan A+ pada 10-combo Ninja Hut |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_SPECIAL` | Bobot tier Special Claw (`1x`, `10x`, dan 45 roll non-jaminan pada `50x`) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_UR_WEIGHT_BY_LV` | Array 10 bobot UR untuk bangunan Lv.1–Lv.10 (`[6, 12, ..., 60]`) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `get_scaled_gacha_rates()`, `raffle()`, `roll_ninjutsu_skill()` | Logika scaling & roll utama (termasuk pity `kind == 50` dan 50x `kind == 5`) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `roll_summon_skill()` | Rate Summon School (terpisah dari scaling Ninja Hut) |
| [`data/tables/Role.json`](data/tables/Role.json) | `"gacha"`, `"quality"` | Aktifkan (`1`) atau keluarkan (`0`) ninja dari gacha; ubah rarity (`1=D`..`8=UR`) |
| [`data/tables/Skill.json`](data/tables/Skill.json) | `"type"`, `"quality"` | Kategori skill (`0` = Ninjutsu, `1` = Summon) dan tier (`1=D`..`8=UR`) |
| [`scripts/ui/pages/PagesMisc.gd`](scripts/ui/pages/PagesMisc.gd) | `open_upgrade()` | Menampilkan teks `UR Rate: X.XX% -> Y.YY% (Lv.10: 0.60%)` untuk bangunan `1`, `2`, `17` |

**Contoh Cepat — Set UR Rate Datar 5,00% di Semua Level** (di `scripts/autoload/SaveManager.gd`):
```gdscript
const GACHA_RATES_ADV := {3: 3800, 4: 3000, 5: 1600, 6: 900, 7: 200, 8: 500}
const GACHA_RATES_SPECIAL := {5: 8400, 6: 900, 7: 200, 8: 500}
const GACHA_UR_WEIGHT_BY_LV := [500, 500, 500, 500, 500, 500, 500, 500, 500, 500]
```
*(Pastikan jumlah tiap dictionary tetap `10000`, dan sesuaikan teks `(Lv.10: 0.60%%)` di `scripts/ui/pages/PagesMisc.gd` jika kamu mengubah batas maksimal UR Lv.10.)*

Contoh tambahan dan tabel lengkap juga tersedia di [`docs/GACHA_MODDING.md`](docs/GACHA_MODDING.md).

---

## Struktur Proyek

| Path | Deskripsi |
|---|---|
| `project.godot` | Konfigurasi proyek Godot 4.8 |
| `export_presets.cfg.example` | Template export preset Android (tanpa path keystore lokal) |
| `scenes/` | Scene utama (login, desa, dll.) |
| `scripts/autoload/` | `GameData.gd`, `SaveManager.gd`, `CombatEngine.gd` |
| `scripts/ui/` | UI inti (`Main`, `Village`, `HomeWorld`, `Hud`, `Pages`, `BattleScene`, `CCBLoader`, `ChibiArmature`, `EffectArmature`, `DragScroll`) |
| `scripts/ui/pages/` | Modul halaman fitur (Adventure, Area, Bag, Build, Clan, Crane, Event, Forge, Lab, Misc, Ninja, Prompt, Social, Story, Tiro, War) |
| `data/` | Layout `.ccbi` hasil parse, tabel JSON di `tables/`, skins, atlases, dan tema UI |
| `docs/` | Dokumentasi mekanik & modding (mis. [`GACHA_MODDING.md`](docs/GACHA_MODDING.md)) |
| `assets/` | Tekstur UI, armature, sprite sheet VFX, background, font, dan audio (`mp3`) |
| `tools/` | Script bantu Python (`ccbi_parse.py`, `pack_battle_assets.py`, `fix_apk_manifest.py`) |

---

## Build dari Source

### Desktop (Godot 4.8)
1. Instal **Godot 4.8**.
2. Buka `project.godot` di Godot Editor.
3. Tekan **Play** (`F5`).

### Pipeline Build APK Android
1. Salin `export_presets.cfg.example` menjadi `export_presets.cfg` lalu isi path & kredensial keystore Android kamu.
2. Export APK mentah dari Godot 4.8:
   ```powershell
   Godot_v4.8-stable_win64_console.exe --headless --path . --export-release "Android" "build/NinjaHeroesOffline_raw.apk"
   ```
3. Patch manifest & pulihkan `themed_icon.xml` dari template release Godot 4.8:
   ```powershell
   python tools/fix_apk_manifest.py --in build/NinjaHeroesOffline_raw.apk --out build/NinjaHeroesOffline_patched.apk --template "$env:APPDATA\Godot\export_templates\4.8.stable\android_release.apk"
   ```
4. Align untuk page size 16 KB lalu sign (`v1`, `v2`, `v3`; matikan `v4` agar tidak membuat `.idsig`):
   ```powershell
   zipalign.exe -f -P 16 4 build/NinjaHeroesOffline_patched.apk build/NinjaHeroesOffline_aligned.apk
   apksigner.bat sign --ks <your-keystore> --ks-key-alias <alias> --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false --out build/NinjaHeroesOffline.apk build/NinjaHeroesOffline_aligned.apk
   ```

---

## Disclaimer

Proyek ini dibuat secara **non-komersial untuk keperluan edukasi dan preservasi offline**. Seluruh aset game asli, karakter, audio, dan merek dagang merupakan milik pemegang hak cipta masing-masing. Tidak ada monetisasi, iklan, ataupun layanan online di dalamnya.

---

<a id="english-version"></a>
## English Version

[↑ Kembali ke Bahasa Indonesia](#ninja-heroes-new-era--godot-48-offline-rewrite)

A native **Godot 4.8 (GDScript)** offline single-player preservation rewrite of **Ninja Heroes: New Era (`v2.6.4`)** for Android and Desktop. Zero backend server and zero internet permissions required.

### Download APK (Releases)

- **Latest Release APK:** [Download from Releases (latest)](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest)
- **All Releases:** [View all releases](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases)

| Property | Value |
|---|---|
| Package Name | `com.ninjaheroes.offline` |
| Version | `v2.6.4-offline` |
| Architecture | `arm64-v8a` |
| Minimum Android | Android 7.0+ (`minSdkVersion 24`, `targetSdkVersion 36`) |
| APK Size | ~248 MB |
| Internet Permission | None (`100% offline`) |

#### Android Installation
1. Download `NinjaHeroesOffline.apk` from the [Latest Release](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest).
2. Enable **Install from unknown sources** for your file manager or browser when prompted.
3. Install and launch **Ninja Heroes Offline**.
4. Choose one of the 4 local save slots (or import an existing save via the built-in save tools on the login screen).

#### iOS / iPhone Installation (`.ipa` Sideload)
Unsigned **`.ipa`** builds are generated automatically via GitHub Actions (`macos-latest` — see [`.github/workflows/build-ios.yml`](.github/workflows/build-ios.yml)) and attached to [Releases](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases) (`iOS 14.0+`, `arm64`).

> **Note:** Because this app is distributed outside the App Store, free Apple IDs require **refreshing the app every 7 days** (unless you use **SideStore** for on-device refresh, **TrollStore**, or a paid Apple Developer account).

##### Option A — Sideloadly (Windows / Mac, easiest)
1. Download `NinjaHeroesOffline-*-unsigned.ipa` from the [Latest Release](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest).
2. Install & open **Sideloadly** on your PC/Mac and connect your iPhone via USB *(on Windows, install the web versions of iTunes & iCloud from Apple, not the Microsoft Store versions)*.
3. Drag the `.ipa` into Sideloadly, enter your **Apple ID** (used locally for signing; a burner Apple ID also works), and click **Start**.
4. Once installed on your iPhone:
   - Go to **Settings → General → VPN & Device Management**, tap your Apple ID email, and tap **Trust**.
   - **iOS 16+ only:** go to **Settings → Privacy & Security → Developer Mode**, turn it on, and restart your iPhone when prompted.
5. Launch **Ninja Heroes Offline** and select a local save slot. *(You can enable Sideloadly Wi-Fi auto-refresh to renew automatically every 7 days on the same network.)*

##### Option B — AltStore / SideStore
1. Download `NinjaHeroesOffline-*-unsigned.ipa` directly in Safari on your iPhone.
2. Open **AltStore** or **SideStore** → **My Apps** → tap **`+`** in the top-left corner.
3. Select the downloaded `.ipa` and wait for installation to finish.
4. *(Tip: **SideStore** lets you refresh the 7-day certificate directly on your iPhone over Wi-Fi without needing a PC.)*

##### Option C — TrollStore (Supported iOS versions only)
1. Download `NinjaHeroesOffline-*-unsigned.ipa` on your iPhone.
2. Share/open the `.ipa` with **TrollStore** → **Install** *(permanent installation, no 7-day refresh required)*.

##### Backing Up Save Data on iPhone
Open the **Files** app → **On My iPhone** → **Ninja Heroes Offline** — your local save slots live in `saves/` (`slot_1.json`–`slot_4.json`) for easy backup or transfer.

### Overview

This project rebuilds the classic **Ninja Heroes: New Era (`v2.6.4`)** client directly in **Godot 4.8**, loading the original packed game layouts, tables, skeletal armatures, VFX, and audio locally:

- Parses original Cocos2d-x `.ccbi` layouts directly via `CCBLoader` and `CCBAnimator`.
- Plays original `ExportJson` skeletal chibi character animations (`ChibiArmature`) and skill VFX armatures (`EffectArmature`).
- Uses extracted JSON data tables (`Role`, `Skill`, `Item`, `Material`, `Accessory`, `Adventure`, `Beast`, `Costume`, `Vip`, etc.).
- Runs completely offline with local JSON persistence and zero external server calls.

### Features

#### Offline Architecture & Save System
- **4 Independent Local Server Save Slots** — play multiple fresh saves or keep separate progression slots.
- **Built-in Save Importer / Translator** — convert save data from the original Ninja Heroes APK into a standalone offline slot.
- **No Internet Permissions** — runs completely offline on both Android and Desktop.

#### Authentic Visuals, Battle Engine & Audio
- **1:1 Original UI & Village** — draggable Konoha parallax village with wandering chibis, silver-carrier NPCs, building silver collection, and Upgrade/Enter menus.
- **Full Skeletal Battle Animations** — basic attack dashes, skill triggers, screen shakes/dimming, substitution, counters, and full VFX armatures.
- **Complete Looping Audio** — authentic page-to-BGM routing (`homeSound0`, `start01`, `gameSound`, `specialmusic`, `casual`, `cute`, `invadeadventure`, `monsterinvade`) with seamless looping, an 8-channel SFX pool (no audio cutoffs), case-insensitive Android-safe lookup, and persistent mute settings.
- **Original Loading Screen** — running ninja on the spinning globe with drum audio.

#### Game Modes & Content
- **Story Mode (Normal & Hard)** — Chapters 1–14 with stage rewards and sweep/auto options.
- **Unlimited Ninja Trial & God Shinobi Tower** — incremental infinite scaling past floor 150 with working Fast Battle and animated floor climb.
- **Always-Active Tailed Beast Invasion** — manual beast selector (no forced Obito village theme) and contribution rewards sent via Mailbox.
- **PvP & Challenges** — Arena, 3-Round Battleground (with bot opponents), Shadow Hall, Kage Ninja Hall, and Great Ninja War.
- **Buildings & Progression** — Ninja Hut & Special Claw (with 10x / Guarantee UR Picker), Ninjutsu School (tier-matched scrolls), Summon School slot machine, Ramen, Hot Spring, Dig minigame, Beast Altar, Forge (Enhance, Disassemble, Refine, Reinforce, Reforge), Laboratory / Soul Fusion, Costume Shop & Preview, Deploy & Combo Skills, VIP & Level Packages, Daily/Hot Events, Quests, and Mailbox.
- **Free Gold Shop (Free Top-Up)** — claim unlimited free Gold packs and unlock VIP levels & VIP mailbox rewards completely offline with zero microtransactions.

#### Quality-of-Life Improvements
- **Inventory Sorting** — 4-mode equipment sorting (Grade, Level, Part, Name) directly inside the Inventory/Warehouse.
- **Ninja Sorting** — organized ninja roster sorting across Ninja & selection lists.
- **Saved Scroll Position Across Closed States** — closing and reopening popups or menus (Choose Ninja, Soul Fusion Lab, Gold/VIP Shop, etc.) remembers and resumes your exact previous scroll position instead of resetting to the top, paired with smooth Android touch scrolling.
- **Expanded Store & Stamina** — bulk material packs (`x50`, `x100`, `x1000` including SSS/UR gear box materials and God Refining Stone) with quantity discounts, plus unlimited `500 stamina` refills.
- **Full Inventory & Weapon Actions** — direct `Equip`, `Enhance`, and `Sell` actions from inventory, overflow-to-mailbox handling, and scrollable reward popups.

### Gacha Mechanics & How to Customize Rates

**Ninja Hut (`bid = 1`)**, **Special Claw (`bid = 17`)**, and **Ninjutsu School (`bid = 2`)** use weighted tier probabilities derived from the original APK's `Catchninja.json` high-tier distribution (`SS 9.00%`, `SSS 2.00%`, `UR 0.60%` max), with **all 220 D–UR ninjas** enabled (`gacha = 1`).

- **Progressive Building-Level UR Scaling:** At **Lv.1**, the UR chance starts at **0.06%** and increases linearly by **+0.06% per building upgrade** up to **0.60%** at **Lv.10** independently for Ninja Hut, Special Claw, and Ninjutsu School. Unused UR weight `(60 - ur_w)` is automatically added to the lowest tier in that pool so total weight is always `10,000` (`100.00%`). Live rates are displayed on each building's Upgrade screen.
- **Guarantees & Pity:** Ninja Hut 10-combo guarantees at least 1 **Class A+** ninja; **50-pull Guarantee UR pity** always grants a UR regardless of building level; Special Claw `50x` grants 5 guaranteed URs plus 45 scaled rolls.
- **Unchanged Systems:** **Summon School** (`roll_summon_skill`) uses its own separate logic, and **Scroll Train** (`roll_scroll_skill`) always gives a **100%** match for the scroll's exact grade.

#### Default Drop Rate Tables (Scale: `10,000 = 100.00%`, Building Lv.10)

| Mode | D (`1`) | C (`2`) | B (`3`) | A (`4`) | S (`5`) | SS (`6`) | SSS (`7`) | UR (`8`) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Basic** (Ninja Hut & Ninjutsu School) | 45.00% (`4500`) | 35.00% (`3500`) | 15.00% (`1500`) | 4.00% (`400`) | 1.00% (`100`) | — | — | — |
| **Advanced** (Ninja Hut & Ninjutsu School) | — | — | 40.00% (`4000`) | 32.00% (`3200`) | 16.40% (`1640`) | **9.00%** (`900`) | **2.00%** (`200`) | **0.60%** (`60`) |
| **Adv 10-Combo Guarantee A+** (slot 10 fallback) | — | — | — | 40.00% (`4000`) | 48.40% (`4840`) | **9.00%** (`900`) | **2.00%** (`200`) | **0.60%** (`60`) |
| **Special Claw** (`Catchninja.json` exact) | — | — | — | — | **88.40%** (`8840`) | **9.00%** (`900`) | **2.00%** (`200`) | **0.60%** (`60`) |

**Progressive UR Chance (`Lv.1` → `Lv.10`):**
`Lv.1: 0.06%` · `Lv.2: 0.12%` · `Lv.3: 0.18%` · `Lv.4: 0.24%` · `Lv.5: 0.30%` · `Lv.6: 0.36%` · `Lv.7: 0.42%` · `Lv.8: 0.48%` · `Lv.9: 0.54%` · `Lv.10: 0.60%`

#### Files & Constants to Edit for Rate Modding

| File | Symbol / Field | What It Controls |
|---|---|---|
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_BASIC` | Basic Capture (Ninja Hut) & Basic Train (Ninjutsu School) weights |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_ADV` | Advanced Capture / 10-combo (Ninja Hut) & Advanced Train (Ninjutsu School) weights |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_ADV_GUARANTEE_A` | Fallback weights for the guaranteed A+ slot in Ninja Hut 10-combo |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_RATES_SPECIAL` | Special Claw Crane (`1x`, `10x`, and 45 non-guaranteed rolls of `50x`) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `GACHA_UR_WEIGHT_BY_LV` | Array of 10 UR weights for Building Lv.1–Lv.10 (`[6, 12, ..., 60]`) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `get_scaled_gacha_rates()`, `raffle()`, `roll_ninjutsu_skill()` | Core scaling & roll logic (including `kind == 50` pity and `kind == 5` 50x pull) |
| [`scripts/autoload/SaveManager.gd`](scripts/autoload/SaveManager.gd) | `roll_summon_skill()` | Separate Summon School rates (untouched by Ninja Hut scaling) |
| [`data/tables/Role.json`](data/tables/Role.json) | `"gacha"`, `"quality"` | Enable (`1`) or exclude (`0`) any ninja from gacha; set rarity (`1=D`..`8=UR`) |
| [`data/tables/Skill.json`](data/tables/Skill.json) | `"type"`, `"quality"` | Skill category (`0` = Ninjutsu, `1` = Summon) and rarity (`1=D`..`8=UR`) |
| [`scripts/ui/pages/PagesMisc.gd`](scripts/ui/pages/PagesMisc.gd) | `open_upgrade()` | Displays `UR Rate: X.XX% -> Y.YY% (Lv.10: 0.60%)` for buildings `1`, `2`, `17` |

**Quick Example — Flat 5.00% UR at all building levels** (in `scripts/autoload/SaveManager.gd`):
```gdscript
const GACHA_RATES_ADV := {3: 3800, 4: 3000, 5: 1600, 6: 900, 7: 200, 8: 500}
const GACHA_RATES_SPECIAL := {5: 8400, 6: 900, 7: 200, 8: 500}
const GACHA_UR_WEIGHT_BY_LV := [500, 500, 500, 500, 500, 500, 500, 500, 500, 500]
```
*(Keep each dictionary summing to `10000` and update the `(Lv.10: 0.60%%)` display string in `scripts/ui/pages/PagesMisc.gd` if you change the cap.)*

More examples and full tables are also available in [`docs/GACHA_MODDING.md`](docs/GACHA_MODDING.md).

### Project Structure

| Path | Description |
|---|---|
| `project.godot` | Godot 4.8 project configuration |
| `export_presets.cfg.example` | Sanitized Android export preset template |
| `scenes/` | Main login, village, and core Godot scenes |
| `scripts/autoload/` | `GameData.gd`, `SaveManager.gd`, `CombatEngine.gd` |
| `scripts/ui/` | Core UI (`Main`, `Village`, `HomeWorld`, `Hud`, `Pages`, `BattleScene`, `CCBLoader`, `ChibiArmature`, `EffectArmature`, `DragScroll`) |
| `scripts/ui/pages/` | Modular game feature pages (Adventure, Area, Bag, Build, Clan, Crane, Event, Forge, Lab, Misc, Ninja, Prompt, Social, Story, Tiro, War) |
| `data/` | Parsed `.ccbi` layouts, `tables/` JSON data, skins, atlases, and UI theme |
| `docs/` | Modding & mechanics documentation (e.g., [`GACHA_MODDING.md`](docs/GACHA_MODDING.md)) |
| `assets/` | UI textures, armatures, VFX sheets, backgrounds, fonts, and audio (`mp3`) |
| `tools/` | Python helpers (`ccbi_parse.py`, `pack_battle_assets.py`, `fix_apk_manifest.py`) |

### Building from Source

#### Desktop (Godot 4.8)
1. Install **Godot 4.8**.
2. Open `project.godot` in the Godot Editor.
3. Press **Play** (`F5`).

#### Android APK Release Pipeline
1. Copy `export_presets.cfg.example` to `export_presets.cfg` and configure your Android keystore paths & credentials.
2. Export the raw release APK from Godot 4.8:
   ```powershell
   Godot_v4.8-stable_win64_console.exe --headless --path . --export-release "Android" "build/NinjaHeroesOffline_raw.apk"
   ```
3. Patch the manifest & restore `themed_icon.xml` from your Godot 4.8 Android release template:
   ```powershell
   python tools/fix_apk_manifest.py --in build/NinjaHeroesOffline_raw.apk --out build/NinjaHeroesOffline_patched.apk --template "$env:APPDATA\Godot\export_templates\4.8.stable\android_release.apk"
   ```
4. Align for 16 KB page sizes and sign (`v1`, `v2`, `v3`; disable `v4` to avoid generating `.idsig`):
   ```powershell
   zipalign.exe -f -P 16 4 build/NinjaHeroesOffline_patched.apk build/NinjaHeroesOffline_aligned.apk
   apksigner.bat sign --ks <your-keystore> --ks-key-alias <alias> --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false --out build/NinjaHeroesOffline.apk build/NinjaHeroesOffline_aligned.apk
   ```

### Disclaimer

This is a **non-commercial, fan-made offline preservation and educational project**. All original game assets, characters, audio, and trademarks belong to their respective copyright holders. No monetization, ads, or online services are included.
