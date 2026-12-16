# Decisions

Rajesh's choices that shape HypeShell, newest first. Each entry says what was decided and why, so a later change can tell whether it goes against one.

## 2026-12-16

- **Cinder Black is neutral.** Rajesh disliked the brown tint, so every surface, border and foreground is a pure grey (R=G=B) on a #000000 frame; the accent is the only colour, and the ANSI colours are v1 Carbon's cooler set.
- **No Home or Apps tab; quick controls live on the island.** The rail starts with AI agents and ends with Appearance, Settings and Session. Omarchy's own quick toggles moved onto the hover island, replacing "Click for Quick Settings": layout, stay awake, silence, night light, screensaver and recording, as icon-only buttons with HypeShell's own SVG icons. Rajesh did not want sliders or Wi-Fi/Bluetooth there; volume, brightness and radios live in their control-centre tabs.
- **The launcher opens on all apps.** No "All apps" button: the grid shows at once, typing filters it, and Enter, the arrows and Tab act on the highlight from the search box.
- **The dock shows state and takes your order.** Dots under open apps (wider for the focused one) are back on the strip, open apps that aren't pinned sit after a divider, pinned icons drag to reorder, and the launcher can pin or unpin, all through Omarchy's one `dock.pinned` list.
- **Urgent alerts come to the corner too.** Omarchy's crash alert stayed on screen as its own toast; urgent and Omarchy-action toasts now move into Cinder's top-right corner with a close button, and the click action still runs.
- **The launcher is centred, not in the notch.** Rajesh wants all apps to pop up in the middle like Omarchy's menu; the card no longer grows out of the notch.
- **Cinder Black's wallpapers are Rajesh's two.** Salty Suburban and The deal of the century moved from `wallpapers/` into `themes/cinder/backgrounds/`, with their credits.
- **The calendar is part of the frame.** It grows out of the bottom strip with concave joins instead of floating as a card. Omarchy's own Pin/Hide card for the tray stays Omarchy's popup.
- **Tray on click, calendar on the notch's surfaces.** Omarchy's tray only expands on hover, so the strip switches its hover off at runtime and adds a click on the arrow, without patching Omarchy.
- **One launcher.** The notch's Apps tab, Super+Space and the dock's apps button all open the Notch Launcher; the notch's own Apps page and the dock's use of Omarchy's grid went.
- **Each palette brings its wallpapers.** Switching palette switches the wallpaper to that palette's last pick. Stock sets are read from Omarchy's installed themes, never copied; Dracula has no stock theme, so it gets one drawn from its colours until Rajesh adds his own in `~/.config/omarchy/backgrounds/cinder-dracula/`. Herdr was set to Omarchy's theme so it follows palettes like the terminals do.
- **Everything clickable in the control centre.** Rajesh should not need to remember keys. The toggle row went; every rail tab is a page: Home (toggles, volume, brightness, media), Appearance (palettes, accents, wallpapers), Apps, Omarchy's panels, Session and Settings. Keys show as chips next to what they do. Icons over words. The Settings page exposes Omarchy's own gaps, transparency and animation switches; Cinder still expects gaps on (see below).
- **Only the notch and two corners.** Rajesh dropped the edge drawers: no volume, brightness or colour picker in the top-left, no quick note on the right edge, nothing on the frame's sides. The clipboard moved to the top-left corner as a privacy buffer: hover shows only an icon pill, the history needs a click, because he records his screen. The hover island lost its Wi-Fi, Bluetooth, bell and power buttons and its second clock. Labels are kept to a minimum: icons over words.
- **Palettes and wallpapers switch from the notch.** Eight palettes ship beside Cinder Black (Tokyo Night, Dracula, Nord, Catppuccin Mocha, Gruvbox, Rosé Pine, Everforest, Kanagawa). A palette brings its own accent. `shell.toml` follows a palette by value, so palettes are only `colors.toml` keys. Keys: Super+Ctrl+Up/Down for palettes; wallpapers take Super+Ctrl+Alt+Left/Right because Super+Ctrl+Left/Right are Omarchy's grouped-window focus.
- **Notifications slide out of the top-right corner.** Rajesh asked for v1's corner back instead of arrivals in the notch: a new notification slides out of the frame's top-right corner, hovering keeps it, and the corner's recent list peeks on hover and pins on click. Omarchy's Do Not Disturb is held on while `[corner]` is enabled so its own toasts stay away. Accepted cost: Omarchy keeps no record of transient or bare `notify-send` notifications under Do Not Disturb, so those are not shown; critical alerts, verification codes and Omarchy's action toasts still show as Omarchy's toasts.
- **The launcher grows out of the notch.** Super+Space now opens the launcher from the notch instead of the bottom strip. The menu (Super+Alt+Space) stays at the strip until asked otherwise.
- **The notch is the hub.** Following Frameshell's design, everything pops out of the notch: the island on hover, Wi-Fi and Bluetooth lists, the power card, and the launcher (Super+Space). The bottom search box goes. Notifications stay in the top-right corner (see above). Built one item at a time, in this order: compact notch, hover island, Wi-Fi and Bluetooth lists, power card, launcher, notifications, wallpaper and palette switchers with palettes, edge panels.
- **Frameshell is a reference only.** It is GPL-3.0 and HypeShell is MIT, so its behaviours are reimplemented and none of its code or images are copied. Its lock screen, login screen, boot splash, installer and notification daemon are left out, because Omarchy already has them and replacing them would mean patching Omarchy.
- **Agent-oriented documentation.** The design history was replaced by [architecture](architecture.md), [Omarchy dependencies](omarchy-dependencies.md), [maintenance](maintenance.md) and this file, so an agent can repair HypeShell after an Omarchy update.
- **No World Clock.** `omarchy.elsewhen` was removed from `bar.layout`.
- **Accent changes must not disturb the desktop.** Applying an accent updates files in place and rebuilds no shell surface, instead of a full theme refresh.
- **Neutral accent and a settings window.** The ember orange was replaced by `#d6d6d6`. HypeShell Settings, a window with tabs on the left, sets the accent and the palette. More palettes (Tokyo Night, Dracula, Nord, Catppuccin) are wanted later.
- **One control centre size.** Its width is fixed and its height follows the tab rail with a minimum of five tabs; longer panels scroll.
- **Own launcher and menu.** Carbon v1's bottom launcher and sidebar menu are rebuilt as HypeShell plugins on Super+Space and Super+Alt+Space, instead of patching Omarchy's.
- **Carbon v1's look.** Cinder rebuilds v1's notch with its vertical tab rail, the bottom strip with the dock, and (until the notch took over notifications) the notification corner, measured from captures of v1.
- **The notch is the bar.** Cinder's notch replaces Omarchy's bar, through the supported `bar` plugin kind.

## 2026-12-15

- **No patching Omarchy.** Nothing under `/usr/share/omarchy` is edited, copied over or hooked. HypeShell uses only plugin APIs, commands and user files, and records every internal it reads in [Omarchy dependencies](omarchy-dependencies.md).
- **Solid surfaces.** Transparency and blur were dropped from the first Carbon attempt. Cinder's surfaces are solid. A glass mode for recordings may come later, using Omarchy's Glassy toggles.

## Personal settings that fight the theme

Omarchy loads `~/.config/hypr/*.lua` and `~/.config/omarchy/shell.toml` after the theme, so they win:

- `~/.config/hypr/looknfeel.lua` may set uneven `gaps_out` for the scrolling layout. Cinder needs 16 px on every side.
- Omarchy's Rounded corners, Sharp corners and No gaps toggles override rounding and gaps. Leave them off with Cinder.
