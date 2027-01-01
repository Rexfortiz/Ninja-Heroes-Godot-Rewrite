# Linux (native x86_64)

The game runs natively on Linux as a Godot 4.8 export — no Wine, no Android
emulator. This document covers building it, packaging it, and the
Linux-specific behaviour that was checked.

## Build from source

Requirements: Godot **4.8-stable** editor for Linux x86_64 plus the matching
**export templates** (at least `linux_release.x86_64` installed under
`~/.local/share/godot/export_templates/4.8.stable/`, which is where Godot's
template manager puts them).

```bash
# 1. Export presets: the example file contains both the Android preset and
#    the Linux preset (no credentials/keystore paths in the Linux one).
cp export_presets.cfg.example export_presets.cfg

# 2. Import assets once (first import of ~4,000 textures/audio takes
#    several minutes), then export. tools/build_linux.sh does both steps:
GODOT=/path/to/Godot_v4.8-stable_linux.x86_64 tools/build_linux.sh

# …or manually:
godot --headless --path . --import
mkdir -p build/linux
godot --headless --path . --export-release "Linux" \
    "build/linux/NinjaHeroesOffline.x86_64"
```

Output: `build/linux/NinjaHeroesOffline.x86_64` (ELF x86_64, ~73 MB, the
Godot release template) plus `NinjaHeroesOffline.pck` (~238 MB, game data).
Keep both files together; the binary loads the `.pck` with the same base
name next to it.

The Linux preset (`preset.1` in `export_presets.cfg.example`) mirrors the
Android preset's resource filters and adds desktop texture formats:
`texture_format/s3tc_bptc=true`, `texture_format/etc2_astc=false`,
`vram_texture_compression/for_desktop=true`, architecture `x86_64`,
`binary_format/embed_pck=false`.

## Package

```bash
python3 tools/package_linux.py            # uses build/linux/ + dist/
python3 tools/package_linux.py --help     # options
```

Produces in `dist/` (with `SHA256SUMS`):

| File | Contents |
|---|---|
| `ninja-heroes-offline-2.6.4-linux-x86_64.tar.gz` | Portable: binary + `.pck` + icon + `.desktop` + README |
| `ninja-heroes-offline-2.6.4-1-x86_64.pkg.tar.zst` | Arch package |
| `ninja-heroes-offline_2.6.4-1_amd64.deb` | Debian/Ubuntu package |
| `ninja-heroes-offline-2.6.4-1.x86_64.rpm` | Fedora/RHEL package |

Native packages install to `/opt/ninja-heroes-offline/` with a
`/usr/bin/ninja-heroes-offline` launcher, a desktop entry and a hicolor
icon. Runtime dependencies are declared per distro family (glibc >= 2.34,
libGL/EGL, X11 client libraries, ALSA/PulseAudio, fontconfig,
libxkbcommon, libdecor, Wayland client libraries, …). The `.pkg.tar.zst`
step needs the `zstd` command.

Install / uninstall:

```bash
sudo pacman -U ninja-heroes-offline-2.6.4-1-x86_64.pkg.tar.zst   # Arch
sudo apt install ./ninja-heroes-offline_2.6.4-1_amd64.deb        # Debian/Ubuntu
sudo dnf install ./ninja-heroes-offline-2.6.4-1.x86_64.rpm      # Fedora
# remove: pacman -R / apt remove / dnf remove  ninja-heroes-offline
```

## Playing

Launch **Ninja Heroes Offline** from the menu or run
`ninja-heroes-offline`. Mouse input is fully supported (click + drag-scroll
+ wheel); touch emulation stays enabled for touchscreens. Godot runtime
flags work, e.g. `ninja-heroes-offline --fullscreen`.

Saves are per-user and survive uninstall/reinstall:

```
~/.local/share/godot/app_userdata/Ninja Heroes New Era (Offline)/
  login.cfg, account.cfg, saves/slot_1.json … slot_4.json
```

Note: `account.cfg` stores the local offline account password in plain
text (upstream behaviour, local-only account, never sent anywhere — the
game has no network code).

## Linux-specific checks

Verified on Ubuntu 24.04 (Xvfb + Mesa llvmpipe, software rendering):

- Export succeeds with no errors/warnings; binary is ELF 64-bit x86-64,
  needs only `libc`/`libm` directly (display/audio/GL libraries are
  dlopened by Godot), glibc floor 2.34.
- Login screen renders, PLAY enters the new-game intro and the opening
  dialogue/battle scene; a save slot file is created under `user://`.
- Audio lookup is case-safe on Linux: `GameData._build_sound_lower_map()`
  lists `res://assets/battle_raw/sound` inside the `.pck` (309
  `.mp3.import` entries) and resolves names case-insensitively to the exact
  file case, which `ResourceLoader` requires on a case-sensitive
  filesystem. `start01.mp3`, `homeSound0.mp3`, `drums.mp3` all load as
  `AudioStreamMP3` from the exported pack.
- No path case-duplicates exist in the repository, so nothing collides on
  ext4/btrfs.
- `window/handheld/orientation` and `emulate_mouse_from_touch` are harmless
  on desktop; stretch mode `canvas_items` keeps the 1280x640 viewport
  correct at any window size.

Not verified by the build machine: real GPU drivers, real audio devices
(the test VM has no sound card, Godot fell back to the dummy driver),
Wayland compositors, and full gameplay beyond the opening sequence.
