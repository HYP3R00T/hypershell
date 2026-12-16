# Notch Launcher

Notch Launcher is an app launcher built as an Omarchy plugin (kind `menu`). It opens as a card in the middle of the screen, where Omarchy's menu opens: the frame's black, rounded like the windows, with a hairline edge, fading and settling in. A click outside or Esc closes it. Right-click an app for "Pin to dock" or "Remove from dock", which run `omarchy dock pin|unpin`, the list Bar Dock shows. Super+Space, the [Notch Bar](../hyperoot.bar/)'s Apps tab and Bar Dock's apps button all open this one card. It opens on the whole app grid with the search box taking the keyboard. Typing filters the grid and highlights the first match; Enter launches the highlighted app; the arrow keys move the highlight round the grid and Tab/Shift+Tab step through it, all without leaving the search box. Esc clears the search, then closes. The × in the search box clears it.

## What it does

- **Opening.** Run `omarchy-shell shell toggle hyperoot.launcher '{}'`. The payload can also be `{"query":"ze"}` to start with a search; `{"all":true}` is accepted and is the same as `{}`.
- **Keys.** Arrow keys move through the results and stop at the ends. Enter launches the selected app. Escape clears the search, then leaves "All apps", then closes.
- **Mouse.** Moving the pointer over a result selects it, and clicking launches it. Clicking outside the card closes it.
- **Apps.** The app list, search, icons and launching all come from Omarchy's app library, which Omarchy hands to `menu` plugins. An app therefore starts exactly as it does from Omarchy's own grid.
- **Other themes.** On a theme with no `[notch]` and `[strip]` in `hypershell.toml`, it opens Omarchy's own app grid instead.
- **Layer.** Its layer namespace is `hyperoot-launcher`.

The layout uses v1's measures: a 360 px card that widens to 592 px with results, five columns of 115 px, 28 px icons and a 40 px search row. Omarchy's app grid also shows app versions. Notch Launcher doesn't, because the plugin API doesn't provide them.

## Install

```sh
./scripts/install-plugins.sh hyperoot.launcher
omarchy plugin enable hyperoot.launcher
```

To bind it to a key, add this to `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + SPACE", "Apps", "omarchy-shell shell toggle hyperoot.launcher '{}'")
```

## Settings

None of its own. It draws only while the theme's `hypershell.toml` enables `[notch]` and `[strip]`.

## Relies on

The `menu` plugin kind and Omarchy's app library (`shell.appLibrary`). See [Omarchy dependencies](../../docs/omarchy-dependencies.md#app-library).
