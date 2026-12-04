#!/usr/bin/env bash
# Dockyard full setup: dock, glass themes, global look, wallpaper, settings app, and optional extras.
#
#   ./setup.sh                 asks what to install (space toggles, up/down moves, enter continues)
#   ./setup.sh --yes           no questions: the defaults, plus any options you pass
#   ./setup.sh --day           apply the Day look instead of the night one
#   ./setup.sh --check         only check dependencies, change nothing
#
# In the picker the defaults are: dock, Dockyard look (applied), animated wallpaper, Settings app.
# Options set the starting state of the picker (or the answers with --yes):
#   --day           Day look (skips the night/day question)
#   --no-apply      copy theme files but do not switch your desktop to them
#   --no-wallpaper  do not install or set the Dockyard Live wallpaper
#   --no-settings   skip the Settings app (needs cmake, ninja, g++ and the KDE dev packages)
#   --tela          install the Tela icon theme (the Dockyard looks use it) from github.com/vinceliuice/Tela-icon-theme
#   --decoration    also install the Dockyard Glass window decoration (blurred title bars; log out and in after)
#   --login         also install the login wallpaper and boot splash (needs sudo); the greeter has its own build
#   --no-restart    do not restart plasmashell at the end
#   --yes, -y       do not ask; use the defaults and options
#
# Your current theme choices are saved first (theme/restore-global.sh puts them back).
set -euo pipefail
cd "$(dirname "$0")"

day=0 apply=1 wall=1 settings=1 tela=0 deco=0 login=0 dock=1 restart=1 check=0 ask=1
day_given=0
for a in "$@"; do
    case "$a" in
        --day) day=1; day_given=1 ;;
        --no-apply) apply=0 ;;
        --no-wallpaper) wall=0 ;;
        --no-settings) settings=0 ;;
        --tela) tela=1 ;;
        --decoration) deco=1 ;;
        --login) login=1 ;;
        --no-restart) restart=0 ;;
        --check) check=1 ;;
        --yes|-y) ask=0 ;;
        -h|--help) sed -n 2,22p "$0"; exit 0 ;;
        *) echo "unknown option: $a (see --help)" >&2; exit 1 ;;
    esac
done

# ---- Choose what to install ----
ITEMS=(
    "Dock and glass Plasma themes"
    "Dockyard look: apply now (unchecked: copy files only)"
    "Animated wallpaper: Dockyard Live, set on every desktop"
    "Settings app"
    "Tela icons (github.com/vinceliuice/Tela-icon-theme)"
    "Dockyard Glass window decoration (log out and in after)"
    "Login wallpaper and boot splash (needs sudo)"
)
SEL=("$dock" "$apply" "$wall" "$settings" "$tela" "$deco" "$login")

restore_tty() {
    if [ -n "${TTY_SAVED:-}" ]; then stty "$TTY_SAVED" 2>/dev/null || true; fi
    printf '\033[?25h'
}

# Arrow keys and j/k move, space toggles, enter continues.
pick_items() {
    local n=${#ITEMS[@]} cur=0 key rest i p m
    TTY_SAVED=$(stty -g)
    trap 'restore_tty' EXIT
    trap 'restore_tty; exit 130' INT TERM
    stty -echo -icanon min 1 time 0
    printf '\033[?25l'

    draw() {
        for ((i = 0; i < n; i++)); do
            p="  "; [ "$i" = "$cur" ] && p="> "
            m=" "; [ "${SEL[i]}" = 1 ] && m="x"
            printf '\r\033[2K%s[%s] %s\n' "$p" "$m" "${ITEMS[i]}"
        done
        printf '\r\033[2K\n\r\033[2K  up/down move   space toggle   enter continue\n'
    }

    echo "Choose what to install:"
    draw
    while :; do
        IFS= read -rsn1 key || true
        if [ "$key" = $'\e' ]; then
            IFS= read -rsn2 -t 0.05 rest || true
            key="$key$rest"
        fi
        case "$key" in
            $'\e[A'|k) [ "$cur" -gt 0 ] && cur=$((cur - 1)) ;;
            $'\e[B'|j) [ "$cur" -lt $((n - 1)) ] && cur=$((cur + 1)) ;;
            ' ') SEL[cur]=$((1 - SEL[cur])) ;;
            '') break ;;
        esac
        printf '\033[%dA' $((n + 2))
        draw
    done
    restore_tty
    trap - EXIT INT TERM
}

interactive=0
if [ "$ask" = 1 ] && [ "$check" = 0 ] && [ -t 0 ] && [ -t 1 ]; then
    interactive=1
    pick_items
fi
dock=${SEL[0]} apply=${SEL[1]} wall=${SEL[2]} settings=${SEL[3]} tela=${SEL[4]} deco=${SEL[5]} login=${SEL[6]}

if [ "$interactive" = 1 ] && [ "$apply" = 1 ] && [ "$day_given" = 0 ]; then
    read -r -p "Look: night or day? [night] " look_answer || true
    case "${look_answer,,}" in
        d|day) day=1 ;;
    esac
fi

echo "Will install:"
[ "$dock" = 1 ] && echo "  - dock and glass Plasma themes"
[ "$apply" = 1 ] && echo "  - Dockyard look, applied ($([ "$day" = 1 ] && echo Day || echo night))"
[ "$apply" = 0 ] && echo "  - Dockyard look files only (not applied)"
[ "$wall" = 1 ] && echo "  - Dockyard Live wallpaper, set on every desktop"
[ "$settings" = 1 ] && echo "  - Settings app"
[ "$tela" = 1 ] && echo "  - Tela icons"
[ "$deco" = 1 ] && echo "  - Dockyard Glass window decoration"
[ "$login" = 1 ] && echo "  - login wallpaper and boot splash"

# ---- Dependencies ----
missing=0
need() { # command, what it is for, Arch package
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "  missing: $1  ($2; Arch package: $3)"; missing=1
    fi
}
# A CMake package is installed when its Config file is in a cmake folder under any library or prefix
# directory (Arch: /usr/lib/cmake, Debian: /usr/lib/<triplet>/cmake, Fedora: /usr/lib64/cmake, CMAKE_PREFIX_PATH).
have_cmake_pkg() {
    local pkg="$1" roots d f
    local prefix="${CMAKE_PREFIX_PATH:-}"; roots="/usr /usr/local ${prefix//:/ }"
    for d in $roots; do
        for f in "$d"/lib/cmake/"$pkg"/"$pkg"Config.cmake "$d"/lib*/cmake/"$pkg"/"$pkg"Config.cmake \
                 "$d"/lib/*/cmake/"$pkg"/"$pkg"Config.cmake "$d"/share/cmake/"$pkg"/"$pkg"Config.cmake; do
            [ -f "$f" ] && return 0
        done
    done
    return 1
}
echo "Checking dependencies"
need kpackagetool6 "installs the dock and wallpaper" plasma-sdk-or-kpackage
need plasmashell "KDE Plasma 6" plasma-desktop
need kwriteconfig6 "writes settings" kconfig
need plasma-apply-colorscheme "applies the colour scheme" plasma-workspace
need plasma-apply-lookandfeel "applies the global look" plasma-workspace
need plasma-apply-desktoptheme "applies the glass Plasma theme" plasma-workspace
need lookandfeeltool "switches looks" plasma-workspace
need kvantummanager "the Dockyard app style (Kvantum)" kvantum
if [ "$wall" = 1 ]; then
    need qdbus6 "sets the wallpaper on the desktops" qt6-tools
fi
if [ "$settings" = 1 ]; then
    need cmake "builds the Settings app plugin" cmake
    need ninja "builds the Settings app plugin" ninja
    need c++ "builds the Settings app plugin" gcc
    need qml6 "runs the Settings app" qt6-declarative
    have_cmake_pkg KF6KCMUtils || { echo "  missing: KF6 KCMUtils dev files (kcmutils)"; missing=1; }
    have_cmake_pkg KF6ColorScheme || { echo "  missing: KF6 ColorScheme dev files (kcolorscheme)"; missing=1; }
    have_cmake_pkg KF6WindowSystem || { echo "  missing: KF6 WindowSystem dev files (kwindowsystem)"; missing=1; }
fi
if [ "$deco" = 1 ]; then
    have_cmake_pkg KDecoration3 || { echo "  missing: KDecoration3 dev files (kdecoration)"; missing=1; }
fi
icons_ok=0
for d in "$HOME/.local/share/icons" /usr/share/icons; do
    [ -d "$d/Tela-dark" ] && [ -d "$d/Tela" ] && icons_ok=1
done
if [ "$icons_ok" = 0 ] && [ "$tela" = 0 ]; then
    echo "  note: Tela icons not found. The Dockyard looks ask for Tela and Tela-dark; without them you get the default icons."
    echo "        Pick Tela icons in the list, use --tela, or install the 'tela-icon-theme' package from your distribution or AUR."
fi
if [ "$missing" = 1 ]; then
    echo "Install the missing pieces above and run again." >&2
    exit 1
fi
echo "Dependencies OK"
[ "$check" = 1 ] && exit 0

# ---- Tela icons (optional) ----
if [ "$tela" = 1 ] && [ "$icons_ok" = 0 ]; then
    tmp=$(mktemp -d)
    git clone --depth 1 https://github.com/vinceliuice/Tela-icon-theme "$tmp/tela"
    # Per user, standard and dark variants.
    "$tmp/tela/install.sh" -d "$HOME/.local/share/icons" standard
    rm -rf "$tmp"
fi

# ---- Dock and glass themes ----
if [ "$dock" = 1 ]; then
    args=(--no-restart)
    if [ "$apply" = 1 ] && [ "$day" = 0 ]; then
        args+=(--apply-theme --apply-global)
    fi
    ./install-all.sh "${args[@]}"
fi

# ---- Global look ----
if [ "$apply" = 0 ]; then
    theme/install-global.sh --no-apply
elif [ "$day" = 1 ]; then
    theme/install-global.sh --day
elif [ "$dock" = 0 ]; then
    theme/install-global.sh
fi

# ---- Wallpaper ----
if [ "$wall" = 1 ]; then
    if [ -x wallpaper/install.sh ]; then
        wallpaper/install.sh --apply
    else
        echo "wallpaper/install.sh missing, skipping wallpaper"
    fi
fi

# ---- Settings app ----
if [ "$settings" = 1 ]; then
    settings/install.sh
fi

# ---- Optional extras ----
if [ "$deco" = 1 ]; then
    decoration/install.sh --activate
    echo "Dockyard Glass window decoration installed. Log out and in to load it."
fi
if [ "$login" = 1 ]; then
    login/install.sh
    echo "The login greeter has its own build: login/greeter/build.sh and install-greeter.sh."
fi

if [ "$restart" = 1 ]; then
    systemctl --user restart plasma-plasmashell
fi
echo "Done. Restart open Qt apps to pick up the app style. Undo the look with theme/restore-global.sh."
