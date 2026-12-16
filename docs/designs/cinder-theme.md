# Cinder theme

Cinder is a frame-style Omarchy theme: a solid near-black frame around a rounded wallpaper window, with Omarchy's own bar as the bottom edge of the frame and HypeShell's dock widget in its centre. Frameshell is the visual reference. Cinder replaces the first Carbon attempt and follows the rules learned from it: no copied or patched Omarchy files, Omarchy's bar stays, and every surface is ready for an on-demand glass mode.

- **Review** Name and Phase 0/1 numbers proposed in this design; Phases 2 and 3 built and awaiting Rajesh's visual pass.
- **Implementation** Phase 1 (theme) in `themes/cinder/`, Phase 2 (frame) in `plugins/hyperoot.frame/`, Phase 3 (notch island) in `plugins/hyperoot.notch/`. Drawers and glass mode are not built.
- **Tested against** Omarchy 4.6.1-1, Hyprland 0.57.x. Re-check after each `omarchy update`.

## Ownership

| Piece | Owner | Notes |
| --- | --- | --- |
| Palette | [colors.toml](../../themes/cinder/colors.toml) | Single source for every colour. `darker_background` is the frame colour. |
| Built-in surfaces | [shell.toml](../../themes/cinder/shell.toml) | Hand-written; replaces Omarchy's generated file. Restyles bar, popups, menus, lock, polkit, notifications. |
| Windows | [hyprland.lua](../../themes/cinder/hyprland.lua) | Rounding, gaps, borders, and the glass blur rule for `hyperoot-*` layers. |
| HypeShell opt-in | [hypershell.toml](../../themes/cinder/hypershell.toml) | Plain data that `hyperoot.*` plugins read to decide whether to draw. The only HypeShell settings file. |
| Frame | [hyperoot.frame](../../plugins/hyperoot.frame/) | Service plugin. Edge strips reserve space; one click-through overlay (`hyperoot-frame`) paints the ring. |
| Notch island | [hyperoot.notch](../../plugins/hyperoot.notch/) | Keep-loaded panel plugin (`hyperoot-notch`) at the top centre. |
| Bar position and widgets | `~/.config/omarchy/shell.json` | User layout, not the theme: bar at `bottom`, `hyperoot.dock` in the centre, `hyperoot.frame` and `hyperoot.notch` enabled. |

## Design numbers

| Token | Value | Where it is set | Why |
| --- | --- | --- | --- |
| Frame colour | `#080707` | `colors.toml` `darker_background`, `shell.toml` `[bar] background` | The bar and frame read as one piece only if they share one opaque colour. |
| Frame thickness | 8 px | `hypershell.toml` `[frame] thickness` | Thin enough to stay quiet on a 1080p screen, thick enough for the inner corner curve to read. |
| Bar | bottom, 36 px, opaque | `shell.toml` `[bar]`, user `shell.json` | 36 px matches the existing personal override, so the theme and personal files agree. |
| Inner corner radius | 12 px | `hyprland.lua` `decoration.rounding` | Omarchy copies rounding into `Style.cornerRadius`, so windows, popups and the frame's inner corners match. |
| Outer gap | 16 px, every side | `hyprland.lua` `general.gaps_out` | Toasts place themselves from bar size plus `gaps_out / 2`; 16 keeps them clear of an 8 px frame. |
| Inner gap | 6 px | `hyprland.lua` `general.gaps_in` | |
| Window border | 1 px, `#5a524c` active, `#24211f` inactive | `hyprland.lua`, read from `colors.toml` | The frame carries the look, so borders stay quiet. |
| Accent | ember `#e0875a` | `colors.toml` `accent` | Focus borders, selected text, lock and notification countdown. |
| Notch | 200 × 24 px compact, 480 px wide expanded | `hypershell.toml` `[notch]` | 24 px is frame (8) plus `gaps_out` (16), so the compact notch never covers a window. |
| Notch shoulders | 10 px concave corners | `hyperoot.notch` (`min(10, Style.cornerRadius)`) | Joins the notch to the frame's inner edge. |
| Motion | `Style.duration()` with `Style.easeOut` | plugin code | Keeps Omarchy's reduce-motion toggle working. |
| Glass alpha | 0.35 | `hypershell.toml` `[glass] alpha` | Matches the cap Omarchy's glassy bar hard-codes, so bar and frame match in glass mode. |

### Palette

| Role | Value |
| --- | --- |
| `darker_background` (frame, bar) | `#080707` |
| `dark_background` (menu, launcher, lock card) | `#0e0d0c` |
| `background` (popups, notifications, polkit) | `#141312` |
| `lighter_background` (tooltip) | `#1f1d1b` |
| Surface border | `#2c2926` |
| `foreground` / `light_foreground` / `dark_foreground` | `#e6e2dd` / `#aea8a2` / `#7d7873` |
| `accent` | `#e0875a` |

## Glass-ready rules

Glass recording mode is built in Phase 5, but these rules apply from Phase 1. Rajesh decided that glass applies everywhere in that mode, windows included.

- **One fill owner per pixel.** The frame overlay will draw the frame and notch body as one surface. Omarchy's bar is the only other edge owner.
- **One alpha source.** HypeShell surfaces take solid colour from Omarchy's `Commons.Color` and the glass alpha from `hypershell.toml`. There is no second settings file.
- **No solid inner blocks.** Hover, focus, selected and pressed states in `shell.toml` are washes of the text colour, never opaque greys.
- **Stable layer names.** Every HypeShell window uses a fixed `hyperoot-*` namespace (`hyperoot-frame`, `hyperoot-notch`, `hyperoot-drawer-*`). `hyprland.lua` already blurs `^hyperoot-.+$` while `~/.local/state/hypershell/glass` exists, matching Omarchy's glassy bar rule.
- **Drawers get a border at the join.** Drawers that slide over windows blur a different backdrop than the frame does, so the joint gets a thin border rather than pretending to be seamless.

In glass mode Omarchy's Glassy toggles set window opacity to 0.75 and load after the theme, so the theme cannot change that value. A different recording opacity belongs in the personal section at the end of `~/.config/hypr/hyprland.lua`, guarded by the HypeShell flag. See [layers, transparency and blur](layers-transparency-blur.md) for the stack and its pitfalls.

## Phases

1. **Theme only** (this change). Palette, `shell.toml`, rounding, gaps, borders, bottom bar in the frame colour.
2. **Frame** (built). `hyperoot.frame` service plugin: edge strips that reserve space, a click-through overlay with rounded inner corners, hidden under fullscreen, off for themes without `hypershell.toml`.
3. **Notch island** (built). `hyperoot.notch` at the top centre. Still to decide: whether Omarchy's bar stays as the bottom edge or a thin replacement bar is needed.
4. **Edge drawers**, one plugin and one keybinding at a time.
5. **Polish.** Glass recording mode (`hypershell glass on|off` reusing Omarchy's Glassy toggles), motion, install task, post-update check.

## Frame and notch

Both plugins read the staged copy of the active theme's `hypershell.toml` (`~/.local/state/omarchy/current/theme/hypershell.toml`) and draw nothing when it is missing or its section is off, so switching to a stock theme removes them without touching `shell.json`. They read it again whenever the palette changes, which is how a theme switch reaches them.

- **Frame.** For every screen, an invisible strip on each edge the bar does not own reserves `[frame] thickness` with an exclusive zone, and one full-screen overlay paints the ring in `Commons.Color.bar.background`. The ring stops at the bar's inner edge and its hole has `Style.cornerRadius` corners, which gives the concave corners where the inner area meets the bar. The edge and size of the bar come from the plugin API (`shell.bar.position`, `barSizeFor`); while the bar is hidden the frame takes all four edges. The reserve strips sit on the overlay layer because Hyprland hands out exclusive zones layer by layer: on the bottom layer they shrank the bar to the width between them. The overlay hides on a screen showing a fullscreen (not maximized) window.
- **Glass hook.** The frame colour comes from one `fill()` helper: solid, or the `[glass] alpha` of the same colour while `~/.local/state/hypershell/glass` exists. Nothing turns glass on yet.
- **Notch.** Compact, it shows the network, volume, time, a playing indicator and the battery. On hover, or `omarchy-shell hyperoot.notch open` for a keybinding, it grows into an island: time and date, the active MPRIS player with previous, play/pause and next, Wi-Fi, Bluetooth and volume tiles (scroll on volume to change it), and the three newest entries of Omarchy's notification history, read-only. A tile opens Omarchy's own panel with `omarchy-shell shell toggle <id>`. Tiles and hover states are washes of the text colour. It hides under fullscreen.

## Personal settings that fight the theme

Omarchy loads `~/.config/hypr/*.lua` and `~/.config/omarchy/shell.toml` after the theme, so they win. On Rajesh's machine:

- `~/.config/hypr/looknfeel.lua` sets `gaps_out = { top = 10, right = 0, bottom = 10, left = 0 }` for the scrolling layout. Cinder needs even gaps, so remove that block or make it layout-only.
- `~/.config/omarchy/shell.toml` sets `[bar] size-horizontal = 36` and `[font] base-size = 12`. Both equal Cinder's values, so they do no harm, but the frame plugin must read the live bar size rather than assume 36.
- Omarchy's **Rounded corners**, **Sharp corners** and **No gaps** toggles load last and override rounding and gaps. Leave them off while using Cinder.

## Install

Symlink the theme so Omarchy treats it as your own (a symlinked or plain folder keeps `hyprland.lua`; a Git install with `omarchy theme install` drops every `*.lua`), then apply it:

```sh
ln -s "$PWD/themes/cinder" ~/.config/omarchy/themes/cinder
omarchy theme set cinder
```

Then install and enable the frame and notch plugins:

```sh
mise run install-plugins
omarchy plugin enable hyperoot.frame
omarchy plugin enable hyperoot.notch
```

Cinder ships no wallpaper yet. Omarchy generates one from the palette when `backgrounds/` is missing, and the personal wallpaper folder still works.

## Verification

- `hyprctl configerrors` is empty after `omarchy theme set cinder`.
- `hyprctl getoption decoration:rounding` reports 12 and `general:gaps_out` reports 16 on every side (after the `looknfeel.lua` change).
- Bar, popups, tooltip, notifications, launcher, menu, polkit, lock and image picker each match the palette. Check every built-in surface.
- Switch to a stock theme and back: colours follow, and nothing HypeShell-specific remains on the stock theme.
- `hyprctl layers -j` lists `hyperoot-frame` and `hyperoot-notch`; `omarchy-shell shell listPlugins` lists both plugins as enabled; the bar keeps the full screen width.
- Switch to a stock theme: `hyperoot-frame`, `hyperoot-frame-reserve` and `hyperoot-notch` leave `hyprctl layers -j`; switch back and they return without a shell restart.
- Hover the notch: it grows into the island and collapses when the pointer leaves. `hyprctl dispatch movecursor` does not send hover to layer surfaces, so use `omarchy-shell hyperoot.notch open` for a scripted check.
- Touch `~/.local/state/hypershell/glass`, run `hyprctl reload`, and check `hyprctl layers -j` shows no errors; remove the flag again.

Checked on 2026-12-16 on one 1920 × 1080 monitor: config errors empty, rounding 12, gaps 16 on every side, frame ring and concave bar corners as designed, notch compact and expanded, and both plugins gone on Vantablack and back on Cinder. Not yet checked: two monitors, a real fullscreen window, a vertical bar, and real pointer hover (only the IPC open was exercised).
