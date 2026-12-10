# Carbon shell design

Carbon is an Omarchy theme with an optional Quickshell desktop. Carbon draws the frame, top panel, dock, calendar, and notifications. Omarchy manages theme and wallpaper application and owns the notification service.

**Settings review** Proposal awaiting approval. **Implementation** Frame unimplemented.

## Find the current code

### Startup and appearance

- The shared Carbon composition creates the surfaces, selects the first Quickshell screen, and follows Omarchy's active theme and Hyprland's animation and gap settings. Omarchy loads this composition through its full-bar plugin interface. The hook selects HyperShell for Carbon and restores the previous bar on exit. A user path unit also runs the hook when Omarchy saves the theme name, so bar selection can finish while Omarchy updates app colors. [CarbonShell.qml](../../themes/carbon/shell/CarbonShell.qml) · [Omarchy bar entry point](../../themes/carbon/shell/HyperShellBar.qml) · [Theme and login hook](../../themes/carbon/integrations/omarchy/linear-carbon-notch) · [Theme watcher](../../themes/carbon/integrations/omarchy/hypershell-theme.path)
- The palette defines the base colors. The QML reader exposes color roles to Carbon's shell, and the shell TOML styles the Omarchy surfaces still in use. [colors.toml](../../themes/carbon/colors.toml) · [CarbonPalette.qml](../../themes/carbon/shell/CarbonPalette.qml) · [shell.toml](../../themes/carbon/shell.toml)
- Firefox and Zen profiles can import Carbon's browser stylesheet from Omarchy's active theme directory. Gecko loads it when the browser starts and returns to the profile's own theme when the import is absent. [Browser stylesheet](../../themes/carbon/hypershell-gecko.css) · [Profile setup](../../themes/carbon/README.md#follow-carbon-in-firefox-and-zen)
- Hyprland applies window borders, gaps, and rounding. QML draws the bezel and the curved joins between attached surfaces. [hyprland.lua](../../themes/carbon/hyprland.lua) · [DesktopFrame.qml](../../themes/carbon/shell/DesktopFrame.qml) · [FrameShoulder.qml](../../themes/carbon/shell/FrameShoulder.qml)

### Top panel and quick controls

- The top panel handles placement, gapless hover reveal, and workspace data. Its content draws the clock, workspace marks, layout, battery, and expanding controls. The expanded controls host Omarchy's configured Indicators widget. [TopPanel.qml](../../themes/carbon/shell/top-panel/TopPanel.qml) · [TopPanelContent.qml](../../themes/carbon/shell/top-panel/TopPanelContent.qml) · [NotchControlCenter.qml](../../themes/carbon/shell/top-panel/NotchControlCenter.qml)
- The controls cover audio, displays, power, Ethernet, agents, and weather. The Python helper reads palette and agent data, fetches weather, and handles the Quake console tint. [SystemControls.qml](../../themes/carbon/shell/top-panel/SystemControls.qml) · [notch-data.py](../../themes/carbon/shell/notch-data.py)

### Dock and calendar

- The dock shows running and pinned apps, persists pins, and opens the launcher. A separate component draws tray context menus. [BottomDock.qml](../../themes/carbon/shell/dock/BottomDock.qml) · [TrayMenu.qml](../../themes/carbon/shell/dock/TrayMenu.qml)
- The date button in the dock opens the calendar. The popup handles placement and dismissal. The month grid uses Omarchy's calendar logic and week-start setting. [BottomDock.qml](../../themes/carbon/shell/dock/BottomDock.qml) · [CalendarPopup.qml](../../themes/carbon/shell/dock/CalendarPopup.qml) · [PanelCalendar.qml](../../themes/carbon/shell/dock/PanelCalendar.qml)

### Notifications and panel motion

- The top-right corner handles hover previews, pinning, arrivals, and history. The optional bridge connects Carbon's presentation to Omarchy's running notification service. [NotificationCorner.qml](../../themes/carbon/shell/NotificationCorner.qml) · [Notification bridge](../../themes/carbon/integrations/omarchy/notification-service-bridge.py)
- Each panel decides when to open or dismiss. The shared animation supplies the progress panels use to size or position themselves. [PanelReveal.qml](../../themes/carbon/shell/PanelReveal.qml)

### Omarchy integration

The integration directory contains the login and theme-change hook and the optional launcher, menu, and notification adapters. [Omarchy integration files](../../themes/carbon/integrations/omarchy/)

## Proposed Settings window

Design the window frame first. Start with a title, category navigation, and a content area. Use Carbon's colors and agree on resize behavior, keyboard focus, and navigation before selecting the first settings. A prototype can use sample pages to exercise the frame.

On Omarchy, `Super+Space` continues to open the **Omarchy menu**. A **HyperShell Settings** action in Carbon's top panel is a proposed entry point for the separate window. Its final placement is open. Opening Settings again should focus the existing window.

Frameshell is the interaction reference. It keeps quick actions at the edges and puts deeper choices in a separate window. HyperShell will use Carbon's own layout and build on the shell components it already has. [Frameshell showcase](https://github.com/Swapy-y/Frameshell#showcase)

### Responsibilities

- **Theme.** Provide colors, wallpaper assets, and appearance defaults.
- **Shell surfaces.** Handle placement, reveal, and interaction. The calendar and notification drawer can share an edge container later while keeping their own click, hover, and arrival rules.
- **Settings.** Handle window navigation, keyboard focus, and page content. Each control shares its state and action with any equivalent quick control.
- **Preferences.** Give each value one writer. Keep user preferences separate from theme defaults and preserve app pins across theme switches. Introduce storage when a real control needs it.
- **Integrations.** Omarchy applies themes and wallpapers and receives notifications. Route future system controls through their existing services and show when a service is unavailable.

Dock pins and notification arrival previews are candidates for the first working pages after the frame. Appearance, layout, connectivity, and devices can follow as individual features. The frame can be evaluated independently of those pages.

### Alternatives

- Grow the existing top-panel controls. This keeps settings close to their triggers but leaves less room for detailed pages.
- Put Carbon settings inside the Omarchy menu. This makes them reachable from an established shortcut and would couple navigation to Omarchy's menu.
- Open a separate window. This is the current proposal because it gives Carbon room for its own settings while preserving the Omarchy entry point.

### Verification for the frame

- On stock Omarchy, open, resize, navigate, and close the Settings window with the keyboard and pointer.
- Open Settings twice and check that the same window receives focus.
- Verify that `Super+Space` opens the Omarchy menu with Settings both open and closed. If Carbon's optional menu adapter is installed, repeat the check with it enabled.
- Switch away from Carbon and verify that its optional shell hands control back to Omarchy.
