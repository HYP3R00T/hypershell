# Omarchy dependencies

This is every Omarchy behaviour HypeShell relies on, where it lives in Omarchy, what breaks if it changes, and how to check it. Hand this file to an agent when something stops working after `omarchy update`. [Maintenance](maintenance.md) is the step-by-step check that walks through it.

Last checked on 2026-12-16 against Omarchy 4.6.1-1, Hyprland 0.57.2-12.1, Quickshell 0.3.2.r7.g2b4501a-15, one 1920 × 1080 monitor. Omarchy's shell lives in `/usr/share/omarchy/shell` (`$OMARCHY_PATH/shell`).

Each entry is marked:

- **Documented:** a plugin API or command Omarchy documents for third parties. A change is unlikely and would come with notes.
- **Internal:** Omarchy's own structure that HypeShell reads or binds. It can change in any update without notice.

## Plugin host

### Plugin kinds and manifests

- **Status:** Documented.
- **Where:** `services/PluginRegistry.qml`; `omarchy plugin validate`.
- **Used by:** every plugin. `bar` (Notch Bar), `service` (Screen Frame), `menu` (launcher, menu), `panel` (Settings), `bar-widget` (Bar Dock).
- **Breaks if it changes:** a plugin stops loading; `omarchy plugin validate` fails.
- **Check:** `for d in ~/.config/omarchy/plugins/hyperoot.*; do omarchy plugin validate "$d"; done`

### Symlinked plugin folders are refused

- **Status:** Documented behaviour.
- **Used by:** `scripts/install-plugins.sh`, which copies with rsync for this reason.
- **Check:** none needed unless install switches to links.

### Shell commands

- **Status:** Documented.
- **Where:** `shell.qml` IPC handlers; `omarchy-shell`.
- **Used by:**
  - `omarchy-shell shell toggle|summon|hide <id> '<json>'`: the key bindings, the gear tab, the strip's menu button.
  - `omarchy-shell shell applyTheme <b64colors> <b64shell>` (`shell.qml`, `function applyTheme`): the live accent change.
  - `omarchy-shell shell reloadPlugins` and `omarchy restart shell`: after installs.
- **Breaks if it changes:** keys stop opening HypeShell surfaces; an accent change stops reaching the shell until a restart.
- **Check:** `omarchy-shell shell toggle hyperoot.settings '{}'` opens and closes Settings.

## Bar contract (Notch Bar)

### Bar selection and injected members

- **Status:** Documented.
- **Where:** `shell.qml` (`configureBar`), `services/Plugin*Api.qml`, `Ui/PluginBarApi.qml`.
- **Used by:** `Bar.qml`, `ScreenHost.qml`, `BarFacade.qml`.
- **What the host gives the bar:**
  - `shell`: a scoped `PluginShellApi`. `summon`, `hide`, `toggle`; `firstPartyServiceFor(id)` for five services (`omarchy.idle`, `omarchy.media`, `omarchy.nightlight`, `omarchy.notifications`, `omarchy.remote-session`); `pluginShellForBarEntry(owner, id)`, a service-less facade for one widget.
  - `barWidgetRegistry`: `{ id: { component, metadata } }` for every registered widget.
  - `barConfig`: a copy of `shell.json`'s `bar` subtree.
  - `manifest`, `pluginRegistry`, `omarchyPath`.
- **What the host reads back:** `position`, `barSize`, `barHidden`, `fontFamily`, `screenBarSizes`; `summonBarWidget(id)`, `hideBarWidget(id)`, `isBarWidgetOpen(id)`, `panelWidgetIdAt(section, index)`.
- **What a widget expects from its `bar`:** the members `Ui/PluginBarApi.qml` lists. Colours, `fontFamily`, `position`, `barSize`/`barSizeFor`, `run`, `requestPopout`/`releasePopout`/`activePopout`, `clickTargets` with `registerClickTarget`, `notePopoutCard`/`popoutCardFor`, `switchPanelFrom`, `moduleWidgets`, tooltips, `shell`.
- **Breaks if it changes:** the notch shows no widgets, panels open in the wrong place, or `omarchy-shell shell summon omarchy.audio` stops opening the control centre.
- **Check:** compare `Ui/PluginBarApi.qml` with `ScreenHost.qml` and `BarFacade.qml`; open each rail tab.

### Panel placement and click forwarding

- **Status:** Documented behaviour of `KeyboardPanel`.
- **Where:** `Ui/KeyboardPanel.qml`.
- **What HypeShell relies on:** a panel places its card beside the edge its widget's `bar.position` names, at `bar.barSizeFor(screen)` from that edge; while open, it forwards presses inside that bar strip to registered click targets and closes on any other press.
- **Breaks if it changes:** rail panels land outside the control centre, or clicking a tab closes the panel instead of switching.
- **Check:** open the control centre, click Audio, then Network: the card switches without closing.

### KeyboardPanel internals

In glass mode the notch finds each rail panel's card, KeyboardPanel's `BorderSurface` child (`id: card`, the child with `borderSpec`, `radius`, `padding` and `color`), and rebinds its `color` to `Commons.Color.popups.background` at the glass alpha. If the card is renamed or stops being a direct `BorderSurface`, the panels go back to solid.

- **Status:** Internal. The most fragile dependency.
- **Where:** `Ui/KeyboardPanel.qml`: `property int contentWidth`, `property int contentHeight`, `function ensureContent()`, `readonly property Item loadedContent: contentLoader.item`, the `contentHolder` item that holds the loader.
- **Used by:** `NotchWindow.qml`, `fitPanel()`, `keyboardPanelOf()`, `wrapContent()`, `scrollsItself()`.
- **What it does:** finds each hidden rail widget's `KeyboardPanel`, binds `contentWidth`/`contentHeight` to the space beside the rail, and reparents the content loader into a Flickable for panels that do not scroll on their own.
- **Breaks if it changes:** panels go back to their own sizes (the control centre's height jumps between tabs), tall panels overflow, or panels show empty.
- **Fallback:** remove the binding in `fitPanel()` and let the notch follow each card's size again, as before commit 9a07eb1.
- **Check:** open every rail tab; the card keeps one size and long panels scroll.

### Notifications service

- **Status:** Documented (`firstPartyServiceFor("omarchy.notifications")`).
- **Where:** `services/PluginFirstPartyServiceApi.qml`: `doNotDisturb`, `setDoNotDisturb(value)`. The proxy has no notification list.
- **Internal parts it also relies on:** Omarchy's store in `~/.local/state/omarchy/notifications/` (`history.json`, `live.json`, `quiet.json`) and its rows (`key`, `ts`, `app`, `appIcon`, `glyph`, `summary`, `body`, `expireTimeout`, `closed_reason`). Under Do Not Disturb, `plugins/notifications/Service.qml` records a new notification straight to history with `closed_reason: "silenced"` (`Delivery.quietReason`), unless `Delivery.isEphemeral` drops it.
- **Used by:** `NotifyHub.qml`. While `[corner]` is on, it holds Do Not Disturb on and hands each new "silenced" entry to `CornerWindow.qml`, which slides it out of the top-right corner. The user's own setting is kept in `~/.local/state/hypershell/notifications.json` and given back when the hub stops, or after a restart in the middle.
- **Known limit:** transient notifications and app "notify-send" are ephemeral and dropped under Do Not Disturb, so they never show. Critical `notify-send` and `omarchy-action` bypass quiet: `NotifyHub` sees them in `live.json`, dismisses each with `omarchy-shell notifications dismiss <summary>` (the plugin proxy offers no per-toast close), and takes the row from `history.json` (reason `dismissed`) by key. It runs an action row's `execArgv` on click under the same structural rules as Omarchy's `Security.parseExecArgv`. Breaks if `live.json`, the `dismiss` IPC or the `execArgv` field change: the toast stays Omarchy's. Sticky toasts and verification codes stay Omarchy's.
- **Breaks if it changes:** nothing slides out of the corner (the history format or reason changed), or every notification is lost (the hold works but history is not written).
- **Fallback:** set `[corner] enabled = false` in the theme; Omarchy's own toasts come back.
- **Check:** `notify-send -a test hello` slides out of the top-right corner and not as a toast; `jq .dnd ~/.local/state/omarchy/notifications/quiet.json` is `true`; switching to another theme sets it back to the user's choice.

### Widgets the notch hosts

- **Status:** Documented widget ids, internal look.
- **Used by:** the rail (`tabOrder` and `knownTabs` in `NotchWindow.qml`) and the header (`headerIds`: `omarchy.camera`, `omarchy.system-update`, `omarchy.keyboard-layout`). The ids are `omarchy.agents`, `omarchy.audio`, `omarchy.monitor`, `omarchy.network`, `omarchy.bluetooth`, `omarchy.power`, `omarchy.weather`, `omarchy.clock`, and others in `bar.layout`.
- **Breaks if it changes:** a renamed widget disappears from the rail.
- **Check:** `jq '.bar.layout' ~/.config/omarchy/shell.json` against the rail.

## Launcher and menu

### App library

- **Status:** Documented for `menu` plugins.
- **Where:** `services/PluginAppLibraryApi.qml`: `sortedEntries(query)`, `launch(id, name)`, `entryName(entry)`, `iconSource(icon)`, `refreshIcons()`.
- **Used by:** `hyperoot.launcher/Launcher.qml`.
- **Breaks if it changes:** the launcher is empty or apps don't start.
- **Check:** Super+Space, type a few letters, Enter.

### Menu definition

- **Status:** Documented file format.
- **Where:** `$OMARCHY_PATH/default/omarchy/omarchy-menu.jsonc` and `~/.config/omarchy/extensions/omarchy-menu.jsonc`.
- **Used by:** `hyperoot.menu/Menu.qml`, `MenuModel.js`. It runs `when`, `checked` and `disabled` guards in one shell and actions through `bash -lc`. Rows backed by the shell's row providers (fonts, languages, kernels, snapshots) open in Omarchy's own menu via `omarchy-menu <route>`.
- **Breaks if it changes:** missing sections, rows that do nothing.
- **Check:** Super+Alt+Space, walk each section, search "theme".

## Theme pipeline

### Theme layout and staging

- **Status:** Internal paths, documented commands.
- **Where:** `omarchy-theme-set` (`/usr/share/omarchy/bin/`). It copies the theme folder to `~/.local/state/omarchy/current/next-theme`, runs `omarchy-theme-set-templates`, swaps `next-theme` into `current/theme`, writes `theme.generation`, calls `applyTheme`, then runs retint commands. Its lock is `${XDG_RUNTIME_DIR}/omarchy-theme-set.lock` (`flock 9`).
- **Used by:** `hyperoot.settings/bin/apply-theme.sh` (`live_update`), which repeats those steps with the lock held but copies changed files instead of swapping the folder.
- **Breaks if it changes:** an accent change no longer shows, or falls back to `omarchy-theme-refresh` every time (the notch flickers once).
- **Check:** `plugins/hyperoot.settings/bin/apply-theme.sh --set accent=#98b5d3 cinder`, then `grep 8fa8c4 ~/.local/state/omarchy/current/theme/kitty.conf`; reset with `--unset accent`.

### Retint commands

- **Status:** Internal command names.
- **Where:** `/usr/share/omarchy/bin/omarchy-theme-set-*` and `omarchy-restart-*`.
- **Used by:** `apply-theme.sh`, which lists them by name. A renamed or removed command is skipped silently (`command -v`), so that app just stops following the accent.
- **Check:** `ls /usr/share/omarchy/bin/omarchy-theme-set-* /usr/share/omarchy/bin/omarchy-restart-*` against the list in `apply-theme.sh`.

### Staged theme files and colours

- **Status:** Internal.
- **Where:** `Commons/Color.qml` reads `~/.local/state/omarchy/current/theme` (`currentThemePath`), `colors.toml` and `shell.toml`; Omarchy bumps `theme.generation` on each change.
- **Used by:** every plugin's `ThemeConfig.js` and `SteadyFile.qml`, which read `hypershell.toml` and `colors.toml` from the staged theme and re-read them when `theme.generation` changes. `SteadyFile` ignores the brief empty read while Omarchy swaps the folder; without it the notch rebuilds as a plain bar for a moment on every theme switch.
- **Breaks if it changes:** the frame or notch stays off on Cinder, or does not follow a theme switch.
- **Check:** `omarchy theme set vantablack`, then `omarchy theme set cinder`: the notch becomes a plain bar and comes back.

### No per-user colours override

- **Status:** Documented absence.
- **What it means:** `~/.config/omarchy/shell.toml` only layers shell tokens over every theme; user templates in `~/.config/omarchy/themed/` cannot replace a file the theme ships. That is why the accent is applied by building the theme folder. If Omarchy adds a supported user override, `apply-theme.sh` could be replaced by it.

### Theme install drops Lua

- **Status:** Documented behaviour of `omarchy theme install` (Git install).
- **What it means:** a Git install removes every `*.lua`, so Cinder's `hyprland.lua` would be lost. Install Cinder only with `mise run install-theme cinder`.

## Hyprland and key bindings

### Bindings file

- **Status:** Documented user file.
- **Where:** `~/.config/hypr/bindings.lua`, with Omarchy's `o.bind` and `o.rebind` helpers.
- **Used by:** Super+Space (launcher), Super+Alt+Space (menu), Super+Ctrl+/ (Settings), Super+Ctrl+Up/Down (palettes), Super+Ctrl+Alt+Left/Right (wallpapers). `o.rebind` replaces Omarchy's default for that key.
- **Breaks if it changes:** keys fall back to Omarchy's launcher and menu.
- **Check:** `hyprctl configerrors` is empty; `hyprctl binds -j | jq -r '.[] | select(.arg | test("hyperoot")) | .description'` lists the seven.

### Workspace focus

- **Status:** Documented Hyprland Lua dispatch.
- **Used by:** the workspace pills: `hyprctl dispatch 'hl.dsp.focus({ workspace = "<id>" })'`.
- **Check:** click a pill.

### Dynamic Workspaces order (optional)

- **Status:** Public functions of Rajesh's own Dynamic Workspaces plugin (`hyperoot.workspaces`), not Omarchy's. Used only when its `backend.lua` is loaded in Hyprland.
- **Used by:** the workspace pills: `hyprctl repl 'return o.dynamic_workspace_model("<monitor>")'` for the order (a JSON array of `{ key, active, occupied }`), and `o.focus_dynamic_workspace(<monitor>, <key>)` for a click, refreshed on Hyprland's workspace and window events.
- **Check:** walk workspaces with Super+Down; the active pill moves one place right each time.
- **Fallback:** if the call fails or returns nothing, the pills show the monitor's workspaces in ID order and a click uses the plain focus dispatch above.

### Layer rules and exclusive zones

- **Status:** Hyprland behaviour.
- **Used by:** the frame's reserve strips (exclusive zones on the overlay layer), the blur rule for `^hyperoot-.+$` in `themes/cinder/hyprland.lua`. Layer rule fields come from `HL.LayerRuleSpec` in `/usr/share/hypr/stubs/hl.meta.lua`.
- **Check:** windows tile inside the frame with a 16 px gap; `hyprctl configerrors` is empty.

### Clicks on layers and keyboard interactivity

- **Status:** Hyprland behaviour, observed with Hyprland 0.57 and `input:follow_mouse = 1`.
- **What happens:** a click on a layer surface whose keyboard interactivity is `none` makes Hyprland refocus the window under the pointer. In the scrolling layout the neighbouring windows sit just past the screen's left and right edges, under the corners, so a click on a corner focused that window and scrolled to it. A layer with `on_demand` takes the keyboard on a click instead, but with `follow_mouse` it also takes it on hover.
- **Used by:** `CornerWindow.qml` and `ClipboardCorner.qml` are `OnDemand` whenever they show (so a click stays on them; hovering them holds the keyboard until the pointer leaves). The notch is `None` while only the hover island shows, because the window under it is the focused one anyway; it is `OnDemand` once a card or the control centre is open.
- **Breaks if it changes:** clicks on a corner scroll to a side window again, or hovering the notch takes the keyboard.
- **Check:** with a window off each screen edge, click the clipboard pill and a notification: `hyprctl activewindow` stays the same. Hover the notch: `omarchy-shell hyperoot-island state` shows `"keyboard":false`.

## Tray widget internals

- **Status:** internal, no contract. Omarchy's `omarchy.tray` (`shell/plugins/bar/widgets/Tray.qml`) expands on hover and has no setting for a click.
- **Used by:** `StripTrayClick.qml` in the bottom strip. At runtime it finds the tray's chevron (the `BarIconButton` whose glyph is U+F053 or U+F054, with a `textRotation` property), disables the `HoverHandler` beside it, binds `textRotation` to the widget's `expanded`, and lays a MouseArea over the chevron that toggles `expanded` (left) or `managePopupOpen` (right). No Omarchy file is changed.
- **Breaks if it changes:** if the chevron can't be found, `omarchy-shell hyperoot-tray state` reports `attached: false` and the tray keeps Omarchy's hover behaviour. If `expanded` or `managePopupOpen` are renamed, clicks stop working.
- **Check:** `omarchy-shell hyperoot-tray state` says `attached: true`; `omarchy-shell hyperoot-tray toggle` expands the tray with the arrow flipped, and hovering the arrow does not.

## Browser colour

- **Status:** Omarchy's template rule plus its browser policy command.
- **Used by:** `apply-theme.sh` writes the built theme's `chromium.theme` (`r,g,b` of `darker_background`). `omarchy-theme-set-templates` renders a template only when the theme does not ship that file, and `omarchy-theme-set-browser` turns it into the `BrowserThemeColor` policy in `/etc/<browser>/policies/managed/color.json`.
- **Breaks if it changes:** the browser goes back to Omarchy's lighter `background` seed.
- **Check:** `cat ~/.local/state/omarchy/current/theme/chromium.theme` matches `darker_background`; `jq .BrowserThemeColor /etc/brave/policies/managed/color.json` is the same colour.

## Stock theme backgrounds

- **Status:** Omarchy's installed files, read in place.
- **Used by:** `wallpapers.sh`. A palette whose `palettes/index.json` entry names `backgrounds` (`tokyo-night`, `nord`, `catppuccin`, `gruvbox`, `rose-pine`, `everforest`, `kanagawa`) lists the images in `$OMARCHY_PATH/themes/<name>/backgrounds/` (top level only; `intros/` and `loops/` are skipped). Nothing is copied into the repository or the theme.
- **Breaks if it changes:** that palette's set falls back to the user's folder, then to a generated wallpaper.
- **Check:** `~/.config/omarchy/plugins/hyperoot.settings/bin/wallpapers.sh list cinder` with the Nord palette lists `/usr/share/omarchy/themes/nord/backgrounds/*`.

## Radio lists

- **Status:** Quickshell API plus documented Omarchy commands.
- **Used by:** `IslandRadioCard.qml`. Wi-Fi: `WifiDevice.networks` (`name`, `connected`, `known`, `security`, `signalStrength`) and `scannerEnabled`, which it turns on while the list is open and off after. Bluetooth: `Bluetooth.devices` (`name`, `address`, `connected`, `paired`, `bonded`, `trusted`, `batteryAvailable`, `battery`) and `defaultAdapter.discovering`.
- **Breaks if it changes:** empty lists, or a join that does nothing. Omarchy's network panel (`plugins/panels/network/Panel.qml`, `wifiConnectCommand`) shows the current command form.
- **Check:** `omarchy-shell hyperoot-island wifi` lists the same networks as `nmcli -t -f SSID dev wifi list`; `omarchy-shell hyperoot-island close`.

## Clipboard history

- **Status:** documented Omarchy commands and one Omarchy state file.
- **Used by:** `ClipboardList.qml` reads `~/.local/state/omarchy/clipboard-history.json` (an array, newest first, of `{type: "text", text}` and `{type: "image", path, mime}`), the file Omarchy's clipboard manager keeps, and copies an entry with `omarchy-clipboard-paste-text --copy-only --history-index N` or `omarchy-clipboard-paste-file --copy-only MIME PATH`, as that manager does.
- **Breaks if it changes:** an empty clipboard history, or a click that copies nothing.
- **Check:** `omarchy-shell hyperoot-clipboard toggle`: the history lists what `jq '.[0:3]' ~/.local/state/omarchy/clipboard-history.json` shows.

## Quickshell modules

- **Status:** Quickshell API, shipped with Omarchy.
- **Used by:** `Quickshell.Hyprland` (workspaces, monitors), `Quickshell.Wayland` (layer windows), `Quickshell.Services.Pipewire`, `Quickshell.Services.UPower`, `Quickshell.Services.Mpris`, `Quickshell.Networking` (signal glyph: `Networking.devices`, `DeviceType.Wifi`/`Wired`, `network.signalStrength` from 0 to 1; the island's Wi-Fi button: `Networking.wifiEnabled`), `Quickshell.Bluetooth` (the island's Bluetooth button: `Bluetooth.defaultAdapter.enabled`). MPRIS does not push the play position, so the island calls `player.positionChanged()` once a second while it shows a playing track.
- **Breaks if it changes:** QML errors naming the module in the shell log.
- **Check:** `qs log -p /usr/share/omarchy/shell | grep -i hyperoot`.

## Other Omarchy commands

| Command | Used by | For |
| --- | --- | --- |
| `omarchy-hyprland-workspace-layout-current` | Notch Bar | The layout glyph |
| `omarchy-system-lock`, `omarchy-system logout\|reboot\|shutdown`, `systemctl suspend` | Power card | The same commands as the `system.*` rows of `omarchy-menu.jsonc`. Suspend shows only when `! omarchy-toggle-enabled suspend-off && ! omarchy-sleep-disabled`, Omarchy's own guard. |
| `omarchy-capture-screenrecording`, `omarchy-reminder` | Notch Bar toggles | Screen recording, reminders |
| `omarchy-menu-timezone` | Notch Bar strip date | Middle click |
| `omarchy-network-wifi on\|off\|connect\|disconnect\|forget`, `omarchy-bluetooth on\|off\|connect\|pair\|disconnect\|forget` | Notch Bar island and its lists | Switches and row actions. `connect --password-stdin [--interface IF] -- SSID` reads the password from stdin. |
| `omarchy-launch-tui`, `uwsm-app -- gtk-launch` | Bar Dock | Launching apps |
| `omarchy-theme-bg-set <file>` | `wallpapers.sh` | Applies a wallpaper; the current one is `~/.local/state/omarchy/current/background`. |
| `omarchy-theme-bg-generate <theme-dir>` | `wallpapers.sh` | Draws `backgrounds/omarchy.png` from a `colors.toml` (background and accent) for a palette with no wallpapers of its own. If it goes, such a palette keeps the wallpaper it had. |
| `omarchy-theme-set-herdr-app [--activate]` | `apply-theme.sh`; once by hand | Writes Herdr's `omarchy` theme; `--activate` selects it in the app, after which it follows every palette. |
| `omarchy dock pinned|pin|unpin` | Bar Dock | Pins |
| `omarchy-theme-refresh` | apply-theme.sh | Fallback |
| `omarchy-hyprland-window-transparency [opaque\|transparent\|glassy]` | `glass.sh` | Glass mode's windows. `glassy` copies Omarchy's `default/hypr/toggles/window-glassy.lua` (every window at 0.75, blur on, blur rules for `omarchy-*` layers) into `~/.local/state/omarchy/toggles/hypr/`, writes blur requests into terminal and GTK theme files, and reloads Hyprland. With no argument it prints the mode. |
| `o.window`, `hl.config`, `hl.layer_rule` in `glass.lua` | `~/.config/hypr/hyprland.lua` | Loaded after `require("default.hypr.toggles")` so its window opacity and blur win over the Glassy toggle file. Relies on Omarchy's hyprland.lua loading toggles before the user's trailing lines. |
| `omarchy-hyprland-workspace-layout-toggle`, `omarchy-toggle-screensaver`, `omarchy-toggle-enabled screensaver-off` | Island toggles | Layout, screensaver |

`hyperoot.dock/DockModel.js` is copied from Omarchy 4.6.1's `shell/plugins/dock/DockModel.js`, because plugins cannot reach the dock service. Refresh it when Omarchy changes how it groups windows.
