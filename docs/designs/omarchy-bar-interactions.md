# Omarchy bar interactions

## Bar interactions and source map (Omarchy 4.6.1-1)

Paths below are relative to `/usr/share/omarchy/shell/`. These behaviors are source-inspected; a right-click that changes system state should be documented without executing it merely to capture a picture. Built-in widget placement and inline widget settings are in `~/.config/omarchy/shell.json`; `~/.config/omarchy/shell.toml` overrides theme surface tokens.

| Surface | Purpose and interaction | Source and visual states to capture |
| --- | --- | --- |
| Workspace numbers | Occupied numbers are fully opaque, inactive empty numbers dimmed, active position is the layout glyph; click another position focuses it, click active cycles layout, scroll cycles existing entries. | `plugins/bar/widgets/Workspaces.qml`; default five slots, extra existing slots, active tiling/scrolling/floating, hover and wheel. The installed dynamic plugin is separate and has its own source. |
| Clock | Left click toggles calendar; right click cycles format; middle click launches time zone menu. | `plugins/panels/clock/BarWidget.qml`, neighboring `Panel.qml`, `Model.js`; bar, calendar open, alternate format, date/month navigation, timezone selector. Widget settings include `format`, `formatAlt`, `verticalFormat`, `verticalFormatAlt`. |
| Weather | Left opens weather details; right sends weather status notification; middle refreshes. | `plugins/panels/weather/BarWidget.qml` and `Panel.qml`; bar condition, open forecast, loading/unavailable, locations and units. |
| World clock | Left toggles world-clock panel; right or middle refreshes. | `plugins/panels/elsewhen/Panel.qml`; city list, selected timezone, empty list and refresh. |
| Audio | Left opens audio panel; right toggles all muted; wheel changes output volume and shows OSD. Panel chooses output and input devices, adjusts each volume and mute. | `plugins/panels/audio/Panel.qml`; output/input sliders and device lists, mute/unmute, dropdowns, unavailable devices, hover and OSD. |
| Network | Click opens/closes network panel; panel offers network status, Wi-Fi, captive portal, password input/show/hide, DNS, Wi-Fi band, copy address, QR and speed-test actions. | `plugins/panels/network/Panel.qml`, `plugins/panels/wifiqr/Panel.qml`, `plugins/panels/speedtest/Panel.qml`; connected, disconnected, scan, password prompt, captive portal, error, dropdown, QR and speed-test views. |
| Bluetooth | Left opens panel; right toggles Bluetooth. Device rows have left selection/expansion and right actions; panel includes discovery and forget. | `plugins/panels/bluetooth/Panel.qml`; enabled/disabled, devices, discovery, pairing and failure, row context. |
| Display | Click toggles panel; wheel adjusts brightness. Panel includes display selection, layout, orientation/rotation menu, scale, resolution, refresh and mirror. | `plugins/panels/monitor/Panel.qml`; brightness, display chooser, arrangement, popup selectors, mirror and rotation. Do not alter user's monitor settings merely for a capture. |
| Power | If battery is present, left opens power panel; right toggles percentage label. Panel shows battery details and power profiles and supported charging limits. | `plugins/panels/power/Panel.qml`; battery/no battery, charging, profiles, limit/top-up and hover. |
| Camera | Left toggles camera panel while visible; controls include reset. | `plugins/panels/camera/Panel.qml`; active/inactive, controls, reset and device/permission cases. |
| Keyboard layout | Left cycles input method if multiple inputs; otherwise a press cycles multiple keyboard layouts. | `plugins/bar/widgets/KeyboardLayout.qml`, `KeyboardLayoutModel.js`; single/multiple layouts and input method tooltip. |
| Microphone | Normal press toggles mute; middle opens audio panel; wheel changes microphone volume. | `plugins/bar/widgets/Microphone.qml`; live, muted, in-use and OSD. |
| System update | Click starts update workflow. | `plugins/bar/widgets/SystemUpdate.qml`; pending update and tooltip. Avoid starting update merely for capture. |
| MV7+ microphone | Left toggles its panel; right or middle toggles mute. | `plugins/panels/mv7plus/Panel.qml`; device present/absent, mute and gain. Requires hardware. |
| Tray chevron and popup | Left or right click on chevron toggles manage popup; rows expose pin/unpin and hide/show, persisted to inline tray settings. Pin and hide are mutually exclusive. | `plugins/bar/widgets/Tray.qml`, `TrayModel.js`; closed/expanded tray, management list, pinned/hidden/normal row, hover, overflow, empty. |
| Individual tray icon | Left activates the app (or opens its menu if `onlyMenu`); right opens its context menu; middle invokes secondary activation; wheel forwards scrolling. Some apps display their own platform menu, so not every menu is shell-themed. | `plugins/bar/widgets/Tray.qml`; icon tooltip, shell-rendered menu, submenu, checked/disabled/separator rows and app-owned context menu. |

### Indicator cluster

`plugins/bar/widgets/Indicators.qml` loads `plugins/bar/indicators/*.qml`. Default entries are `PasswordlessSudo`, `PasswordlessLogin`, `ScreenRecording`, `RemoteSession`, `Reminder`, `NightLight`, `Dnd`, `StayAwake`. Active entries remain visible; inactive entries appear on hover unless `alwaysShow` or tray placement changes that behavior. The `items` (legacy `indicators`) setting changes entries. Each indicator has active/inactive icon and tooltip states; exact availability depends on service and hardware.

| Indicator | Action and source | Capture states |
| --- | --- | --- |
| Stay awake / idle lock | `StayAwake.qml`: toggles idle service. | Active/inactive, hover tooltip. |
| Do not disturb | `Dnd.qml`: toggles notification service DND. | Silent/allow, hover tooltip. |
| Night light | `NightLight.qml`: toggles night-light service. | Day/night, hover. |
| Reminder | `Reminder.qml`: opens reminder flow if none; otherwise opens current reminders. | No reminder, reminder flow, reminder active, reminder list. Avoid recording personal reminders. |
| Screen recording | `ScreenRecording.qml`: inactive opens recording menu; active click stops recording. | Recording menu, active indicator, hover. Avoid starting/stopping an existing recording. |
| Remote session | `RemoteSession.qml`: active-only, status/tooltip; non-pressable. | Active remote session and tooltip, only with deliberate consent. |
| Passwordless login and sudo | `PasswordlessLogin.qml`, `PasswordlessSudo.qml`: shown when granted; pressing disables the respective grant. | Status/tooltip only; do not disable the user's authentication settings to generate screenshots. |

## Live observations on 2026-12-15

Hovering the indicator cluster revealed previously hidden inactive controls; a hovered recording icon showed a tooltip. The tray chevron expanded the icon drawer on hover; left-clicking the chevron opened a card with one row per app and separate Hide and Pin actions. Right-clicking the ChatGPT tray item opened a menu with running, pinned and recent groups and submenu arrows. The application-supplied menu content varies by app.

Right-clicking the clock advanced the displayed format and persisted the change in `shell.json`; the previous format was restored after the observation. The clock calendar, world clock, weather, audio, network, Bluetooth, display and power panels were opened and inspected without changing their controls. Captures and their privacy limitations are linked from the [surface inventory](omarchy-surface-inventory.md#captured-surfaces).
