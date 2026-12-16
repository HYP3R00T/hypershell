# Layers, transparency, and blur

This guide explains how an Omarchy desktop stacks its surfaces and how Hyprland draws transparency and blur on them. Use it when designing any theme whose frame, dock, popups, or panels are see-through. Carbon is the worked example.

**Status:** On 2026-12-15 Rajesh dropped transparency and blur from Carbon. Its surfaces are solid again, and the Carbon Settings panel was removed as well, palette and accent choices included. The Carbon specifics below describe the dropped see-through version. They stay here as a reference for future themes.

Each fact is labeled:

- **Verified:** checked on Rajesh's machine on 2026-12-15 (Omarchy 4.6.1-1, Hyprland 0.57.2, one 1920×1080 monitor at scale 1).
- **General:** standard Wayland or Hyprland behavior that was not measured directly.

## The stack

Wayland's layer-shell protocol gives shell surfaces four levels. Normal application windows are not layer surfaces; Hyprland draws them between `bottom` and `top` (general). Within a level, surfaces created later usually draw above earlier ones, and a Hyprland `order` layer rule can change that (general).

```text
front  ┌──────────────────────────────────────────────────────────────┐
       │ overlay   omarchy-dock (icons), omarchy-notifications,        │
       │           omarchy-menu, polkit and other centered dialogs     │
       ├──────────────────────────────────────────────────────────────┤
       │ top       omarchy-top-preview-frame (Carbon frame + dock strip)│
       │           omarchy-top-preview (notch), linear-carbon-corner-*, │
       │           linear-carbon-notification-corner,                   │
       │           omarchy-dock-apps (app search popup, Carbon patch)   │
       ├──────────────────────────────────────────────────────────────┤
       │ windows   your app windows (tiled and floating)                │
       ├──────────────────────────────────────────────────────────────┤
       │ bottom    (empty)                                              │
       ├──────────────────────────────────────────────────────────────┤
       │ background omarchy-background (wallpaper)                      │
back   └──────────────────────────────────────────────────────────────┘
```

The level of each namespace was read from `hyprctl layers -j` with the app search popup open (verified). The menu was not open during that reading. Its `overlay` level comes from Omarchy's `Ui/OverlayWindow.qml` default, `shownLayer: WlrLayer.Overlay` (source).

The answer to "are windows above or below the frame?" is **below**. Everything Carbon draws (the frame, the dock strip, the notch, the corners, and the popups) sits on top of the windows. Windows are laid out inside the frame's opening, but the frame and its popups can cover them.

Find the current levels on any machine with:

```sh
hyprctl layers -j | jq -r 'to_entries[] | .value.levels | to_entries[] | .key as $l | .value[] | "\($l)\t\(.namespace)"'
```

Levels print as `0` background, `1` bottom, `2` top, `3` overlay.

## How a see-through surface is drawn

Hyprland draws from back to front, like stacking sheets of glass (general):

1. It draws everything already below the surface: wallpaper, windows, and any lower layer surfaces.
2. If blur is enabled for the surface, it blurs that result inside the surface's visible area.
3. It paints the surface's own pixels over the blurred result, using their alpha.

This has three consequences:

- A surface shows only what was drawn before it. It never sees surfaces above it.
- One opacity setting looks different over different backdrops. The fill is constant; the thing showing through it is not.
- A blurred surface also blurs any see-through surface drawn before it. Two neighbouring glass layers blur each other unevenly.

Global blur options apply to every blurred surface: `decoration.blur.size`, `passes`, `brightness`, `contrast`, `vibrancy`, and `noise` (general). Carbon sets them in `themes/carbon/hyprland.lua`. With Carbon's current settings, size is 8, passes is 3, and brightness is 0.85 (verified with `hyprctl getoption`). A brightness below 1 darkens everything seen through the glass.

## Layer rules

Layer surfaces are not blurred unless a layer rule asks for it. Carbon's rules match by namespace in `themes/carbon/hyprland.lua` with `hl.layer_rule` (verified):

| Field | Effect |
| --- | --- |
| `blur = true` | Blur what is behind the surface. |
| `ignore_alpha = n` | Do not blur pixels whose alpha is below `n`. This keeps fully or mostly clear parts of a full-screen surface from being blurred. |
| `xray = true` | Blur only the wallpaper and lower layer surfaces, ignoring windows. Every surface then blurs the same backdrop. |
| `order = n` | Change the drawing order within one level. |

The available fields come from `HL.LayerRuleSpec` in `/usr/share/hypr/stubs/hl.meta.lua` (verified).

## Worked example: app search popup and dock bar

The app search popup grows up from the dock into the window area. The dock bar strip is part of the Carbon frame, and there is no window beneath it. Both use #090909 at 65% opacity (verified).

With All apps open over a browser, these values were measured from a screenshot (verified):

- **Window just above the popup:** about 86 grey.
- **Popup over that window:** 31 grey. The expected value is 86 × 0.85 (blur brightness) × 0.35 (see-through share) + 9 × 0.65 (fill) ≈ 31.5, so the popup is exactly 65% glass.
- **Dock bar over the wallpaper:** about 49 grey.

The two surfaces are configured identically. They look different because one shows a dark window and the other shows the brighter wallpaper. Where they meet, the thing behind them changes, so a faint edge is the physically correct result. Only `xray` removes it, by making every surface show the wallpaper.

### Tried and dropped: one surface plus a popup band

Carbon briefly drew the frame, notch, corners, and notification drawer in one full-screen layer, and let the app search popup draw the stretch of dock bar under it while the frame cut that stretch out. The horizontal joint disappeared, but the band's short vertical edges still showed a brightness step of about 10 grey levels over a high-contrast wallpaper (verified), because each surface blurs a different neighbourhood. Moving the popup below the frame with `order = -1` did not change the measured values. That version also showed a stretched transparent wedge at the bottom-left of the bar, most likely from the frame's cut-out path; it was gone once the single surface was reverted (verified by screenshot). The approach was dropped together with transparency.

## Pitfalls Carbon hit

### Split opacity sources

Carbon-drawn surfaces (frame, notch, corners, and dock strip) read `frameAlpha` from `~/.config/omarchy/hypershell-carbon.json`. Omarchy-drawn surfaces (launcher, menus, popups, notifications, tooltips, and polkit) read `background` and `background-alpha` from the theme's `shell.toml`. The script that synced the two crashed on every run, so the popup stayed at 0.55 while the frame used 0.65 (verified).

**Rule for themes:** keep one opacity source. Carbon's `shell/hypershell/carbon-surfaces.py` copies it into the generated theme `shell.toml` and pushes the result to the running shell with `omarchy-shell shell applyTheme`. Omarchy regenerates that file on every theme set, so the theme-set hook runs the script again. The theme `shell.toml` is not file-watched; the IPC push is what applies it live (source: `Commons/Color.qml`).

### Overlapping fills

Two translucent fills that overlap paint darker where they overlap. Carbon's dock patch painted the bar over the frame's own strip. The launcher card also overlapped the bar by 1 px, and its corner canvas overlapped the card (verified in source). Each pixel should have exactly one owner.

### Stacked blur seams

A popup drawn after the frame also blurs the frame's tint next to it, which darkens the popup along the joint. `xray = true` fixes this but shows the wallpaper instead of windows. Rajesh rejected that trade-off, so Carbon no longer uses xray. No Hyprland option blurs windows while skipping other glass layers (general, as far as the 0.57 rule fields show).

### A full-screen dim layer gets blurred

Centered dialogs such as the menu cover the screen with a dim layer, often at 0.20 to 0.5 alpha. With `ignore_alpha = 0.05`, Hyprland blurs that layer too, and the whole screen turns into a blur (verified). Carbon keeps those dim layers at 0.20 and gives dialogs `ignore_alpha = 0.25`, so only the card is blurred. The cost is that a dialog card below 25% opacity is not blurred.

### Solid inner blocks

Tiles, hover states, tracks, and highlights drawn in opaque greys look like black blocks on a see-through panel. While the frame is translucent, Carbon draws them as a light wash of the text color instead: `CarbonPalette.qml` in QML, and `selected-background` in `shell.toml` for Omarchy's menu and launcher.

## Knobs Carbon uses

| What | Where |
| --- | --- |
| Opacity, palette, and blur preferences | `~/.config/omarchy/hypershell-carbon.json`, written by Carbon Settings |
| Carbon surface colors | `themes/carbon/shell/hypershell/CarbonPalette.qml` |
| Omarchy surface colors | Generated `~/.local/state/omarchy/current/theme/shell.toml`, updated by `carbon-surfaces.py` |
| Blur strength and layer rules | `themes/carbon/hyprland.lua` |
| Launcher geometry and fill | `themes/carbon/integrations/omarchy/shell/plugins/dock/app-launcher.patch` |
| Dock strip ownership | `extended-dock.patch` (transparent) and `DesktopFrame.qml` (paints it) |

## Checklist for a new see-through theme

1. Pick one source for fill color and opacity, and project it onto every surface that the theme does not draw itself.
2. Give every pixel exactly one fill owner; don't let translucent fills overlap.
3. List every namespace with `hyprctl layers -j` and give each one a blur rule. Use a higher `ignore_alpha` for surfaces that include a full-screen dim layer.
4. Decide deliberately between window-aware blur (each surface shows its own backdrop) and `xray` (seamless, wallpaper only).
5. Check each surface over the bright wallpaper and over a dark window, at a low opacity and at solid.
