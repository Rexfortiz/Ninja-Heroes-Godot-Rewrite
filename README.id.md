# Ninja Heroes: New Era — Godot 4.8 Offline Rewrite

[![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Platform](https://img.shields.io/badge/Platform-Android%20(arm64--v8a)%20%7C%20Desktop-3DDC84?logo=android&logoColor=white)](#download-apk-releases)
[![Mode](https://img.shields.io/badge/Mode-100%25%20Offline-orange)](#fitur)
[![Latest Release](https://img.shields.io/github/v/release/Rexfortiz/Ninja-Heroes-Godot-Rewrite?label=APK%20Release)](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest)

Versi rebuild **Godot 4.8 (GDScript)** single-player **100% offline** untuk preservasi **Ninja Heroes: New Era (`v2.6.4`)** di Android dan Desktop. Tanpa server backend dan tanpa izin internet.

**Bahasa:** [English](README.md) | Bahasa Indonesia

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
| `README.md` | Dokumentasi versi bahasa Inggris |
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
