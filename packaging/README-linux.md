# Ninja Heroes Offline — Linux x86_64

Native Linux build (Godot 4.8, Compatibility/OpenGL renderer) of the offline
single-player Ninja Heroes: New Era v2.6.4 rewrite. No internet connection is
used or required.

## Play

- Installed package (`.pkg.tar.zst` / `.deb` / `.rpm`): launch
  **Ninja Heroes Offline** from the application menu, or run
  `ninja-heroes-offline`.
- Portable tarball: extract it, keep `NinjaHeroesOffline.x86_64` and
  `NinjaHeroesOffline.pck` in the same folder, then run
  `./NinjaHeroesOffline.x86_64`. The bundled `.desktop` file is the one used
  by the installed packages; if you copy it to
  `~/.local/share/applications/`, edit its `Exec=` line to the absolute path
  of the extracted binary first.

Useful flags (Godot runtime): `--fullscreen`, `--resolution 1920x960`,
`--windowed`. The game viewport is 1280x640 and scales with the window
(`canvas_items` stretch, aspect kept).

## Saves

Save data lives outside the install folder, in Godot's per-user directory:

```
~/.local/share/godot/app_userdata/Ninja Heroes New Era (Offline)/
  login.cfg          last server slot + mute setting
  account.cfg        local offline account (email/password, plain text)
  saves/slot_1.json … slot_4.json
```

Uninstalling the package does not delete saves. Back up that folder to keep
progress; the in-game Save Tools can also export/import a slot as JSON.

## Requirements

- x86_64, glibc >= 2.34 (Ubuntu 22.04+, Debian 12+, Fedora 35+, current Arch)
- OpenGL 3.3 / GLES 3.0 capable GPU (Mesa is fine), X11 or Wayland
- Runtime libraries are declared in the native packages (libGL/EGL, X11
  client libs, ALSA/PulseAudio, fontconfig, libxkbcommon, libdecor, …).
  For the portable tarball on a minimal system, install the equivalents:
  Debian/Ubuntu `libgl1 libegl1 libx11-6 libxcursor1 libxinerama1 libxrandr2
  libxi6 libasound2t64 libpulse0 libfontconfig1 libxkbcommon0 libdecor-0-0`,
  Arch `libglvnd libx11 libxcursor libxinerama libxrandr libxi alsa-lib
  libpulse fontconfig libxkbcommon libdecor`.

## Uninstall

- Arch: `sudo pacman -R ninja-heroes-offline`
- Debian/Ubuntu: `sudo apt remove ninja-heroes-offline`
- Fedora: `sudo dnf remove ninja-heroes-offline`
- Portable: delete the extracted folder.

## Note

Non-commercial preservation project. All original game assets, characters,
audio and trademarks belong to their respective owners. See `docs/LINUX.md`
in the source repository for build instructions.
