# Bar Dock

Bar Dock is an Omarchy bar widget that puts the dock inside the bar. It shows an apps button, then your pinned apps, then any other running apps, using the same pins as Omarchy's own dock.

## What it does

- Left click focuses the app's window, cycling through its windows on repeated clicks, or launches it when nothing is open.
- Middle click always opens a new window.
- Right click opens a small menu: open or new window, keep in or remove from the dock, and quit.
- A dot under an icon means the app is open; a wider bar marks the focused app. A pinned app that is not open has no dot (hosts may also dim it).
- Open apps that aren't pinned follow the pinned ones, after a thin divider.
- Every open app window shows, even one whose desktop entry names the wrong window class (Consoles' entry says `Consoles`, its window says `@craft-agent/electron`). Such a window is matched to the entry whose `Exec` runs its program, or a program in the same folder (an AppImage's `AppRun`), read from `/proc/<pid>/exe`. A window no entry claims at all still shows, under its own icon and its window title, without Open or Pin in its menu. Hidden (`NoDisplay`) entries and Omarchy's own unclaimed `org.omarchy.*` helpers stay out.
- Drag a pinned icon sideways to move it; the new order is saved with `omarchy dock pinned <ids…>` when you let go. A press also counts as a click, so dragging an open app focuses it first.
- A click anywhere else, or Esc, closes the right-click menu (Omarchy's popup card).
- The apps button opens HypeShell's [Notch Launcher](../hyperoot.launcher/) on its full grid when that plugin is installed, the same launcher Super+Space opens; otherwise Omarchy's app grid (`omarchy-shell omarchy.dock apps`).

The widget stores nothing of its own. Pins are read with `omarchy dock pinned` and changed with `omarchy dock pin` and `omarchy dock unpin`, so they stay in `dock.pinned` in `~/.config/omarchy/shell.json`. Apps are launched the way Omarchy's launcher does it (`uwsm-app -- gtk-launch`, or `omarchy-launch-tui` for terminal apps). Windows are grouped into apps by `DockModel.js`, copied from Omarchy 4.6.1 because third-party plugins cannot reach the dock service, with `isDockWindow` widened and `exeEntryId` added so no open window is left out.

## Install

On Cinder, the Notch Bar's bottom strip hosts it and `mise run install-plugins` installs it. On another bar, copy the folder into Omarchy's plugin directory, then place the widget in the middle of the bar. Omarchy refuses a symlinked plugin folder, so copy it rather than linking it.

```sh
rsync -a --delete plugins/hyperoot.dock/ ~/.config/omarchy/plugins/hyperoot.dock/
omarchy plugin validate ~/.config/omarchy/plugins/hyperoot.dock
omarchy bar put hyperoot.dock --section center
```

To use it instead of the stock dock, turn the stock dock off. Its service keeps running, so the app grid and its keybinding still work.

```sh
omarchy dock visibility off
```

Once the plugin lives in its own Git repository, `omarchy plugin add <git-url>` replaces the copy step.

## Settings

Set `appsButton` to `false` to hide the apps button:

```sh
omarchy bar set hyperoot.dock appsButton false --json
```

## Remove

Bring the stock dock back and take the plugin out. If an entry for `hyperoot.dock` is left in `bar.layout.center` of `~/.config/omarchy/shell.json`, delete it there.

```sh
omarchy dock visibility always
omarchy plugin disable hyperoot.dock
rm -r ~/.config/omarchy/plugins/hyperoot.dock
```

## Relies on

Omarchy's bar widget API, `omarchy dock`, and Quickshell's Hyprland and desktop entry modules. `DockModel.js` is copied from Omarchy 4.6.1; when Omarchy's dock changes how it groups windows, refresh it from `$OMARCHY_PATH/shell/plugins/dock/DockModel.js`. See [Omarchy dependencies](../../docs/omarchy-dependencies.md).

After an edit, copy the folder again, then run `omarchy plugin validate` and `omarchy agent look plugin` on it. Run `omarchy restart shell` if a change does not show.

## License

MIT. `DockModel.js` carries the copyright and license notice of the Omarchy code it copies.
