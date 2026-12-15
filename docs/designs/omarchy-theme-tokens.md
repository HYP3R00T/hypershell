# Omarchy theme inputs and tokens

## Theme inputs, precedence and wallpaper

The installed sources inspected are Omarchy 4.6.1-1 under `/usr/share/omarchy/`; confirm paths and behavior again after an update. The theme palette, shell presentation, shell placement, and compositor behavior have separate owners:

| Layer | Source or configuration | What it controls |
| --- | --- | --- |
| Theme palette | `themes/carbon/colors.toml` in this checkout; `~/.config/omarchy/themes/<name>/colors.toml` when installed | Static foundational and semantic colors; Carbon defines foreground, backgrounds, accent, muted, ANSI colors, and Hyprland border roles. |
| Generated active theme | `~/.local/state/omarchy/current/theme/`; `/usr/share/omarchy/bin/omarchy-theme-set`, `omarchy-theme-set-templates`, `omarchy-theme-color` | Theme selection stages inputs, resolves fallbacks, renders application templates and replaces the active theme directory. Inspect active generated files as outputs; edit theme source instead. |
| Surface theme | `themes/carbon/shell.toml`; installed defaults `/usr/share/omarchy/default/themed/shell.toml.tpl`; runtime `shell/Commons/Color.qml` and `Style.qml` | Bar, menu, popups, tooltips, notifications, control states, lock, polkit, picker, spacing, type scale and size tokens. Check source consumers: a declared token does not guarantee a component uses it. |
| User override | `~/.config/omarchy/shell.toml` | `Color.qml` merges this over the theme shell values. On this workstation `[font] base-size = 12` and `[bar] size-horizontal = 36`; those two settings override a theme's values. |
| Widget placement and state | `~/.config/omarchy/shell.json`; `~/.config/omarchy/extensions/omarchy-menu.jsonc` | User bar layout, plugin settings and menu entries. These are configuration, not color palette files. |
| Geometry | `shell/Commons/Style.qml`; Hyprland `decoration:rounding` and `general:gaps_out`; `[font]`, `[spacing]`, `[bar]` | Style polls compositor rounding and halves outer gaps for shell surfaces; typography, spacing and bar dimensions read shell tokens. Colors alone cannot express new popup composition or interaction. |
| Templates | `/usr/share/omarchy/default/themed/*.tpl`; `~/.config/omarchy/themed/*.tpl` | Render theme-specific settings for apps such as terminals, Hyprland, Qt, editors and browser integrations. An application or third-party plugin can choose its own colors and assets. |
| Wallpaper | theme `backgrounds/`; `~/.config/omarchy/backgrounds/<theme>/`; `/usr/share/omarchy/bin/omarchy-theme-bg-set` | The inspected background setter changes the wallpaper/link through shell IPC; it does not extract colors from the image. `omarchy-theme-bg-generate` can generate a background *from* the palette when no background exists. Specify `colors.toml` and explicit shell roles to keep colors fixed when wallpaper changes, while testing theme-specific or third-party exceptions. |

The color resolver in `/usr/share/omarchy/bin/omarchy-theme-color` handles fallback/aliases; dark/light mode precedence is explicit `mode`, legacy `theme_type`, legacy `light.mode`, then background luminance. Theme `shell.toml` can be supplied directly, and `shell.<section>.toml` files are applied during generation. Exact values also depend on transparency and compositor effects; inspect the resulting active theme as well as the source.

## Surface color routing in installed sources

| Surface | Runtime source and color consumers | Appearance override or caveat |
| --- | --- | --- |
| Bar | `shell/plugins/bar/Bar.qml`; `shell/Commons/Color.qml` | `[bar]` background, text and active; bar orientation/size also depend on user bar config and `[bar]` style tokens. Transparent bar configuration affects visible result. |
| Bar flyouts and tray management | `shell/plugins/bar/widgets/Tray.qml`; `shell/Ui/KeyboardPanel.qml`, `PopupCard.qml`, `PopupMenuRow.qml`; individual `plugins/panels/*/Panel.qml` | Shared `[popups]`, `[controls]`, `[tooltip]` and palette roles. Tray application's own menus/icons can be owned by that app; colors are not universally controlled by Omarchy. |
| Menu | `shell/plugins/menu/Menu.qml` | `[menu]` background, text, border, scrim, selected row and alpha. Carbon's `menu.layout` is recognized by its local patch, not evidence that stock Omarchy reads it. |
| Launcher | `shell/plugins/dock/AppGrid.qml`, `DockWindow.qml` | Important installed-version detail: stock `AppGrid.qml` uses `Commons.Color.menu.*` and `Border.surfaceSpec("menu", ...)`, even though default `shell.toml.tpl` includes `[launcher]`. Carbon's patched clone additionally reads `launcher.dock-layout`; do not assume stock app grid honors it. |
| Notifications | `shell/plugins/notifications/Toast.qml` and `Service.qml` | `[notifications]` colors; action controls and hover/focus share `[controls]` tokens. The service and the presentation should be mapped separately. |
| OSD | `shell/plugins/osd/Osd.qml` | Popup border and text use `[popups]`, but background uses foundational `Color.background` with opacity and accent uses foundational `Color.accent`. Verify visual output rather than assuming every popup uses identical roles. |
| Tooltip | `shell/Ui/PanelToolTip.qml` | `[tooltip]` background, text, border; behavior belongs to component source. |
| Lock and polkit | `shell/plugins/lock/LockView.qml`, `shell/plugins/polkit/PolkitAgent.qml` | `[lock]` and `[polkit]` include normal/focus/error roles, scrim/opacity and text selection; test safely in a controlled session and do not capture passwords. |
| Image picker | `shell/plugins/image-picker/ImagePicker.qml` | `[image-picker]` text and borders, plus foundational background-derived dimming. |
| Clipboard, emoji and reminders | `shell/plugins/clipboard/Clipboard.qml`, `plugins/emojis/Emojis.qml`, `plugins/reminders/ReminderFlow.qml` | Shared `[menu]` and palette roles. Clipboard, reminders and user account content can be sensitive; use dummy data for screenshots. |
| Carbon composition | `themes/carbon/shell/hypershell/CarbonPalette.qml`, `CarbonShell.qml`, `notch-data.py`; `themes/carbon/shell/omarchy/plugins/bar/` | Carbon-specific frame/panel palette consumes semantic palette roles with fallback values. It is a separate integration from stock Omarchy theme data. |

A theme that needs structural changes should preserve the installed source hierarchy in its own adapters or patch directories where useful, while leaving `/usr/share/omarchy` packaged files untouched. Existing Carbon code uses `themes/carbon/shell/hypershell/` for its own surfaces and `themes/carbon/shell/omarchy/plugins/` plus `themes/carbon/integrations/omarchy/shell/plugins/` for adapters and patches. Stock applications, shell plugins and the separate Dynamic Workspaces repository remain independently owned.
