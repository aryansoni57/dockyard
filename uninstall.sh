#!/usr/bin/env bash
# Remove Dockyard from the current user: plasmoid, KWin scripts, wallpaper, desktop widgets,
# themes, settings app, window decoration, accent watcher, autostart entries.
# Usage: ./uninstall.sh [--restore-look] [--system] [--purge] [--no-restart]
#   --restore-look  put back the Kvantum/colour/icon/cursor choices saved by theme/install-global.sh
#                   (runs theme/restore-global.sh, which also restarts plasmashell)
#   --system        also remove root-owned files: login wallpaper, Plymouth splash, system-wide
#                   window decoration plugin (uses sudo)
#   --purge         also delete Dockyard config and state (~/.config/dockyard*, ~/.local/state/dockyard)
#   --no-restart    do not restart plasmashell at the end
# Right-click the dock widget and choose Remove first, or it stays in your saved layout.
set -uo pipefail
cd "$(dirname "$0")"
here="$(pwd)"

config="${XDG_CONFIG_HOME:-$HOME/.config}"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
state="${XDG_STATE_HOME:-$HOME/.local/state}"

restore=0 system=0 purge=0 restart=1
for a in "$@"; do
    case "$a" in
        --restore-look) restore=1 ;;
        --system) system=1 ;;
        --purge) purge=1 ;;
        --no-restart) restart=0 ;;
        -h|--help) sed -n 2,11p "$0"; exit 0 ;;
        *) echo "unknown option: $a" >&2; exit 1 ;;
    esac
done

step() { printf '\n== %s\n' "$1"; }
quiet() { "$@" >/dev/null 2>&1 || true; }

step "Look and feel"
if [ "$restore" = 1 ]; then
    # restore-global.sh restarts plasmashell itself
    theme/restore-global.sh || echo "restore failed or no saved choices; set your theme in System Settings" >&2
else
    echo "skipped (pass --restore-look to put back your earlier theme choices)"
fi

step "Stop running helpers"
quiet pkill -f "[q]ml6 .*subject/overlay.qml"

step "Plasmoids"
for id in dev.aryan.dock; do
    kpackagetool6 -t Plasma/Applet -s "$id" >/dev/null 2>&1 && kpackagetool6 -t Plasma/Applet -r "$id"
done
for w in dateclock weather; do
    id=$(python3 -c "import json;print(json.load(open('desktop-widgets/$w/metadata.json'))['KPlugin']['Id'])" 2>/dev/null) || continue
    kpackagetool6 -t Plasma/Applet -s "$id" >/dev/null 2>&1 && kpackagetool6 -t Plasma/Applet -r "$id"
done

step "Wallpaper"
kpackagetool6 -t Plasma/Wallpaper -s dev.aryan.dockyard.live >/dev/null 2>&1 \
    && kpackagetool6 -t Plasma/Wallpaper -r dev.aryan.dockyard.live

step "KWin scripts"
for id in dockyardshortcuts dev.aryan.dockyard.subject; do
    quiet kpackagetool6 -t KWin/Script -r "$id"
    kwriteconfig6 --file kwinrc --group Plugins --key "${id}Enabled" false
done
rm -f "$config/autostart/dockyard-subject.desktop"

step "Accent watcher"
quiet systemctl --user disable --now dockyard-accent.path
rm -f "$config/systemd/user/dockyard-accent.path" "$config/systemd/user/dockyard-accent.service"
quiet systemctl --user daemon-reload

step "Settings app"
[ -x settings/redirect-system-settings.sh ] && quiet settings/redirect-system-settings.sh off
rm -f "$HOME/.local/bin/dockyard-settings" "$data/applications/dev.aryan.dockyard.settings.desktop"
find "$data/icons/hicolor" -name 'dev.aryan.dockyard.settings.*' -delete 2>/dev/null
quiet gtk-update-icon-cache -f -t "$data/icons/hicolor"
quiet update-desktop-database "$data/applications"
quiet kbuildsycoca6

step "Plasma desktop themes"
for t in glass glass-opaque glass-day glass-day-opaque glass-notify; do
    rm -rf "$data/plasma/desktoptheme/$t"
done

step "Global theme files (Kvantum, colours, Aurorae, look-and-feel)"
# Only the files. Active choices are untouched unless you used --restore-look.
for kv in Dockyard DockyardGlass DockyardDay DockyardDayGlass; do
    rm -rf "$config/Kvantum/$kv"
done
rm -f "$data/color-schemes/Dockyard.colors" "$data/color-schemes/DockyardDay.colors"
rm -rf "$data/aurorae/themes/Dockyard" "$data/aurorae/themes/DockyardDay"
rm -rf "$data/plasma/look-and-feel/dev.aryan.dockyard" "$data/plasma/look-and-feel/dev.aryan.dockyard.day"

step "Window decoration (user)"
rm -f "$HOME/.local/lib/qt6/plugins/org.kde.kdecoration3/org.dockyard.glass.so"
rm -f "$config/plasma-workspace/env/dockyard-glass.sh"
# Do not leave KWin pointing at a decoration that no longer exists.
if [ "$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library)" = org.dockyard.glass ]; then
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.breeze
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Breeze
fi

step "Widget fonts"
rm -rf "$data/fonts/dockyard-widgets"
quiet fc-cache -f

quiet qdbus6 org.kde.KWin /KWin reconfigure

if [ "$system" = 1 ]; then
    step "System files (sudo)"
    sudo rm -f /usr/lib/qt6/plugins/org.kde.kdecoration3/org.dockyard.glass.so
    sudo rm -rf /usr/share/plasma/wallpapers/online.knowmad.shaderwallpaper
    if [ -d /usr/share/plymouth/themes/dockyard ]; then
        # Switch the splash back before deleting its theme, else the initramfs breaks.
        if [ "$(plymouth-set-default-theme 2>/dev/null)" = dockyard ]; then
            sudo plymouth-set-default-theme -R --reset || \
                echo "could not reset the Plymouth theme; set another one, then delete /usr/share/plymouth/themes/dockyard" >&2
        fi
        sudo rm -rf /usr/share/plymouth/themes/dockyard
    fi
    echo "Greeter (login/greeter) is not touched. Remove it by hand if you installed it."
else
    echo
    echo "Root-owned files left alone (login wallpaper, Plymouth, system decoration). Pass --system to remove."
fi

if [ "$purge" = 1 ]; then
    step "Config and state"
    rm -rf "$config"/dockyard* "$state/dockyard"
    rm -f "$config/dockyardglassrc"
fi

if [ "$restart" = 1 ] && [ "$restore" = 0 ]; then
    step "Restart plasmashell"
    systemctl --user restart plasma-plasmashell
fi

echo
echo "Done. Source stays in $here; delete it yourself if unwanted."
echo "Meta+1..9 were cleared by install.sh: reset them in System Settings > Shortcuts > plasmashell if wanted."
