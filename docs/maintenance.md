# Maintenance after an Omarchy update

Run this after every `omarchy update`, or when part of Cinder stops working. Each step names the [Omarchy dependency](omarchy-dependencies.md) it checks. Fix what fails in HypeShell's own files; never patch `/usr/share/omarchy`.

## 1. Record what changed

```sh
pacman -Q omarchy hyprland quickshell 2>/dev/null
hyprctl version | head -1
```

Compare with the versions at the top of [Omarchy dependencies](omarchy-dependencies.md). If Omarchy's shell changed, list what moved in the files HypeShell relies on:

```sh
cd /usr/share/omarchy/shell
ls -l Ui/KeyboardPanel.qml Ui/PluginBarApi.qml services/Plugin*Api.qml shell.qml Commons/Color.qml
```

## 2. Reinstall and look at the log

```sh
cd ~/Projects/hypershell-cinder
mise run install-plugins
mise run install-theme cinder
hyprctl configerrors
qs log -p /usr/share/omarchy/shell 2>&1 | grep -iE "warn|error" | grep -i hyperoot
```

The config errors must be empty. Any log line naming a `hyperoot.*` file points at the plugin and line to fix.

## 3. Check each surface

| Check | Expect | Dependency |
| --- | --- | --- |
| `hyprctl layers -j \| grep -o 'hyperoot-[a-z-]*' \| sort -u` | `hyperoot-frame`, `hyperoot-frame-reserve`, `hyperoot-notch`, `hyperoot-strip`, `hyperoot-notification-corner`, `hyperoot-clipboard-corner` | Plugin kinds, bar contract |
| Look at the top of the screen | Pills, rolling clock, signal, battery in the notch | Quickshell modules |
| Hover the notch, then move onto the island | The island shows the date, the playing track and the quick toggles, and stays open while the pointer is anywhere on it | Quickshell modules |
| Super+Ctrl+G twice | Glass: frame, notch, strip and windows see-through and blurred, no darker overlaps; then solid again and `omarchy-hyprland-window-transparency` back to its old mode | Omarchy Glassy windows, layer blur |
| Glass on: compare the bottom strip with the side frame at the bottom corners, and the notification corner, clipboard and calendar open against the frame; drag the Opacity and Blur sliders on the Settings page; open Agents | One even surface with no edge; each slider changes the frame, notch, panels and windows live; the Agents card is glass, one gap from the rail | Layer blur, `glass.lua`, KeyboardPanel card |
| `hyprctl dispatch 'hl.dsp.cursor.move({ x = 960, y = 100 })'`, then `omarchy-shell hyperoot-island state` | `"hovered":true` and a height above 30; move the pointer away and it reads `false` | Quickshell modules |
| `omarchy-shell hyperoot-island power`, then `close` | Lock, Suspend, Log out, Restart, Shut down (do not click them) | Power card |
| Super+Ctrl+Down twice, Enter; then Super+Ctrl+Up back and Enter | The palette strip steps, Enter changes the whole desktop's colours, `shell.toml` hexes in `~/.config/omarchy/themes/cinder/` follow | Theme build, bindings |
| Rest the pointer in the top-left corner, then click the pill | Hover shows only the clipboard icon; the click shows the history, and a click on an entry puts it on the clipboard (`wl-paste`) | Clipboard history |
| Super+Ctrl+Down to Nord, Enter | Terminals, Herdr, btop and the shell turn Nord; the wallpaper becomes one of Omarchy's Nord backgrounds | Theme build, stock backgrounds |
| Super+Ctrl+Alt+Right | The current palette's wallpaper strip; Enter applies with Omarchy's transition | `omarchy-theme-bg-set` |
| `omarchy-shell hyperoot-island wifi`, then `bluetooth`, then `close` | The island lists networks, then devices, then closes | Radio lists |
| `omarchy-shell shell summon omarchy.audio '{}'` | Control centre opens on Audio | Shell commands, bar contract |
| Click each rail tab | Card keeps one size; long panels scroll | KeyboardPanel internals |
| `omarchy-shell hyperoot-island page home`, then `appearance`, `apps`, `power`, `settings`, then `page ""` | Each page beside the rail; an Omarchy panel open before closes | Panel placement |
| Click the Audio tab, then the Appearance tab | Audio's panel, then Appearance; the control centre stays open | Panel placement, click forwarding |
| Super+Space, type, Enter | Launcher finds and starts the app | App library, bindings |
| `omarchy-notification-send --urgency critical "Test" "Click" --exec true` | Slides out of the top-right corner (not an Omarchy toast) and stays in its list with a close button | Notifications, toast takeover |
| Look at the bottom strip's dock | A dot under each open app, a wider one under the focused app, a divider before open apps that aren't pinned | Dock service, `omarchy dock pinned` |
| `omarchy-shell hyperoot-tray state`, then `toggle` twice | `attached: true`; the tray expands with the arrow flipped, then collapses; hovering the arrow changes nothing | Tray widget internals |
| `omarchy-shell hyperoot-island page apps`; the dock's apps button | The same launcher, on its full grid | Plugin host |
| Super+Alt+Space, search "theme" | Menu opens with results | Menu definition |
| Super+Ctrl+/ | Settings opens | Shell commands |
| `notify-send -a test "Hello" "From the corner"` | It slides out of the top-right corner for 6 s, not as a toast; `jq .dnd ~/.local/state/omarchy/notifications/quiet.json` is `true` | Notifications service |
| `omarchy-shell hyperoot-notifications toggle` twice | The recent list pins, then closes | Notifications service |
| `omarchy theme set vantablack`, then `omarchy theme set cinder` | Plain bar, no frame; then the notch returns without a restart | Staged theme files |

## 4. Check the accent pipeline

```sh
B=plugins/hyperoot.settings/bin/apply-theme.sh
$B --set accent=#98b5d3 cinder
grep -c 8fa8c4 ~/.local/state/omarchy/current/theme/kitty.conf
$B --unset accent cinder
```

The count must be at least 1, the notch must not rebuild, and the shell's process id must not change (`pgrep -f 'qs.*omarchy/shell'`). If the notch flickered, `live_update` failed and the script fell back to `omarchy-theme-refresh`. Then compare `apply-theme.sh`'s `live_update` with `omarchy-theme-set` (staging path, lock, template step, `applyTheme` call). Compare its retint list with `ls /usr/share/omarchy/bin/omarchy-theme-set-*`.

## 5. Fix, then record

- Change only HypeShell files. If a fix is impossible without Omarchy's help, use the fallback listed in the dependency entry and note it.
- Update the "Last checked" line and any changed entry in [Omarchy dependencies](omarchy-dependencies.md) in the same commit as the fix.
- Add a line to [decisions](decisions.md) if the fix changes behaviour the user sees.

## Roll back

| What | How |
| --- | --- |
| Return to Omarchy's bar | `omarchy bar reset` |
| Turn the frame off | `omarchy plugin disable hyperoot.frame` |
| Return to Omarchy's launcher and menu keys | Remove the seven `hyperoot` lines from `~/.config/hypr/bindings.lua`. Backups are in `~/.local/state/hypershell/bindings-backup-*/`. |
| Drop the user's accent | `plugins/hyperoot.settings/bin/apply-theme.sh --unset accent cinder` |
| Leave Cinder | `omarchy theme set <another theme>`; every `hyperoot.*` surface turns off or becomes a plain bar |
| Restore Omarchy's World Clock in the bar | Add `omarchy.elsewhen` back to `bar.layout`. A backup is `~/.config/omarchy/shell.json.bak.20261216-193150-elsewhen`. |
