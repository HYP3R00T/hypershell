# Architecture

HypeShell turns a stock Omarchy desktop into Cinder: a solid frame around the screen, a notch hanging from the top edge that is the bar and the hub for everything else, and a strip along the bottom edge. It does this with one theme and six shell plugins. Nothing under `/usr/share/omarchy` is patched, copied or hooked.

Read [Omarchy dependencies](omarchy-dependencies.md) for every Omarchy behaviour this relies on, and [maintenance](maintenance.md) for the check to run after an Omarchy update.

## Pieces

| Piece | Repository path | Installed to | Kind |
| --- | --- | --- | --- |
| Cinder theme | `themes/cinder/` | defaults in `~/.local/share/hypershell/themes/cinder/`, built theme in `~/.config/omarchy/themes/cinder/` | Omarchy theme |
| Notch Bar | `plugins/hyperoot.bar/` | `~/.config/omarchy/plugins/hyperoot.bar/` | `bar` |
| Screen Frame | `plugins/hyperoot.frame/` | `~/.config/omarchy/plugins/hyperoot.frame/` | `service` |
| Notch Launcher | `plugins/hyperoot.launcher/` | `~/.config/omarchy/plugins/hyperoot.launcher/` | `menu` |
| Bottom Menu | `plugins/hyperoot.menu/` | `~/.config/omarchy/plugins/hyperoot.menu/` | `menu` |
| HypeShell Settings | `plugins/hyperoot.settings/` | `~/.config/omarchy/plugins/hyperoot.settings/` | `panel` |
| Bar Dock | `plugins/hyperoot.dock/` | `~/.config/omarchy/plugins/hyperoot.dock/` | `bar-widget` |

Plugins are copied, never symlinked, because Omarchy refuses a symlinked plugin folder. `scripts/install-plugins.sh` copies them with rsync, validates each and restarts the shell.

## The theme and its opt-in file

The Cinder theme folder holds:

- `colors.toml`: the palette, the single source of every colour. `darker_background` is the frame colour. `accent` is the user's accent.
- `shell.toml`: hand-written styles for Omarchy's own shell surfaces (bar, popups, menus, lock, polkit, notifications). Lines ending in `# accent` carry the accent and are rewritten when it changes.
- `hyprland.lua`: rounding 12, gaps 6 inside and 16 outside, 1 px borders, and a blur rule for `hyperoot-*` layers that only applies in glass mode.
- `hypershell.toml`: HypeShell's opt-in. Each `hyperoot.*` plugin reads the staged copy at `~/.local/state/omarchy/current/theme/hypershell.toml` and draws its Cinder surface only while the matching section (`[frame]`, `[notch]`, `[strip]`, `[corner]`) is enabled. Switching to any theme without this file turns the frame off and makes the bar a plain bar, with no change to `shell.json`.

### Theme build and user settings

Omarchy has no per-user override for a theme's `colors.toml`, so the user's choices are applied by building the theme Omarchy sees:

1. `scripts/install-theme.sh cinder` copies `themes/cinder/` to `~/.local/share/hypershell/themes/cinder/` (the defaults).
2. `plugins/hyperoot.settings/bin/apply-theme.sh` is the only writer of `~/.config/hypershell/settings.toml`. That file has one section per theme (`[cinder]`) with `accent` and `palette`.
3. The script builds `~/.config/omarchy/themes/cinder/` from the defaults, the palette overlay (`palettes/<name>.toml`) and the accent. The palette sets the `colors.toml` keys it names; `shell.toml` follows it by value (each hex that is a default `colors.toml` colour the palette changes becomes the palette's colour), so `shell.toml` needs no keys of its own. A palette brings its own accent unless the user picks another, and its own wallpapers (`plugins/hyperoot.settings/bin/wallpapers.sh`): the user's `~/.config/omarchy/backgrounds/<theme>-<palette>/`, Omarchy's stock backgrounds for the matching theme read in place, or one drawn from the palette. It marks the folder with `.hypershell-generated` and refuses to replace a folder without the marker, unless it is a symlink.
4. If Cinder is the current theme, it updates the desktop in place (see [Accent change](#accent-change)).

So a theme edit in the repository needs `mise run install-theme cinder`, not just `omarchy theme set`.

## Surfaces and layers

Every HypeShell surface is a layer-shell window with a fixed `hyperoot-*` namespace.

| Namespace | Owner | What it draws |
| --- | --- | --- |
| `hyperoot-notch` | Notch Bar | The frame's top strip and the notch: compact header, hover strip, control centre |
| `hyperoot-strip` | Notch Bar | The bottom strip: menu button, Bar Dock, tray, date and calendar card |
| `hyperoot-notification-corner` | Notch Bar | New notifications and the recent list, in the top-right corner |
| `hyperoot-clipboard-corner` | Notch Bar | The clipboard pill and history, in the top-left corner |
| `hyperoot-bar` | Notch Bar | The plain bar on themes without `[notch]` |
| `hyperoot-frame`, `hyperoot-frame-reserve` | Screen Frame | The ring on the left, right and bottom edges, and the invisible strips that reserve that space |
| `hyperoot-launcher` | Notch Launcher | The app search card |
| `hyperoot-menu` | Bottom Menu | The Omarchy menu card |
| `hyperoot-settings` | HypeShell Settings | The settings window |

Each pixel of the frame has one owner. The notch window paints the top strip and the notch as one shape. The frame plugin paints the other three edges, widening the bottom one to `[strip] thickness`. Reserve strips sit on the overlay layer, because Hyprland hands out exclusive zones layer by layer. All of these hide on a screen showing a fullscreen window. Maximized windows keep the frame.

Find the layers on a running desktop with:

```sh
hyprctl layers -j | jq -r 'to_entries[] | .value.levels | to_entries[] | .key as $l | .value[] | "\($l)\t\(.namespace)"'
```

Levels print as `0` background, `1` bottom, `2` top and `3` overlay. Windows are drawn between bottom and top, so every HypeShell surface is above them.

## Notch Bar

Notch Bar is selected as the bar (`bar.id` in `~/.config/omarchy/shell.json`). The host loads `Bar.qml`, which creates, per screen:

- `NotchWindow.qml`: the notch.
  - **Compact.** Workspace pills, a rolling clock, Omarchy's camera, update and keyboard-layout widgets when they are in `bar.layout`, the window layout glyph, a signal glyph and the battery.
  - **Hover island.** It grows into an island: the date, the playing track with progress and controls, and Omarchy's own quick toggles (`IslandQuick.qml`), from its Toggle menu and layout key: workspace layout (cycles tiling, scrolling, floating), stay awake, silence notifications, night light, screensaver and screen recording.
  - **Wi-Fi and Bluetooth lists** (`IslandRadioCard.qml`). The island grows into a list of networks or devices with an on/off switch. Actions run through `omarchy-network-wifi` and `omarchy-bluetooth`; a Wi-Fi password goes over stdin.
  - **Power card** (`IslandPowerCard.qml`). Lock, Suspend, Log out, Restart and Shut down, the last three with a confirm step.
  - **Switchers** (`IslandSwitcher.qml`). A strip of palettes or wallpapers, the current one in the middle with its neighbours. Opened and stepped by `omarchy-shell hyperoot-island palette|wallpaper next|prev`; arrows step, Enter applies, Escape closes.
  - **Control centre.** A vertical rail of icon tabs beside a page. Omarchy's widget panels come first, AI agents at the top, then audio, display and the rest; HypeShell's own pages sit at the foot: Appearance (`NotchAppearance.qml`), Settings (`NotchSettings.qml`) and Session (`IslandPowerCard.qml` again). A click on the island opens the panel last used, else AI agents. `page` in `NotchWindow.qml` names the HypeShell page on show, or is empty while an Omarchy panel is open; opening a page closes that panel. It has one fixed width and a height from the rail (at least five tabs; more scroll).
- `StripWindow.qml` with `StripDate.qml`: the bottom strip.
- `NotifyHub.qml`: one per bar. It holds Omarchy's Do Not Disturb on, so Omarchy's toasts stay away, and hands each new "silenced" history entry to the corner. The user's own Do Not Disturb is kept by the hub.
- `CornerWindow.qml`: the notification corner (`hyperoot-notification-corner`). A new notification slides out of the frame's top-right corner and goes back after its time; resting the pointer in the corner peeks the recent list, and a click pins it.
- `ClipboardCorner.qml`: the clipboard corner (`[clipboard]`, `hyperoot-clipboard-corner`), cut into the frame's top-left corner. Hover shows only a 34 px pill with an icon; the history (`ClipboardList.qml`) loads and shows only after a click, so a screen recording never catches it by accident.
- `PlainWindow.qml`: the plain bar on other themes.

Hover is tracked by one `HoverHandler` on the notch window itself, not on an item: an item whose children accept hover (the island's buttons) blocks hover for its siblings in Qt Quick, but never for its ancestors. Leaving has a 300 ms grace delay.

`ScreenHost.qml` is the per-screen bar facade that widgets see. `BarFacade.qml` gives a rail widget its own facade reporting the left edge, so its panel lands beside the rail. `WidgetSlot.qml` instantiates a widget from Omarchy's registry. `SteadyFile.qml` reads a file and ignores the empty read Omarchy causes while it swaps theme folders.

### How rail panels are placed

Omarchy places a widget's panel (a `KeyboardPanel`) beside the bar edge its facade reports, and while a panel is open it forwards presses inside that bar strip to registered click targets. The notch hosts each rail widget hidden, with a facade that reports `position: "left"` and a strip ending at the rail. Its card lands right of the rail and below the toggles. The tabs are click targets inside the strip, so a tab press switches panels instead of closing the open one.

To keep every panel the same size, the notch finds each hidden rail widget's `KeyboardPanel`, binds its `contentWidth` and `contentHeight`, and moves the content's loader into a Flickable when the panel does not scroll on its own. This is the one place HypeShell relies on Omarchy's internal structure rather than a documented member. See [Omarchy dependencies](omarchy-dependencies.md#keyboardpanel-internals).

## Launcher and menu

Both are `menu`-kind plugins. The launcher is a card centred on the screen on the overlay layer, with the search row on top; Super+Space, the notch's Apps tab and the dock's apps button all open it. The menu grows up out of the bottom strip, after Carbon v1's layout. They are bound in `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + SPACE", "Apps", "omarchy-shell shell toggle hyperoot.launcher '{}'")
o.rebind("SUPER + ALT + SPACE", "Omarchy menu", "omarchy-shell shell toggle hyperoot.menu '{}'")
o.bind("SUPER + CTRL + SLASH", "HypeShell settings", "omarchy-shell shell toggle hyperoot.settings '{}'")
o.bind("SUPER + CTRL + UP", "Previous palette", "omarchy-shell hyperoot-island palette prev")
o.bind("SUPER + CTRL + DOWN", "Next palette", "omarchy-shell hyperoot-island palette next")
o.bind("SUPER + CTRL + ALT + LEFT", "Previous wallpaper", "omarchy-shell hyperoot-island wallpaper prev")
o.bind("SUPER + CTRL + ALT + RIGHT", "Next wallpaper", "omarchy-shell hyperoot-island wallpaper next")
```

Super+Ctrl+Left and Right are Omarchy's grouped-window focus, so the wallpaper switcher takes Super+Ctrl+Alt+Left and Right.

The launcher uses the app library Omarchy hands `menu` plugins (`shell.appLibrary`). The menu reads Omarchy's `default/omarchy/omarchy-menu.jsonc` and the user's `~/.config/omarchy/extensions/omarchy-menu.jsonc`. On a theme without `[notch]` and `[strip]`, both open Omarchy's own launcher or menu instead.

## Accent change

Applying an accent in HypeShell Settings takes under half a second and rebuilds no shell surface:

1. `apply-theme.sh` writes `settings.toml` and rebuilds `~/.config/omarchy/themes/cinder/`.
2. It takes Omarchy's theme-set lock (`$XDG_RUNTIME_DIR/omarchy-theme-set.lock`) and copies the built theme into Omarchy's staging folder `~/.local/state/omarchy/current/next-theme`.
3. It runs `omarchy-theme-set-templates`, which renders every app's colour files there.
4. It copies only changed files into `~/.local/state/omarchy/current/theme`, one at a time, so the folder never disappears.
5. It calls `omarchy-shell shell applyTheme` with the new colours and shell tokens.
6. It runs Omarchy's per-app retint commands: terminals, tmux, btop, Helix, icons and others in the foreground, and GTK, Qt, browser and editors detached. Hyprland reloads only if `hyprland.lua` changed.

If a theme switch is already running, it falls back to `omarchy-theme-refresh`.

## Files outside the repository

| Path | Written by | Holds |
| --- | --- | --- |
| `~/.config/omarchy/plugins/hyperoot.*` | `install-plugins.sh` | Installed plugin copies |
| `~/.config/omarchy/themes/cinder/` | `apply-theme.sh` | The built theme |
| `~/.local/share/hypershell/themes/cinder/` | `install-theme.sh` | Theme defaults |
| `~/.config/hypershell/settings.toml` | `apply-theme.sh` | User's accent and palette |
| `~/.local/state/hypershell/wallpapers.json` | `wallpapers.sh` | The last wallpaper picked for each palette |
| `~/.local/state/hypershell/backgrounds/<theme>-<palette>/` | `wallpapers.sh` | A wallpaper drawn from a palette that has none |
| `~/.config/omarchy/shell.json` | `omarchy bar use`, `omarchy plugin enable` | `bar.id = hyperoot.bar`, `bar.layout`, enabled plugins, `dock.visibility = off` |
| `~/.config/hypr/bindings.lua` | the user | The seven key bindings above |
| `~/.local/state/hypershell/notifications.json` | Notch Bar | The Do Not Disturb hold, the user's own Do Not Disturb, hidden keys and the list's clear time |
| `~/.local/state/hypershell/glass` | nothing yet | Glass mode flag |
