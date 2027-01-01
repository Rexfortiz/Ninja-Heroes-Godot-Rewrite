#!/usr/bin/env bash
# Build the native Linux x86_64 export. See docs/LINUX.md.
# Usage: GODOT=/path/to/Godot_v4.8-stable_linux.x86_64 tools/build_linux.sh
set -euo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
if ! command -v "$GODOT" >/dev/null 2>&1 && [ ! -x "$GODOT" ]; then
    echo "Godot binary not found: $GODOT (set GODOT=/path/to/Godot_v4.8-stable_linux.x86_64)" >&2
    exit 1
fi
echo "Using $("$GODOT" --version)"

if [ ! -f export_presets.cfg ]; then
    cp export_presets.cfg.example export_presets.cfg
    echo "Created export_presets.cfg from export_presets.cfg.example"
fi

# First import takes several minutes (~4,000 assets); later runs are cached.
"$GODOT" --headless --path . --import

mkdir -p build/linux
"$GODOT" --headless --path . --export-release "Linux" \
    "build/linux/NinjaHeroesOffline.x86_64"

ls -lh build/linux/
echo "Done. Run: build/linux/NinjaHeroesOffline.x86_64"
echo "Package: python3 tools/package_linux.py"
