#!/usr/bin/env bash
# Install the Dockyard Subject overlay: draws the wallpaper's cut-out subject in front of the desktop widgets.
# Usage: subject/install.sh [--apply | --remove]
#   --apply   also start it now and at every login
#   --remove  stop it and remove everything this script installed
set -euo pipefail
cd "$(dirname "$0")"
here="$(pwd)"
autostart="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/dockyard-subject.desktop"
id=dev.aryan.dockyard.subject

mode=install
for a in "$@"; do
    case "$a" in
        --apply) mode=apply ;;
        --remove) mode=remove ;;
        *) echo "unknown option: $a" >&2; exit 1 ;;
    esac
done

pkill -f "[q]ml6 .*subject/overlay.qml" 2>/dev/null || true

if [ "$mode" = remove ]; then
    rm -f "$autostart"
    kwriteconfig6 --file kwinrc --group Plugins --key "${id}Enabled" false
    kpackagetool6 -t KWin/Script -r "$id" >/dev/null 2>&1 || true
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    echo "Removed Dockyard Subject"
    exit 0
fi

if kpackagetool6 -t KWin/Script -s "$id" >/dev/null 2>&1; then
    kpackagetool6 -t KWin/Script -u kwin
else
    kpackagetool6 -t KWin/Script -i kwin
fi
kwriteconfig6 --file kwinrc --group Plugins --key "${id}Enabled" true
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
echo "Installed Dockyard Subject"

if [ "$mode" = apply ]; then
    mkdir -p "$(dirname "$autostart")"
    cat > "$autostart" <<EOF
[Desktop Entry]
Type=Application
Name=Dockyard Subject
Exec=env QML_XHR_ALLOW_FILE_READ=1 qml6 $here/overlay.qml
X-KDE-autostart-after=plasma-workspace
EOF
    (QML_XHR_ALLOW_FILE_READ=1 setsid qml6 "$here/overlay.qml" >/dev/null 2>&1 &)
    echo "Started Dockyard Subject (and at every login)"
fi
