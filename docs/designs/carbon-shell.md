# Carbon shell design

Carbon is an Omarchy theme with an optional Quickshell desktop. Carbon draws the frame, top panel, and notification corner. Omarchy supplies the dock, tray widget, and embedded control panels, and manages theme and wallpaper application.

**Settings review** Proposal awaiting approval. **Implementation** Frame unimplemented.

## Find the current code

### Startup and appearance

- The shared Carbon composition creates the surfaces, selects the first Quickshell screen, and follows Omarchy's active theme and Hyprland's animation and gap settings. Omarchy loads this composition through its full-bar plugin interface. The hook selects HyperShell for Carbon and restores the previous bar on exit. A user path unit also runs the hook when Omarchy saves the theme name, so bar selection can finish while Omarchy updates app colors. [CarbonShell.qml](../../themes/carbon/shell/hypershell/CarbonShell.qml) · [Omarchy bar entry point](../../themes/carbon/shell/HyperShellBar.qml) · [Theme and login hook](../../themes/carbon/integrations/omarchy/linear-carbon-notch) · [Theme watcher](../../themes/carbon/integrations/omarchy/hypershell-theme.path)
- The palette defines the base colors. The QML reader exposes color roles to Carbon's shell, and the shell TOML styles the Omarchy surfaces still in use. [colors.toml](../../themes/carbon/colors.toml) · [CarbonPalette.qml](../../themes/carbon/shell/hypershell/CarbonPalette.qml) · [shell.toml](../../themes/carbon/shell.toml)
- Firefox and Zen profiles can import Carbon's browser stylesheet from Omarchy's active theme directory. Gecko loads it when the browser starts and returns to the profile's own theme when the import is absent. [Browser stylesheet](../../themes/carbon/hypershell-gecko.css) · [Profile setup](../../themes/carbon/README.md#follow-carbon-in-firefox-and-zen)
- Hyprland applies window borders, gaps, and rounding. QML draws the bezel and the curved joins between attached surfaces. [hyprland.lua](../../themes/carbon/hyprland.lua) · [DesktopFrame.qml](../../themes/carbon/shell/hypershell/DesktopFrame.qml) · [FrameShoulder.qml](../../themes/carbon/shell/hypershell/FrameShoulder.qml)

### Top panel and quick controls

- The top panel handles placement, gapless hover reveal, and workspace data. Its content draws the clock, workspace marks, layout, battery, and expanding controls. The expanded controls host Omarchy's configured Indicators widget. [TopPanel.qml](../../themes/carbon/shell/hypershell/top-panel/TopPanel.qml) · [TopPanelContent.qml](../../themes/carbon/shell/hypershell/top-panel/TopPanelContent.qml) · [NotchControlCenter.qml](../../themes/carbon/shell/hypershell/top-panel/NotchControlCenter.qml)
- The controls cover audio, displays, power, Ethernet, agents, and weather. The Python helper reads palette and agent data, fetches weather, and handles the Quake console tint. [SystemControls.qml](../../themes/carbon/shell/hypershell/top-panel/SystemControls.qml) · [notch-data.py](../../themes/carbon/shell/hypershell/notch-data.py)

### Dock, tray, and calendar

- Carbon's [extended-dock.patch](../../themes/carbon/integrations/omarchy/shell/plugins/dock/extended-dock.patch) and [CarbonDockExtras.qml](../../themes/carbon/integrations/omarchy/shell/plugins/dock/CarbonDockExtras.qml) extend Omarchy's dock (`hyperoot.dock`) into an end-to-end 42 px bar on `bottom`, `left`, or `right` (following `dock.visibility` and `dock.background`: `auto`, `glassy`, `none`) with the tray and date/calendar trigger embedded in the same `PanelWindow` layer. `DesktopFrame.qml` places curved `FrameShoulder`s on whichever edge the dock occupies.
- Calendar and other widget panels route through the bar adapter. Their appearance and interactions require live verification when the host layout changes.

### Notifications and panel motion

- The top-right corner handles hover previews, pinning, arrivals, and history. The optional bridge connects Carbon's presentation to Omarchy's running notification service. [NotificationCorner.qml](../../themes/carbon/shell/hypershell/NotificationCorner.qml) · [Notification bridge](../../themes/carbon/integrations/omarchy/shell/plugins/notifications/notification-service-bridge.py)
- Each panel decides when to open or dismiss. The shared animation supplies the progress panels use to size or position themselves. [PanelReveal.qml](../../themes/carbon/shell/hypershell/PanelReveal.qml)

### Frame, bar, and embedded panels

The bezel and the bar are separate responsibilities. `DesktopFrame.qml` paints the screen-edge frame; `HyperShellBar.qml` implements Omarchy's full-bar contract and supplies widget routing. They can share colors and appear as one continuous frame without making the frame itself responsible for widget settings, popup routing, or shortcuts.

`OmarchyWidgetHost.qml` instantiates a configured Omarchy widget and supplies a facade with bar properties and operations. `OmarchyBarAdapter.qml` locates those widget instances and their panels; `NotchControlCenter.qml` embeds an Omarchy panel's content in the Carbon control center. The Python `notch-data.py` helper supplies data for Carbon's standalone fallback, including weather and agent summaries; it does not provide all of the corresponding Omarchy widget interactions.

Carbon should retain the installed Omarchy panel's own controls and data handling when restyling it. In particular, weather location editing belongs to Omarchy's weather panel, not the fallback forecast summary. The adapter follows loaded QML `Loader.item` objects when locating a panel, and the control center retries lazy panel discovery for a bounded period. In the live Carbon session, weather city search returned suggestions; audio, network, display, Bluetooth, power, world clock, and agents panels opened. This change alone does not establish complete feature parity across every Omarchy surface.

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
