#!/usr/bin/env bash
# Remove Dockyard from the current user. Asks what to remove; the first choice is everything.
# Usage: ./uninstall.sh [--all] [--restore-look] [--system] [--purge] [--yes] [--no-restart]
#   (no option)     show a menu: up/down move, space toggles, enter continues
#   --all           remove everything without the menu: every item below, including the
#                   look restore, the sudo system files and the config
#   --restore-look  put back the theme, colours, icons and cursor saved by theme/install-global.sh
#   --system        also remove root-owned files: login wallpaper, Plymouth splash, system-wide
#                   window decoration plugin (uses sudo)
#   --purge         also delete Dockyard config and state (~/.config/dockyard*, ~/.local/state/dockyard)
#   --yes           do not ask for confirmation
#   --no-restart    do not restart plasmashell at the end
# Without a terminal and without --all, only the per-user items (not the look restore, the
# system files or the config) are removed, unless --restore-look, --system or --purge add them.
# Right-click the dock widget and choose Remove first, or it stays in your saved layout.
set -uo pipefail
cd "$(dirname "$0")"
here="$(pwd)"

config="${XDG_CONFIG_HOME:-$HOME/.config}"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
state="${XDG_STATE_HOME:-$HOME/.local/state}"

# Item order is the menu order. Index 0 is "everything".
ITEMS=(
    "Everything below"
    "Dock plasmoid and Meta+1..9 shortcuts script"
    "Desktop widgets (Date, Weather) and their fonts"
    "Animated wallpaper (Dockyard Live)"
    "Subject overlay (cut-out in front of widgets)"
    "Settings app and accent watcher"
    "Glass Plasma themes and Dockyard theme files (Kvantum, colours, Aurorae, look-and-feel)"
    "Glass window decoration (your user)"
    "Put back my earlier look (needs a saved baseline)"
    "System files: login wallpaper, boot splash, system decoration (sudo)"
    "Dockyard config and state"
)
SEL=(0 0 0 0 0 0 0 0 0 0 0)
N=${#ITEMS[@]}

all=0 restore=0 system=0 purge=0 yes=0 restart=1 given=0
for a in "$@"; do
    case "$a" in
        --all) all=1; given=1 ;;
        --restore-look) restore=1; given=1 ;;
        --system) system=1; given=1 ;;
        --purge) purge=1; given=1 ;;
        --yes|-y) yes=1 ;;
        --no-restart) restart=0 ;;
        -h|--help) sed -n 2,16p "$0"; exit 0 ;;
        *) echo "unknown option: $a (see --help)" >&2; exit 1 ;;
    esac
done

restore_tty() {
    if [ -n "${TTY_SAVED:-}" ]; then stty "$TTY_SAVED" 2>/dev/null || true; fi
    printf '\033[?25h'
}

# Arrow keys and j/k move, space toggles, enter continues. Toggling item 0 sets every item.
pick_items() {
    local cur=0 key rest i p m any_off
    TTY_SAVED=$(stty -g)
    trap 'restore_tty' EXIT
    trap 'restore_tty; exit 130' INT TERM
    stty -echo -icanon min 1 time 0
    printf '\033[?25l'

    draw() {
        for ((i = 0; i < N; i++)); do
            p="  "; [ "$i" = "$cur" ] && p="> "
            m=" "; [ "${SEL[i]}" = 1 ] && m="x"
            printf '\r\033[2K%s[%s] %s\n' "$p" "$m" "${ITEMS[i]}"
        done
        printf '\r\033[2K\n\r\033[2K  up/down move   space toggle   enter continue\n'
    }

    echo "Choose what to remove:"
    draw
    while :; do
        IFS= read -rsn1 key || true
        if [ "$key" = $'\e' ]; then
            IFS= read -rsn2 -t 0.05 rest || true
            key="$key$rest"
        fi
        case "$key" in
            $'\e[A'|k) [ "$cur" -gt 0 ] && cur=$((cur - 1)) ;;
            $'\e[B'|j) [ "$cur" -lt $((N - 1)) ] && cur=$((cur + 1)) ;;
            ' ')
                SEL[cur]=$((1 - SEL[cur]))
                if [ "$cur" = 0 ]; then
                    for ((i = 1; i < N; i++)); do SEL[i]=${SEL[0]}; done
                else
                    any_off=0
                    for ((i = 1; i < N; i++)); do [ "${SEL[i]}" = 0 ] && any_off=1; done
                    SEL[0]=$((1 - any_off))
                fi
                ;;
            '') break ;;
        esac
        printf '\033[%dA' $((N + 2))
        draw
    done
    restore_tty
    trap - EXIT INT TERM
}

interactive=0
if [ "$given" = 0 ] && [ -t 0 ] && [ -t 1 ]; then
    interactive=1
    pick_items
elif [ "$all" = 1 ]; then
    for ((i = 0; i < N; i++)); do SEL[i]=1; done
else
    # No menu: the per-user items, plus whatever the flags add.
    for i in 1 2 3 4 5 6 7; do SEL[i]=1; done
    SEL[8]=$restore SEL[9]=$system SEL[10]=$purge
fi

dock=${SEL[1]} widgets=${SEL[2]} wall=${SEL[3]} subject=${SEL[4]} settings=${SEL[5]}
themes=${SEL[6]} deco=${SEL[7]} restore=${SEL[8]} system=${SEL[9]} purge=${SEL[10]}

chosen=0
for ((i = 1; i < N; i++)); do
    [ "${SEL[i]}" = 1 ] && chosen=1
done
if [ "$chosen" = 0 ]; then
    echo "Nothing chosen. Nothing removed."
    exit 0
fi

echo "Will remove:"
for ((i = 1; i < N; i++)); do
    [ "${SEL[i]}" = 1 ] && echo "  - ${ITEMS[i]}"
done
if [ "$yes" = 0 ] && [ -t 0 ]; then
    read -r -p "Continue? [y/N] " ans || ans=n
    case "${ans,,}" in
        y|yes) ;;
        *) echo "Cancelled. Nothing removed."; exit 0 ;;
    esac
fi

step() { printf '\n== %s\n' "$1"; }
quiet() { "$@" >/dev/null 2>&1 || true; }
kwin_reload=0

if [ "$restore" = 1 ]; then
    step "Look and feel"
    # restore-global.sh restarts plasmashell itself
    theme/restore-global.sh || echo "restore failed or no saved choices; set your theme in System Settings" >&2
fi

if [ "$subject" = 1 ]; then
    step "Subject overlay"
    quiet pkill -f "[q]ml6 .*subject/overlay.qml"
    id=dev.aryan.dockyard.subject
    quiet kpackagetool6 -t KWin/Script -r "$id"
    kwriteconfig6 --file kwinrc --group Plugins --key "${id}Enabled" false
    rm -f "$config/autostart/dockyard-subject.desktop"
    kwin_reload=1
fi

if [ "$dock" = 1 ]; then
    step "Dock plasmoid and shortcuts"
    kpackagetool6 -t Plasma/Applet -s dev.aryan.dock >/dev/null 2>&1 \
        && kpackagetool6 -t Plasma/Applet -r dev.aryan.dock
    quiet kpackagetool6 -t KWin/Script -r dockyardshortcuts
    kwriteconfig6 --file kwinrc --group Plugins --key dockyardshortcutsEnabled false
    kwin_reload=1
fi

if [ "$widgets" = 1 ]; then
    step "Desktop widgets"
    for w in dateclock weather; do
        id=$(python3 -c "import json;print(json.load(open('desktop-widgets/$w/metadata.json'))['KPlugin']['Id'])" 2>/dev/null) || continue
        kpackagetool6 -t Plasma/Applet -s "$id" >/dev/null 2>&1 \
            && kpackagetool6 -t Plasma/Applet -r "$id"
    done
    rm -rf "$data/fonts/dockyard-widgets"
    quiet fc-cache -f
fi

if [ "$wall" = 1 ]; then
    step "Wallpaper"
    kpackagetool6 -t Plasma/Wallpaper -s dev.aryan.dockyard.live >/dev/null 2>&1 \
        && kpackagetool6 -t Plasma/Wallpaper -r dev.aryan.dockyard.live
fi

if [ "$settings" = 1 ]; then
    step "Settings app and accent watcher"
    [ -x settings/redirect-system-settings.sh ] && quiet settings/redirect-system-settings.sh off
    rm -f "$HOME/.local/bin/dockyard-settings" "$data/applications/dev.aryan.dockyard.settings.desktop"
    find "$data/icons/hicolor" -name 'dev.aryan.dockyard.settings.*' -delete 2>/dev/null
    quiet gtk-update-icon-cache -f -t "$data/icons/hicolor"
    quiet update-desktop-database "$data/applications"
    quiet kbuildsycoca6
    quiet systemctl --user disable --now dockyard-accent.path
    rm -f "$config/systemd/user/dockyard-accent.path" "$config/systemd/user/dockyard-accent.service"
    quiet systemctl --user daemon-reload
fi

if [ "$themes" = 1 ]; then
    step "Themes"
    # Only the files. Active choices are untouched unless you chose to put back your earlier look.
    for t in glass glass-opaque glass-day glass-day-opaque glass-notify; do
        rm -rf "$data/plasma/desktoptheme/$t"
    done
    for kv in Dockyard DockyardGlass DockyardDay DockyardDayGlass; do
        rm -rf "$config/Kvantum/$kv"
    done
    rm -f "$data/color-schemes/Dockyard.colors" "$data/color-schemes/DockyardDay.colors"
    rm -rf "$data/aurorae/themes/Dockyard" "$data/aurorae/themes/DockyardDay"
    rm -rf "$data/plasma/look-and-feel/dev.aryan.dockyard" "$data/plasma/look-and-feel/dev.aryan.dockyard.day"
fi

if [ "$deco" = 1 ]; then
    step "Window decoration (user)"
    rm -f "$HOME/.local/lib/qt6/plugins/org.kde.kdecoration3/org.dockyard.glass.so"
    rm -f "$config/plasma-workspace/env/dockyard-glass.sh"
    # Do not leave KWin pointing at a decoration that no longer exists.
    if [ "$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library)" = org.dockyard.glass ]; then
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.breeze
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Breeze
    fi
    kwin_reload=1
fi

[ "$kwin_reload" = 1 ] && quiet qdbus6 org.kde.KWin /KWin reconfigure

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
fi

if [ "$purge" = 1 ]; then
    step "Config and state"
    rm -rf "$config"/dockyard* "$state/dockyard"
fi

if [ "$restart" = 1 ] && [ "$restore" = 0 ] && { [ "$dock" = 1 ] || [ "$widgets" = 1 ] || [ "$wall" = 1 ] || [ "$themes" = 1 ]; }; then
    step "Restart plasmashell"
    systemctl --user restart plasma-plasmashell
fi

echo
echo "Done. Source stays in $here; delete it yourself if unwanted."
[ "$dock" = 1 ] && echo "Meta+1..9 were cleared by install.sh: reset them in System Settings > Shortcuts > plasmashell if wanted."
exit 0
