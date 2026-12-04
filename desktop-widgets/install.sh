#!/usr/bin/env bash
# Install the Rainmeter-style desktop widgets: Dockyard Date (Ageo look) and Dockyard Weather (Small Clean look).
# Usage: desktop-widgets/install.sh [--fonts DIR]
#   --fonts DIR  also install the .otf/.ttf fonts found in DIR (for example a Rainmeter skin's @Resources/Fonts)
#                into ~/.local/share/fonts, so the Ageo look (Gobold Bold, Porter) matches the skin.
set -euo pipefail
cd "$(dirname "$0")"

fonts=""
while [ $# -gt 0 ]; do
    case "$1" in
        --fonts) fonts="${2:?--fonts needs a directory}"; shift ;;
        *) echo "unknown option: $1" >&2; exit 1 ;;
    esac
    shift
done

for w in dateclock weather; do
    id=$(python3 -c "import json;print(json.load(open('$w/metadata.json'))['KPlugin']['Id'])")
    if kpackagetool6 -t Plasma/Applet -s "$id" >/dev/null 2>&1; then
        kpackagetool6 -t Plasma/Applet -u "$w"
    else
        kpackagetool6 -t Plasma/Applet -i "$w"
    fi
done

if [ -n "$fonts" ]; then
    dest="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/dockyard-widgets"
    mkdir -p "$dest"
    find "$fonts" -type f \( -iname '*.otf' -o -iname '*.ttf' \) -exec cp -f {} "$dest/" \;
    fc-cache -f "$dest" >/dev/null 2>&1 || true
    echo "Installed fonts to $dest"
fi
echo "Installed. Add Dockyard Date / Dockyard Weather from Add Widgets, then restart plasmashell to reload."
