# Dockyard

**A smart dock for KDE Plasma 6 that runs inside `plasmashell`.**

`Plasma 6` · `plasmoid` · plugin id `dev.aryan.dock`

---

## Contents

- [Features](#features)
- [Install](#install)
- [Uninstall](#uninstall)
- [Run](#run)
- [Layout](#layout)
- [Notes](#notes)

## Features

| Group | Modules |
| --- | --- |
| Time | clock, world clocks, pomodoro, timer, stopwatch |
| System | CPU/memory stats, temperature, network, disk, battery |
| Media | now playing (MPRIS) |
| Info | weather, todos |
| Apps | pinned apps with running dots; Meta+1 to Meta+9 open or switch to them |
| Quick toggles | Wi-Fi, Bluetooth, Do Not Disturb, Night Light, mute |
| Script | output of your own shell command, refreshed on a timer |

Click a tile to open its detail popup. Right-click the dock and choose Widgets… to add or remove tiles.

> [!NOTE]
> Pinned apps and quick toggles are off by default. Turn them on in the widget settings; the launcher list and toggle list are comma-separated text fields there.

## Install

## Full setup (recommended)

One script installs the dock, the glass Plasma themes, the Dockyard look (frosted glass, night by default),
and the Settings app:

```bash
./setup.sh            # asks what to install: space toggles, up/down moves, enter continues
./setup.sh --yes      # no questions, the defaults; ./setup.sh --day for the Day look
./setup.sh --check    # only check dependencies
```

Needs Plasma 6, Kvantum, and for the Settings app cmake, ninja, a C++ compiler and the KDE dev packages
(KCMUtils, ColorScheme, WindowSystem). The looks use the Tela icon theme; `--tela` installs it, otherwise
you get the default icons. Optional: `--decoration` (blurred Dockyard Glass title bars, log out and in afterwards),
`--login` (login wallpaper and boot splash, needs sudo), `--no-apply` (copy files, keep your current theme),
`--no-settings`, `--no-restart`. Your previous theme choices are saved first; `theme/restore-global.sh` undoes it.

## Install only the dock

Install, then add "Dock" to a panel via Add Widgets:

```bash
./install.sh
```

`install.sh` also installs and enables the Dockyard Shortcuts KWin script for Meta+1 to Meta+9.
It clears those keys from the stock Task Manager's plasmashell entries. If you add a Task Manager to a panel later,
set its keys again in System Settings > Shortcuts.

Or install the plasmoid and both glass desktop themes (Glass and Glass (opaque)) together, then restart plasmashell
(`--apply-theme` also activates the theme, `--apply-global` also installs and activates the Dockyard Kvantum, color scheme, Aurorae and look-and-feel set, and `--no-restart` skips the restart). `--apply-global` saves your current choices first; run `theme/restore-global.sh` to undo it:

```bash
./install-all.sh
```

## Login, lock and boot screens

Ported from AvdanOS, in Dockyard blue:

- Lock screen: `theme/look-and-feel/*/contents/lockscreen`. `theme/install-global.sh` installs it with the look-and-feel.
- Login wallpaper (liquid shader) and Plymouth boot splash: `sudo login/install.sh`, then pick the Dockyard wallpaper in System Settings > Login Screen.
- Greeter (optional, needs a build from the plasma-login-manager source): `login/greeter/build.sh`, then `login/greeter/install-greeter.sh` prints the root commands.

## Uninstall

Right-click the dock and choose Remove first, then:

```bash
./uninstall.sh
```

A menu asks what to remove (up/down move, space toggles, enter continues). The first choice, Everything, selects every item. Nothing is removed until you confirm. Skip the menu with options:

- `--all` removes everything, including the look restore, the sudo system files and the config.
- `--restore-look` puts back the theme, colours, icons and cursor saved by `theme/install-global.sh`.
- `--system` removes the login wallpaper, Plymouth splash and system-wide decoration (uses sudo). The greeter is left alone.
- `--purge` deletes Dockyard config and state.
- `--yes` skips the confirmation. `--no-restart` skips the plasmashell restart.

## Run

Test without installing:

```bash
plasmoidviewer -a package
```

## Layout

```text
package/
  metadata.json            plugin id dev.aryan.dock
  contents/config/main.xml config keys
  contents/ui/main.qml     shared data sources + compact/full views
  contents/ui/modules/     one dumb view per module
kwin-script/               KWin script that owns Meta+1..9 and tells the dock
```

Data sources (sensors, MPRIS, clock) live once in `main.qml` and feed every module.

### Adding a module

1. Add a new file in `modules/`.
2. Add a `show<Name>` key in `main.xml`.
3. Add a checkbox in `configWidgets.qml`. Put the module's own options on the settings page it belongs to (`configApps.qml`, `configClock.qml`, `configWeather.qml` or `configSystem.qml`).

## Notes

> [!WARNING]
> Dockyard depends on private and internal Plasma APIs. They can change between Plasma releases.

**Private and internal Plasma APIs**

| API | Used for | Status |
| --- | --- | --- |
| `org.kde.plasma.private.mpris` | now playing | Private Plasma API. It can change between Plasma releases. |
| `org.kde.plasma.private.brightnesscontrolplugin` | Night Light | Private Plasma API. It can change between Plasma releases. |
| `org.kde.notificationmanager` | Do Not Disturb | Plasma-internal, not a stable public API. |

**Shell commands**

Quick toggles run shell commands: `nmcli`, `bluetoothctl`, `rfkill`, `wpctl`, and `busctl`. Missing tools hide their toggle state; nothing else breaks.

**Performance**

Hidden modules stop their sensors and timers, so they cost nothing.

**Opaque dock bar.** A switch on the Widgets settings page makes the dock bar solid and swaps the Plasma theme between `glass` and `glass-opaque`. It leaves any other theme alone.

## License

GPL-2.0-or-later. See [LICENSE](LICENSE).
