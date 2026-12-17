# Notch Bar

Notch Bar is an Omarchy bar plugin (kind `bar`) that replaces Omarchy's bar. On a theme that ships a `hypershell.toml` with an enabled `[notch]` section, the bar is a notch hanging from the top edge of the [Screen Frame](../hyperoot.frame/). On any other theme it is a plain full-width bar with the same widgets.

## What it does

On a notch theme it rebuilds Carbon v1's surfaces from Omarchy's own widgets and panels.

- **Compact notch.** A `[notch] width` × `[notch] height` header under the frame's top strip: workspace pills, one per workspace in the order Super+Up/Down walks them (with [Dynamic Workspaces](https://github.com/HYP3R00T/omarchy-dynamic-workspaces) loaded in Hyprland, its own order, read with `hyprctl repl 'return o.dynamic_workspace_model("<monitor>")'` as its widget does, including the one empty workspace it leads to; otherwise ID order). The active one is a wider pill in the accent that its neighbours slide aside for, the rest brighter where windows are open; click one to go there, a clock whose changed digits roll up when the minute or hour turns, the camera, update and keyboard-layout widgets if they are in `bar.layout`, the window layout glyph, a four-bar signal glyph (Wi-Fi strength, all bars on a cable) and the battery. Scroll on it to change the volume.
- **Hover island.** The notch grows to 420 px into an island: the date (the time is already in the header) and, when something is playing, the cover, title, artist, time played and length with a progress bar, and previous, play/pause and next. Under them, a row of Omarchy's own quick toggles, icon-only buttons with HypeShell's own SVG icons (each names itself to screen readers), that work right there: Layout (cycles the workspace between tiling, scrolling and floating with `omarchy-hyprland-workspace-layout-toggle`, as Super+L does; its icon shows which), Awake (Omarchy's idle service), Silence (Do Not Disturb, Cinder's own with its quiet hold underneath), Night (night light), Saver (`omarchy-toggle-screensaver`), Glass (glass mode: Omarchy's Glassy windows and see-through, blurred HypeShell surfaces, through HypeShell Settings' `glass.sh`) and Record (a stop icon while recording; stops it, or opens Omarchy's screen-record menu). Each is lit in the accent while on. Omarchy's other toggles (crash capture, top bar, full-screen desktop, window gaps and transparency, animations, touchpad, laptop display) stay in its Toggle menu (Super+Ctrl+O). A click anywhere else on the island opens the control centre.
- **Wi-Fi and Bluetooth lists.** `omarchy-shell hyperoot-island wifi|bluetooth` grows the island into that list: the title, "More" (the full panel in the control centre) and an on/off switch, then up to six rows that scroll beyond that. Wi-Fi lists connected, then saved, then by signal; a click joins, disconnects, or opens a password field for a locked network (Enter or Join connects, a wrong password asks again). Bluetooth lists connected (with battery), paired, then devices found while the list is open; a click connects, pairs or disconnects. Hover a saved network or paired device for Forget. Escape or a click outside closes it.
- **Palette and wallpaper switchers.** Super+Ctrl+Up/Down (`omarchy-shell hyperoot-island palette prev|next`) grows the island into a strip of the theme's palettes, the current one in the middle and outlined, its neighbours on each side; it does not loop. Super+Ctrl+Alt+Left/Right does the same for the theme's wallpapers. Pressing the key again or the arrow keys steps; Enter applies (a palette through HypeShell Settings' `apply-theme.sh`, with the palette's own accent; a wallpaper through `wallpapers.sh pick`, which runs `omarchy-theme-bg-set`), Escape closes. Wallpapers are the current palette's own set, from HypeShell Settings' `wallpapers.sh` (see its README); a pick is remembered for the palette.
- **Power card.** `omarchy-shell hyperoot-island power` grows the island into Lock, Suspend (when Omarchy allows sleep), Log out, Restart and Shut down. The last three ask first ("Shut down?"): Enter or the button confirms, Escape or Cancel goes back. Each runs Omarchy's own command, as its System menu does.
- **Control centre.** Clicking the island opens it on the panel last used, else AI agents; `omarchy-shell shell summon <widget>` or a widget hotkey opens it on that widget's panel, and `omarchy-shell hyperoot-island page appearance|power|settings` on one of HypeShell's pages (`home` opens it as a click does, `apps` opens the launcher). It is `[notch] control-width` wide, with a vertical rail of icon tabs on the left and the page beside it. Escape, the header or a click outside closes it.
  - **Omarchy's panels** (a widget that hides itself, such as the Shure MV7+ panel with no MV7+ plugged in, gets no tab), one rail gap from the rail and glass in glass mode, from the top: AI agents, audio, display, network, Bluetooth, battery, weather and the rest of the bar widgets', as Omarchy draws them.
  - **Appearance:** the theme's palettes, accent swatches with a hex field (Enter applies), and the palette's wallpapers, up to three a row sharing the width, each applied by a click. The current palette, accent and wallpaper wear a thin accent ring, not a white outline. Chips show the keys that do the same.
  - **Session:** Lock, Suspend (when Omarchy allows sleep), Log out, Restart and Shut down, the last three with a confirm step.
  - **Settings:** Omarchy's window gaps and animation switches, each with a line saying what it does, the Glass switch with Opacity and Blur sliders while it is on, HypeShell's keys as chips, Omarchy's full key list, Reset look (default accent and palette), and More, which opens [HypeShell Settings](../hyperoot.settings/).
- **Bottom strip** (`[strip]`). A strip along the bottom edge holds the Omarchy menu button and Bar Dock in the centre, and the tray and v1's date button on the right. Left click on the date opens a small calendar card (`omarchy-shell hyperoot-calendar toggle` does too), right click cycles four date formats, and middle click opens Omarchy's timezone menu. The calendar grows up out of the strip as part of the frame: the frame's fill, no outline, joined to the strip and the right edge by concave curves, as the notification and clipboard corners are at the top. A click on the month name returns to this month. The tray opens on a click, not on hover: left click on its arrow expands it and flips the arrow, a second click collapses it, right click opens Omarchy's Pin/Hide card (`omarchy-shell hyperoot-tray toggle|state`). The tray's panels open above the strip.
- **Clipboard corner** (`[clipboard]`). Resting the pointer in the frame's top-left corner shows only a small pill with a clipboard icon, never the contents, so a screen recording does not catch them by accident. A click opens Omarchy's clipboard history, newest first, text and images; a click on an entry copies it. Escape or a click outside closes it. `omarchy-shell hyperoot-clipboard toggle` opens or closes it.
- **Notification corner** (`[corner]`). A new notification slides out of the frame's top-right corner instead of Omarchy's toast: the app, the time, the summary and up to three lines of the body. It stays for the time the app asked (6 s if it did not say, 2 to 30 s), longer while the pointer rests on it, and a click pins the drawer with the recent list. Resting the pointer in the corner peeks that list; a click pins it, and Escape or a click outside closes it. The drawer has Do Not Disturb and clear buttons, and each card can be expanded or removed. `omarchy-shell hyperoot-notifications toggle` pins or closes it.
- **Frame.** The notch window paints the frame's top strip and the notch as one shape. The Screen Frame plugin draws the other edges and widens the bottom one to the strip.
- **Plain bar.** On a theme without the `[notch]` section, it draws a strip on `bar.position` (`top` or `bottom`) with the `left`, `center` and `right` sections, and panels open next to their widgets.
- It hides under fullscreen windows. Its layer namespaces are `hyperoot-notch`, `hyperoot-strip`, `hyperoot-notification-corner`, `hyperoot-clipboard-corner` and `hyperoot-bar` (plain bar).

### How the rail works

Omarchy places a panel's card beside the bar edge its widget reports, and while a panel is open it forwards presses inside that bar strip to registered click targets. Each rail widget is therefore hosted hidden, with a bar facade that reports the left edge and a strip that ends at the rail. Its card lands right of the rail and below the toggles, and the rail tabs are click targets inside that strip, so a tab press switches panels instead of closing the open one. The toggles row is outside every strip, which is why a click there closes the panel.

The control centre keeps one size, as v1's did. Its width is `[notch] control-width` for every page, and its height follows the rail, never less than five tabs. Each rail panel is an Omarchy `KeyboardPanel`, so the notch binds that panel's `contentWidth` and `contentHeight` to the space beside the rail. A panel that scrolls on its own (audio, display, world clock, agents) gets that space as it is. For any other panel, the content's loader is moved into a Flickable inside the card, so taller content scrolls instead of growing the card. This applies only to the hidden rail instances that the notch creates. It relies on `KeyboardPanel`'s current structure (`ensureContent()`, `loadedContent` inside a loader), so an Omarchy update that changes those could bring back per-panel sizes.

### How notifications reach the corner

Omarchy's notification server stays the only one. While `[corner]` is on, the bar holds Omarchy's own Do Not Disturb on, so Omarchy records each new notification straight to its history as "silenced" instead of showing a toast, and the corner shows every new entry. Your own Do Not Disturb is kept by the bar (`~/.local/state/hypershell/notifications.json`); with it on, nothing slides out of the corner. Switching to another theme, or a shell restart in the middle, gives Omarchy back your setting.

Omarchy keeps no record of transient notifications or bare `notify-send` ones (app name "notify-send") under Do Not Disturb, so those are not shown at all. Critical `notify-send` alerts and Omarchy's own action toasts (such as "Process crashed") get through Do Not Disturb; the corner dismisses each such toast at once through `omarchy-shell notifications dismiss` and shows it itself, with its close button. Critical ones slide out for 15 s and stay in the list. Clicking an Omarchy action in the list runs its command, as clicking Omarchy's toast does ("Click to diagnose with AI"). Sticky progress toasts and verification codes stay Omarchy's.

Clearing or removing cards hides them from the drawer only (`~/.local/state/hypershell/notifications.json`); Omarchy's history file is never written.

## Install

Omarchy refuses a symlinked plugin folder, so copy it, then select it as the bar:

```sh
mise run install-plugins
omarchy bar use hyperoot.bar
```

`omarchy bar reset` returns to Omarchy's own bar.

## Settings

```toml
[notch]
enabled = true
width = 210          # compact width
height = 30          # header height, below the frame strip
control-width = 576  # control centre width
radius = 8
hide = "hyperoot.dock"

[strip]
enabled = true
thickness = 42

[clipboard]
enabled = true

[corner]
enabled = true
```

The bar also reads `colors.toml` for the tile and muted colours (`dark_background`, `lighter_background`, `background`, `light_foreground`, `selection`), and reads both files again whenever Omarchy bumps `theme.generation`.

## Relies on

- Omarchy's documented bar contract: the widget registry, the `bar` facade each widget gets, and the hooks Omarchy calls on a bar (`summonBarWidget`, `hideBarWidget`, `isBarWidgetOpen`, `panelWidgetIdAt`).
- `KeyboardPanel` internals, for the fixed control centre size. This is the most likely part to break in an update.
- The `omarchy.notifications` service (Do Not Disturb), Quickshell's Hyprland, Pipewire, UPower, Mpris and Networking modules, and the staged theme files.

Each is listed with a check in [Omarchy dependencies](../../docs/omarchy-dependencies.md).
