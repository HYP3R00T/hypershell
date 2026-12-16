# Screen Frame

Screen Frame is an Omarchy service plugin that draws a solid frame around the desktop: a ring on every edge the bar does not own, with rounded inner corners and concave corners where it meets the bar, so the bar and frame read as one piece around a rounded wallpaper window.

## What it does

- It draws only while the active theme ships a `hypershell.toml` with an enabled `[frame]` section (the [Cinder](../../themes/cinder/) theme does). It reads the staged copy at `~/.local/state/omarchy/current/theme/hypershell.toml` and reads it again on every theme switch, so a stock theme turns the frame off without a restart.
- For each screen, an invisible strip on each frame edge reserves `[frame] thickness` pixels, so Hyprland tiles windows inside the frame, and one click-through overlay (layer namespace `hyperoot-frame`) paints the ring. The overlay takes no input and no keyboard focus.
- The bar's edge and size come from Omarchy's plugin API, so a top, bottom or side bar all work. While the bar is hidden, the frame takes all four edges.
- The frame colour is the bar background (`Commons.Color.bar.background`) and the inner corner radius is Hyprland's rounding (`Style.cornerRadius`).
- The overlay hides on a screen showing a fullscreen window. Maximized windows keep the frame.
- While `~/.local/state/hypershell/glass` says `on` (glass mode, see HypeShell Settings' `glass.sh`), the frame draws nothing: with the notch bar on, the notch window paints the whole ring as one surface so its bands blur alike. Without the notch bar it uses the flag's alpha of its colour.

## Install

Omarchy refuses a symlinked plugin folder, so copy it, then enable it once:

```sh
mise run install-plugins
omarchy plugin enable hyperoot.frame
```

## Settings

`[frame]` in the theme's `hypershell.toml`:

```toml
[frame]
enabled = true
thickness = 8   # px on each edge the bar does not own
```

## Relies on

The `service` plugin kind, the bar's `position` and `screenBarSizes`, Hyprland exclusive zones on the overlay layer, and the staged theme files. See [Omarchy dependencies](../../docs/omarchy-dependencies.md).
