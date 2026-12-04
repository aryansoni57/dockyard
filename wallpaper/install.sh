#!/usr/bin/env bash
# Install the Dockyard Live animated wallpaper (Plasma/Wallpaper plugin) for the current user.
# Usage: wallpaper/install.sh [--apply]
#   --apply   also set it as the wallpaper of every desktop (plasmashell scripting)
set -euo pipefail
cd "$(dirname "$0")"

apply=0
for a in "$@"; do
    case "$a" in
        --apply) apply=1 ;;
        *) echo "unknown option: $a" >&2; exit 1 ;;
    esac
done

# Animated wallpapers. Shaders are prebuilt; rebuild with build-shaders.sh.
if kpackagetool6 -t Plasma/Wallpaper -s dev.aryan.dockyard.live >/dev/null 2>&1; then
    kpackagetool6 -t Plasma/Wallpaper -u .
else
    kpackagetool6 -t Plasma/Wallpaper -i .
fi
echo "Installed wallpaper: Dockyard Live"

if [ "$apply" = 1 ]; then
    js='var ds = desktops(); for (var i = 0; i < ds.length; i++) { ds[i].wallpaperPlugin = "dev.aryan.dockyard.live"; }'
    qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js" >/dev/null
    echo "Set Dockyard Live as the wallpaper of every desktop"
fi
