# Bar Dock

Bar Dock is an Omarchy bar widget that puts the dock inside the bar. It shows an apps button, then your pinned apps, then any other running apps, using the same pins as Omarchy's own dock.

## Behavior

- Left click focuses the app's window, cycling through its windows on repeated clicks, or launches it when nothing is open.
- Middle click always opens a new window.
- Right click opens a small menu: open or new window, keep in or remove from the dock, and quit.
- A dot under an icon means the app is open; a wider bar marks the focused app. Pinned apps that are not open are dimmed.
- The apps button opens Omarchy's app grid (`omarchy-shell omarchy.dock apps`).

The widget stores nothing of its own. Pins are read with `omarchy dock pinned` and changed with `omarchy dock pin` and `omarchy dock unpin`, so they stay in `dock.pinned` in `~/.config/omarchy/shell.json`. Apps are launched the way Omarchy's launcher does it (`uwsm-app -- gtk-launch`, or `omarchy-launch-tui` for terminal apps). Windows are grouped into apps by `DockModel.js`, copied unchanged from Omarchy 4.6.1 because third-party plugins cannot reach the dock service.

## Install

Copy the folder into Omarchy's plugin directory, then place the widget in the middle of the bar. Omarchy refuses a symlinked plugin folder, so copy it rather than linking it.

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

## Development

Copy the folder again after each edit, then check it:

```sh
omarchy plugin validate ~/.config/omarchy/plugins/hyperoot.dock
omarchy agent look plugin ~/.config/omarchy/plugins/hyperoot.dock
```

The running shell can keep an older compiled copy after an edit. Run `omarchy restart shell` if a change does not show.

The widget depends on Omarchy's bar widget API, `omarchy dock`, and Quickshell's Hyprland and desktop entry modules. It was tested against Omarchy 4.6.1. When Omarchy's dock changes how it groups windows, refresh `DockModel.js` from `$OMARCHY_PATH/shell/plugins/dock/DockModel.js`.

## License

MIT. `DockModel.js` carries the copyright and license notice of the Omarchy code it copies.
