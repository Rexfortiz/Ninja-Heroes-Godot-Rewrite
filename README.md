# Ninja Heroes: New Era — Godot 4.8 Offline Rewrite

[![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Platform](https://img.shields.io/badge/Platform-Android%20(arm64--v8a)%20%7C%20Desktop-3DDC84?logo=android&logoColor=white)](#download-apk-releases)
[![Mode](https://img.shields.io/badge/Mode-100%25%20Offline-orange)](#features)
[![Latest Release](https://img.shields.io/github/v/release/Rexfortiz/Ninja-Heroes-Godot-Rewrite?label=APK%20Release)](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest)

A native **Godot 4.8 (GDScript)** offline single-player preservation rewrite of **Ninja Heroes: New Era (`v2.6.4`)** for Android and Desktop. Zero backend server and zero internet permissions required.

---

## Download APK (Releases)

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

### Android Installation
1. Download `NinjaHeroesOffline.apk` from the [Latest Release](https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite/releases/latest).
2. Enable **Install from unknown sources** for your file manager or browser when prompted.
3. Install and launch **Ninja Heroes Offline**.
4. Choose one of the 4 local save slots (or import an existing save via the built-in save tools on the login screen).

---

## Overview

This project rebuilds the classic **Ninja Heroes: New Era (`v2.6.4`)** client directly in **Godot 4.8**, loading the original packed game layouts, tables, skeletal armatures, VFX, and audio locally:

- Parses original Cocos2d-x `.ccbi` layouts directly via `CCBLoader` and `CCBAnimator`.
- Plays original `ExportJson` skeletal chibi character animations (`ChibiArmature`) and skill VFX armatures (`EffectArmature`).
- Uses extracted JSON data tables (`Role`, `Skill`, `Item`, `Material`, `Accessory`, `Adventure`, `Beast`, `Costume`, `Vip`, etc.).
- Runs completely offline with local JSON persistence and zero external server calls.

---

## Features

### Offline Architecture & Save System
- **4 Independent Local Server Save Slots** — play multiple fresh saves or keep separate progression slots.
- **Built-in Save Importer / Translator** — convert save data from the original Ninja Heroes APK into a standalone offline slot.
- **No Internet Permissions** — runs completely offline on both Android and Desktop.

### Authentic Visuals, Battle Engine & Audio
- **1:1 Original UI & Village** — draggable Konoha parallax village with wandering chibis, silver-carrier NPCs, building silver collection, and Upgrade/Enter menus.
- **Full Skeletal Battle Animations** — basic attack dashes, skill triggers, screen shakes/dimming, substitution, counters, and full VFX armatures.
- **Complete Looping Audio** — authentic page-to-BGM routing (`homeSound0`, `start01`, `gameSound`, `specialmusic`, `casual`, `cute`, `invadeadventure`, `monsterinvade`) with seamless looping, an 8-channel SFX pool (no audio cutoffs), case-insensitive Android-safe lookup, and persistent mute settings.
- **Original Loading Screen** — running ninja on the spinning globe with drum audio.

### Game Modes & Content
- **Story Mode (Normal & Hard)** — Chapters 1–14 with stage rewards and sweep/auto options.
- **Unlimited Ninja Trial & God Shinobi Tower** — incremental infinite scaling past floor 150 with working Fast Battle and animated floor climb.
- **Always-Active Tailed Beast Invasion** — manual beast selector (no forced Obito village theme) and contribution rewards sent via Mailbox.
- **PvP & Challenges** — Arena, 3-Round Battleground (with bot opponents), Shadow Hall, Kage Ninja Hall, and Great Ninja War.
- **Buildings & Progression** — Ninja Hut & Special Claw (with 10x / Guarantee UR Picker), Ninjutsu School (tier-matched scrolls), Summon School slot machine, Ramen, Hot Spring, Dig minigame, Beast Altar, Forge (Enhance, Disassemble, Refine, Reinforce, Reforge), Laboratory / Soul Fusion, Costume Shop & Preview, Deploy & Combo Skills, VIP & Level Packages, Daily/Hot Events, Quests, and Mailbox.
- **Free Gold Shop (Free Top-Up)** — claim unlimited free Gold packs and unlock VIP levels & VIP mailbox rewards completely offline with zero microtransactions.

### Quality-of-Life Improvements
- **Inventory Sorting** — 4-mode equipment sorting (Grade, Level, Part, Name) directly inside the Inventory/Warehouse.
- **Ninja Sorting** — organized ninja roster sorting across Ninja & selection lists.
- **Saved Scroll Position Across Closed States** — closing and reopening popups or menus (Choose Ninja, Soul Fusion Lab, Gold/VIP Shop, etc.) remembers and resumes your exact previous scroll position instead of resetting to the top, paired with smooth Android touch scrolling.
- **Expanded Store & Stamina** — bulk material packs (`x50`, `x100`, `x1000` including SSS/UR gear box materials and God Refining Stone) with quantity discounts, plus unlimited `500 stamina` refills.
- **Full Inventory & Weapon Actions** — direct `Equip`, `Enhance`, and `Sell` actions from inventory, overflow-to-mailbox handling, and scrollable reward popups.

### Gacha Mechanics & Modding
- **Authentic Tier Rates (`Catchninja.json`)** — Ninja Hut (`1`), Special Claw (`17`), and Ninjutsu School (`2`) use weighted tier probabilities (`SS 9.00%`, `SSS 2.00%`, `UR 0.60%` max), with all **220 D–UR ninjas** unlocked in the pool (`gacha = 1`).
- **Progressive Building-Level UR Scaling** — UR rate starts at **0.06%** at **Lv.1** and scales linearly (`+0.06%`/level) up to **0.60%** at **Lv.10** independently for Ninja Hut, Special Claw, and Ninjutsu School. Live UR rates are shown directly on each building's Upgrade screen.
- **Unchanged Systems** — Summon School (`roll_summon_skill`) and Scroll Train (`100%` exact scroll tier) stay separate, and 50-pull Guarantee UR pity always grants UR regardless of building level.
- **Want to tweak gacha rates?** See [`docs/GACHA_MODDING.md`](docs/GACHA_MODDING.md) for the exact tables, constants (`scripts/autoload/SaveManager.gd`), pool flags (`data/tables/Role.json`), UI text (`scripts/ui/pages/PagesMisc.gd`), and modding examples.

---

## Project Structure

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

---

## Building from Source

### Desktop (Godot 4.8)
1. Install **Godot 4.8**.
2. Open `project.godot` in the Godot Editor.
3. Press **Play** (`F5`).

### Android APK Release Pipeline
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

---

## Disclaimer

This is a **non-commercial, fan-made offline preservation and educational project**. All original game assets, characters, audio, and trademarks belong to their respective copyright holders. No monetization, ads, or online services are included.
