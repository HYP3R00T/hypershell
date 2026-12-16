# Cinder

A frame-style Omarchy theme: pure black and neutral grey surfaces, a neutral light-grey accent that [HypeShell Settings](../../plugins/hyperoot.settings/) can change, rounded windows inside an even gap, and a notch in the frame colour that is the bar.

The screen frame comes from the [hyperoot.frame](../../plugins/hyperoot.frame/) plugin and the notch, which is the bar, from [hyperoot.bar](../../plugins/hyperoot.bar/). Both draw the Cinder look only while a theme with a [hypershell.toml](hypershell.toml) is active; on other themes the bar is a plain bar. The notch bar also draws Carbon v1's bottom strip, and its notification corner, which new notifications slide out of. See the [architecture](../../docs/architecture.md).

## Install

Install it with the user's settings applied, then switch to it:

```sh
mise run install-theme cinder
omarchy theme set cinder
```

The install script copies this folder to `~/.local/share/hypershell/themes/cinder` as the theme's defaults. It then builds `~/.config/omarchy/themes/cinder` from those defaults and the choices in `~/.config/hypershell/settings.toml`. Rerun it after editing the theme. Lines in `shell.toml` marked `# accent` follow the chosen accent. See [HypeShell Settings](../../plugins/hyperoot.settings/).

Install the plugins with `mise run install-plugins`, then `omarchy plugin enable hyperoot.frame` and `omarchy bar use hyperoot.bar`. The control centre shows the widgets in `bar.layout` of `~/.config/omarchy/shell.json`. Keep the Omarchy corner and gap toggles off. [Decisions](../../docs/decisions.md#personal-settings-that-fight-the-theme) lists personal settings that override the theme.

## Wallpapers

`backgrounds/` holds Cinder Black's two wallpapers by Ismail Inceoglu (Seven-teenth); see [the credits](backgrounds/CREDITS.md). Omarchy shows the first when the theme is set, and HypeShell Settings' `wallpapers.sh` lists both as the default palette's set, after any in `~/.config/omarchy/backgrounds/cinder/`. Other palettes bring their own sets.

## Settings

| File | Holds |
| --- | --- |
| `colors.toml` | The default palette; `accent` is overridden by HypeShell Settings. `surface_border` is HypeShell's own key, for the surface borders in `shell.toml` |
| `palettes/` | Eight more palettes (`<name>.toml`, the `colors.toml` keys each sets) and `index.json`, the list with five swatches each, read by HypeShell Settings and the notch's palette switcher |
| `shell.toml` | Omarchy shell surface styles; lines marked `# accent` follow the accent |
| `hyprland.lua` | Rounding 12, gaps 6 and 16, 1 px borders, the glass blur rule |
| `hypershell.toml` | Which HypeShell surfaces draw: `[frame]`, `[notch]`, `[strip]`, `[corner]`, `[clipboard]`, `[glass]` |

## Relies on

Omarchy's theme pipeline and staged theme files. Install it only with `mise run install-theme`, because `omarchy theme install` drops `*.lua`. See [Omarchy dependencies](../../docs/omarchy-dependencies.md#theme-pipeline).
