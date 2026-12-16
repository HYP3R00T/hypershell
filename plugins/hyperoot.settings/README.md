# HypeShell Settings

HypeShell Settings is a settings window for HypeShell themes, built as an Omarchy plugin (kind `panel`). Tabs are listed on the left and their options appear on the right. The first page, Appearance, sets the Cinder theme's accent colour and palette.

## What it does

### Opening it

- **Keyboard.** Super+Ctrl+/ opens it.
- **Notch.** The gear at the foot of the [Notch Bar](../hyperoot.bar/)'s tab rail opens it.
- **Command.** Run `omarchy-shell shell toggle hyperoot.settings '{}'`. Add `{"tab":"about"}` to open a given tab.

Escape or a click outside closes it. Tab and Shift+Tab switch tabs, and Ctrl+Enter applies.

### How a choice is applied

A choice on screen is pending until you press Apply. Applying runs [bin/apply-theme.sh](bin/apply-theme.sh), the only program that writes the user's choices:

1. It writes the choice to `~/.config/hypershell/settings.toml`, under a section named after the theme (`[cinder]`). This file holds only the user's choices.

2. It builds the theme that Omarchy applies, `~/.config/omarchy/themes/cinder`, from the theme's defaults in `~/.local/share/hypershell/themes/cinder` and those choices.
   - The accent replaces `accent` in `colors.toml` and every `shell.toml` value on a line marked `# accent`.
   - It writes `chromium.theme` from the palette's `darker_background`. Omarchy seeds Chromium-based browsers (Brave, Chromium, Chrome, Edge) from that one colour; its own template uses `background`, which left Brave's frame pale. Omarchy keeps a file the theme ships, so this one wins.
   - A palette other than `default` sets the `colors.toml` keys named in the theme's `palettes/<name>.toml`, and `shell.toml` follows it by value. Choosing a palette in the window also picks its accent; another accent can be picked after.

3. If Cinder is the current theme, it updates the running desktop in place, without re-applying the theme:
   - It renders the built theme with Omarchy's own template renderer, `omarchy-theme-set-templates`. It does this into Omarchy's staging folder while holding Omarchy's theme-set lock.
   - It copies over only the applied-theme files whose contents changed, one file at a time.
   - It gives the running shell its new palette through `omarchy-shell shell applyTheme`.
   - It runs the same per-app updates that `omarchy theme set` runs: terminals, btop, tmux, Helix, icons, and then GTK, Qt, browser and editors in the background.
   - Hyprland reloads only if its own file changed, which an accent never touches.

4. Each palette has its own wallpapers, and [bin/wallpapers.sh](bin/wallpapers.sh) keeps them. A palette change switches to that palette's last-picked wallpaper, or its first. A palette's set is the user's own folder (`~/.config/omarchy/backgrounds/cinder/` for Cinder Black, `~/.config/omarchy/backgrounds/cinder-<palette>/` for another), then for Cinder Black the theme's own `backgrounds/`, then Omarchy's stock backgrounds for the matching theme, read in place from `/usr/share/omarchy/themes/<name>/backgrounds/` (`backgrounds` in `palettes/index.json`). A palette with neither, such as Dracula, gets one drawn from its colours with Omarchy's own `omarchy-theme-bg-generate`, redrawn on every accent change. The last pick per palette is in `~/.local/state/hypershell/wallpapers.json`.

   An accent change takes under half a second. The shell keeps running, and nothing in the notch, frame or strip is rebuilt. A full `omarchy-theme-refresh` is only the fallback, when a theme switch is already in progress.

Glass mode is the switch at the foot of Appearance. It applies at once, not with Apply: [bin/glass.sh](bin/glass.sh) `on|off|toggle|status` turns on Omarchy's Glassy windows (`omarchy-hyprland-window-transparency glassy`, keeping the mode you had to give back) and writes `on` or `off` to `~/.local/state/hypershell/glass`, which every HypeShell surface and Cinder's `hyprland.lua` read. The notch's island and Settings page and Super+Ctrl+G use the same script. Under the switch, Opacity (how solid the glass is, default 70) and Blur (default 50), both 0-100, write `[glass]` in `settings.toml` through `glass.sh set` and apply live to HypeShell's surfaces, Omarchy's panels in the control centre and every window; see the script's header for what each sets. The window and blur half is [glass.lua](glass.lua), which needs one line at the end of `~/.config/hypr/hyprland.lua`:

```lua
pcall(dofile, os.getenv("HOME") .. "/.config/omarchy/plugins/hyperoot.settings/glass.lua")
```

Reset clears the theme's section from `settings.toml`, so the theme's own defaults apply again.

The built theme folder carries a `.hypershell-generated` marker. The script replaces only a folder that has that marker or a symlink. It refuses to touch a theme folder that someone else made. Omarchy does not copy dot files when it applies a theme, so the marker stays out of the applied theme.

### Why it works this way

Omarchy 4.6.1 offers no per-user override for a theme's `colors.toml`. `~/.config/omarchy/shell.toml` layers only shell surface tokens over every theme, so it can't reach terminals or apps, and it would leak into other themes. User templates in `~/.config/omarchy/themed/` can't replace a file the theme ships. Every app reads its colours from the applied theme, which is built from a theme folder. So the one supported route that changes all of them is a theme folder in `~/.config/omarchy/themes`, rebuilt from defaults plus choices. Nothing under `/usr/share/omarchy` changes, and no hook or second copy is synced into Omarchy's state.

This has some limits:

- **Not every app changes at once.** Apps that read their colours only at launch, like GTK apps, the browser and editors, pick up a new accent the next time they start or refresh, as with any Omarchy theme change.
- **Apps must be on Omarchy's theme.** Terminals follow through Omarchy's generated files and reload signals. The Herdr app follows only while its theme is "omarchy": run `omarchy-theme-set-herdr-app --activate` once.
- **Theme edits need a reinstall.** The applied theme is a copy, so edits to `themes/cinder` in the repository need `mise run install-theme` (or `scripts/install-theme.sh cinder`). That command copies the defaults and rebuilds the theme with the current choices.
- **Settings cover Cinder only.** They take effect only while Cinder is the current theme, and the window says so on any other theme.
- **Nine palettes.** Cinder Black (the default), Tokyo Night, Dracula, Nord, Catppuccin Mocha, Gruvbox, Rosé Pine, Everforest and Kanagawa. Adding another means a `palettes/<name>.toml` in the theme and an entry in its `palettes/index.json`, which this window and the notch's switcher read.

## Install

```sh
./scripts/install-plugins.sh hyperoot.settings
omarchy plugin enable hyperoot.settings
./scripts/install-theme.sh cinder
```

The key binding lives in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + SLASH", "HypeShell settings", "omarchy-shell shell toggle hyperoot.settings '{}'")
```

## Settings

`~/.config/hypershell/settings.toml`, written only by `bin/apply-theme.sh`:

```toml
[cinder]
accent = "#98b5d3"   # omit for the theme's default
palette = "default"
```

## Relies on

Omarchy's theme pipeline: the staging folder, the theme-set lock, `omarchy-theme-set-templates`, `omarchy-shell shell applyTheme` and the retint commands. See [Omarchy dependencies](../../docs/omarchy-dependencies.md#theme-pipeline).
