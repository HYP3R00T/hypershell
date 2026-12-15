# Omarchy shell surface inventory

This inventory records the installed Omarchy 4.6.1-1 shell as inspected on 2026-12-15. It is a source and theme-planning map, not a claim that every state has been visually tested. Installed paths are relative to `/usr/share/omarchy/shell/` unless stated otherwise. Omarchy updates can move files or alter behavior; check each installed manifest and source before implementing an integration.

## Theme and configuration boundaries

- Theme palette: `~/.config/omarchy/themes/<theme>/colors.toml`; Carbon's source is [colors.toml](../../themes/carbon/colors.toml). `Commons/Color.qml` reads the active `~/.local/state/omarchy/current/theme/colors.toml` and resolves foundational foreground, background, accent, muted, urgent and warning roles.
- Shell surface colors and interactive states: theme `shell.toml`, Carbon's [shell.toml](../../themes/carbon/shell.toml), with defaults and supported keys in `/usr/share/omarchy/default/themed/shell.toml.tpl`. `Commons/Color.qml` and `Commons/Style.qml` apply palette roles, opacity, controls, spacing, font and bar dimensions. `~/.config/omarchy/shell.toml` is a user override and wins over theme values; it can defeat a theme's intended colors.
- Wallpaper: `omarchy-theme-bg-set` switches the background separately; it does not extract a new palette in the inspected code. A fixed `colors.toml` and explicit `shell.toml` provide fixed theme colors. Theme generation and application use `/usr/share/omarchy/bin/omarchy-theme-set`, `omarchy-theme-color`, and `omarchy-theme-set-templates`; inspect installed scripts after upgrades. Apps can use their own theme and do not all obey shell colors.
- Layout and plugin enablement: `~/.config/omarchy/shell.json` is user configuration for the selected bar, widget placement, and plugin settings, not the theme palette. Menu extensions are in `~/.config/omarchy/extensions/omarchy-menu.jsonc`. Hyprland window rules and keybindings belong in user Hyprland config. Do not copy personal state or credentials into a theme.
- Color tokens can change the appearance of supported shared surfaces; layout, geometry, interaction, or a missing token can require a bar plugin, a plugin clone, or a Carbon-owned QML surface. A Git-installed theme is filtered by Omarchy: it is not a general-purpose mechanism for deploying Lua or shell plugins. Keep behavior in independently installed integrations.

## Source inventory

The table comes from the installed manifests. A `bar-widget` may contain its own popup or load additional QML; a `service` can also create visible windows. Consult the source directory alongside the entry point rather than assuming the kind describes every visible state. `bar` is a whole bar, `panel` a separate panel, `overlay` a full-screen overlay, `menu` a summoned menu, and `service` a headless entry point which may coordinate surfaces.

| Plugin ID | Kind | Manifest entry point, relative to shell |
| --- | --- | --- |
| `omarchy.active-window` | bar-widget | `plugins/bar/widgets/ActiveWindow.qml` |
| `omarchy.agents` | bar-widget | `plugins/agents/Panel.qml` |
| `omarchy.audio` | bar-widget | `plugins/panels/audio/Panel.qml` |
| `omarchy.background` | service | `plugins/background/Background.qml` |
| `omarchy.bar` | bar | `plugins/bar/Bar.qml` |
| `omarchy.battery` | service | `plugins/services/battery/Service.qml` |
| `omarchy.bluetooth` | bar-widget | `plugins/panels/bluetooth/Panel.qml` |
| `omarchy.camera` | bar-widget | `plugins/panels/camera/Panel.qml` |
| `omarchy.clipboard` | overlay | `plugins/clipboard/Clipboard.qml` |
| `omarchy.clock` | bar-widget | `plugins/panels/clock/BarWidget.qml` |
| `omarchy.dev-gallery` | panel | `plugins/dev-gallery/GalleryPanel.qml` |
| `omarchy.disk-speedtest` | panel | `plugins/panels/disk-speedtest/Panel.qml` |
| `omarchy.dock` | service | `plugins/dock/Dock.qml` |
| `omarchy.dropbox` | bar-widget | `plugins/panels/dropbox/Panel.qml` |
| `omarchy.elsewhen` | bar-widget | `plugins/panels/elsewhen/Panel.qml` |
| `omarchy.emojis` | overlay | `plugins/emojis/Emojis.qml` |
| `omarchy.fingerprint` | panel | `plugins/panels/fingerprint/Panel.qml` |
| `omarchy.idle` | service | `plugins/services/idle/Service.qml` |
| `omarchy.image-picker` | overlay | `plugins/image-picker/ImagePicker.qml` |
| `omarchy.indicators` | bar-widget | `plugins/bar/widgets/Indicators.qml` |
| `omarchy.keyboard-layout` | bar-widget | `plugins/bar/widgets/KeyboardLayout.qml` |
| `omarchy.local-models` | service | `plugins/local-models/Models.qml` |
| `omarchy.lock` | service | `plugins/lock/Service.qml` |
| `omarchy.media` | service, bar-widget | `plugins/services/media/Service.qml`, `plugins/services/media/BarWidget.qml` |
| `omarchy.menu` | menu, bar-widget | `plugins/menu/Menu.qml`, `plugins/menu/BarWidget.qml` |
| `omarchy.microphone` | bar-widget | `plugins/bar/widgets/Microphone.qml` |
| `omarchy.monitor` | bar-widget | `plugins/panels/monitor/Panel.qml` |
| `omarchy.mv7plus` | bar-widget | `plugins/panels/mv7plus/Panel.qml` |
| `omarchy.network` | bar-widget | `plugins/panels/network/Panel.qml` |
| `omarchy.nightlight` | service | `plugins/services/nightlight/Service.qml` |
| `omarchy.notifications` | service | `plugins/notifications/Service.qml` |
| `omarchy.osd` | panel | `plugins/osd/Osd.qml` |
| `omarchy.polkit` | service | `plugins/polkit/PolkitAgent.qml` |
| `omarchy.power` | bar-widget | `plugins/panels/power/Panel.qml` |
| `omarchy.reminders` | overlay | `plugins/reminders/ReminderFlow.qml` |
| `omarchy.remote-session` | service | `plugins/services/remote-session/Service.qml` |
| `omarchy.spacer` | bar-widget | `plugins/bar/widgets/Spacer.qml` |
| `omarchy.speedtest` | panel | `plugins/panels/speedtest/Panel.qml` |
| `omarchy.system-update` | bar-widget | `plugins/bar/widgets/SystemUpdate.qml` |
| `omarchy.tailscale` | bar-widget | `plugins/panels/tailscale/Panel.qml` |
| `omarchy.tray` | bar-widget | `plugins/bar/widgets/Tray.qml` |
| `omarchy.weather` | bar-widget | `plugins/panels/weather/BarWidget.qml` |
| `omarchy.wifiqr` | panel | `plugins/panels/wifiqr/Panel.qml` |
| `omarchy.workspaces` | bar-widget | `plugins/bar/widgets/Workspaces.qml` |

## Interaction map and visual review checklist

- Bar and workspaces: `plugins/bar/Bar.qml`, `plugins/bar/widgets/Workspaces.qml`, and `plugins/bar/widgets/Indicators.qml`. Inspect horizontal and vertical bars, active and empty workspaces, urgent indicators, tooltips and focus states. Dynamic Workspaces is maintained separately at [its repository](https://github.com/HYP3R00T/omarchy-dynamic-workspaces).
- Tray: `plugins/bar/widgets/Tray.qml` and `TrayModel.js`. Review the chevron, expanded/hidden items, management popup and its pin/unpin and hide/show actions, an item's context menu, nested menus, keyboard focus, and empty tray. Some applications supply their own platform context menu; its appearance and behavior are not necessarily controlled by the shell theme.
- Launcher and dock: `plugins/dock/Dock.qml`, `DockWindow.qml`, `AppGrid.qml`, `DockModel.js`. Inspect launcher closed/open, search, empty results, all apps, scrolling, hover and dock context/drag states. Carbon's clone and patch are under [integrations/omarchy](../../themes/carbon/integrations/omarchy/); this is distinct from the appearance-only theme.
- Omarchy menu and selectors: `plugins/menu/Menu.qml`, `BarWidget.qml`, `/usr/share/omarchy/default/omarchy/omarchy-menu.jsonc`, and user menu extension above. Review root and submenus, search, selected/disabled entries, input prompts, single/multiple selection, errors and dismissal.
- Bar flyouts: inspect each configured audio, network, Bluetooth, clock/calendar, monitor, power, weather, camera, agents, keyboard and system-update widget; include nested dialogs, sliders, toggles, lists, scrollbars, disconnected devices, permissions and errors. The exact widgets depend on `shell.json`, connected hardware and enabled services.
- Notifications: `plugins/notifications/Service.qml` and neighboring files. Inspect transient toast, hover/timeout, actions, history, empty history and do-not-disturb. Avoid saving private notification contents in documentation.
- OSD and overlays: `plugins/osd/Osd.qml`, `plugins/clipboard/Clipboard.qml`, `plugins/emojis/Emojis.qml`, `plugins/reminders/ReminderFlow.qml`, `plugins/image-picker/ImagePicker.qml`. Review volume/brightness OSD, clipboard search and empty state, emoji search, reminder input, wallpaper picker and cancellation. Clipboard content may be private.
- Authentication and lock: `plugins/polkit/PolkitAgent.qml`, `plugins/lock/Service.qml` and their neighboring QML. Review idle, focused, error and cancellation states in a controlled session. Do not record passwords or intentionally lock a user out.
- Background and screen edges: `plugins/background/Background.qml`, `shell.qml`, `Commons/Style.qml`, Hyprland decoration and gaps. Check theme changes, wallpaper changes, display hotplug, scaling, animation-disabled mode and full-screen windows. Carbon-owned surfaces are mapped in the [Carbon shell design](carbon-shell.md).
- App-owned dialogs, native toolkits, browser chrome, tray icons and third-party plugins are outside the complete control of Omarchy shell tokens. Inventory each application separately when it becomes part of the target theme.

## Captured surfaces

These are live captures from Omarchy 4.6.1-1 on 2026-12-15 using the active theme, cropped to the UI. They document existing Omarchy behavior, not a new theme design. Audio application names are redacted. The OSD was generated with a synthetic value; the Bluetooth capture shows the no-adapter state.

| Surface | Capture | Source and interactions |
| --- | --- | --- |
| Bar and workspace indicator | [Bar](assets/omarchy-4.6.1/bar.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Root menu | [Menu](assets/omarchy-4.6.1/menu-root.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Clock and calendar | [Calendar](assets/omarchy-4.6.1/clock-calendar.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Audio | [Audio panel, redacted](assets/omarchy-4.6.1/audio-panel-redacted.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Bluetooth | [No adapter](assets/omarchy-4.6.1/bluetooth-no-adapter.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Display | [Display panel](assets/omarchy-4.6.1/display-panel.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Power | [Power panel](assets/omarchy-4.6.1/power-panel.png) | [Bar interactions](omarchy-bar-interactions.md) |
| On-screen display | [Synthetic OSD](assets/omarchy-4.6.1/osd-synthetic.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Emoji picker | [Emoji picker](assets/omarchy-4.6.1/emoji-picker.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Reminder entry | [Reminder prompt](assets/omarchy-4.6.1/reminder-prompt.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Screen recording choices | [Recording menu](assets/omarchy-4.6.1/screenrecord-menu.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Hover-revealed indicators | [Indicator hover and recording tooltip](assets/omarchy-4.6.1/indicator-hover.png) | [Indicator interactions](omarchy-bar-interactions.md#indicator-cluster) |
| Clock alternate formats | [Before right click](assets/omarchy-4.6.1/clock-before-right-click.png) · [After right click](assets/omarchy-4.6.1/clock-after-right-click.png) | [Clock interactions](omarchy-bar-interactions.md) |
| World clock | [City and time panel](assets/omarchy-4.6.1/world-clock.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Weather | [Current conditions and forecast](assets/omarchy-4.6.1/weather.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Network | [Connected panel, network details masked](assets/omarchy-4.6.1/network-redacted.png) | [Bar interactions](omarchy-bar-interactions.md) |
| Tray drawer | [Expanded tray](assets/omarchy-4.6.1/tray-expanded.png) · [Pin and hide management](assets/omarchy-4.6.1/tray-manage.png) | [Tray interactions](omarchy-bar-interactions.md) |
| Tray item right-click | [Application context menu, private titles masked](assets/omarchy-4.6.1/tray-app-menu-redacted.png) | [Tray interactions](omarchy-bar-interactions.md) |
| App drawer | [Application grid](assets/omarchy-4.6.1/app-drawer.png) · [Search results](assets/omarchy-4.6.1/app-drawer-search.png) · [App right-click menu](assets/omarchy-4.6.1/app-drawer-context.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Notification | [Synthetic notification](assets/omarchy-4.6.1/notification-synthetic.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Theme picker | [Selected theme preview](assets/omarchy-4.6.1/theme-picker-selected.png) | [Menus and overlays](omarchy-overlay-interactions.md) |
| Lock screen preview | [Password field preview](assets/omarchy-4.6.1/lock-preview.png) | [Menus and overlays](omarchy-overlay-interactions.md) |

Capture is still incomplete. Hardware-specific devices, agent account details, real notifications, actual authentication, multi-monitor and error states remain to be documented visually. Network identifiers and conversation titles are masked in the published captures. The interaction tables distinguish source-inspected behavior from live observations. Keep screenshots containing personal messages, clipboard contents, account information or passwords out of the repository.

The [theme token map](omarchy-theme-tokens.md) records which sources consume each theme layer and where current user overrides take precedence.

## Proposed organization

Keep installable theme data at `themes/<theme>/` with `colors.toml`, `shell.toml`, `backgrounds/` and supported application theme files. Put Carbon-owned UI under `themes/carbon/shell/hypershell/`, Omarchy adapters under `themes/carbon/shell/omarchy/plugins/`, and optional clone patches under `themes/carbon/integrations/omarchy/shell/plugins/`, mirroring the installed source where practical. Keep screenshots and their state descriptions under a dedicated documentation assets directory once captured and reviewed. This is a map of the current layout and a proposal for future work, not authorization to copy the entire Omarchy shell or replace existing user configuration.
