# Carbon

Carbon is an Omarchy theme with charcoal surfaces, blue accents, and a matching
wallpaper. Omarchy uses `colors.toml` to apply Carbon to supported apps,
including terminals, Neovim, VS Code, and btop. The optional Carbon shell adds a desktop frame and compact top panel. Omarchy supplies the bottom dock.

![Carbon desktop with its top panel, terminal, and Neovim](carbon.webp)

See the [Carbon shell design](../../docs/designs/carbon-shell.md) for the panel source map and proposed Settings window.

The appearance theme and optional Carbon shell are separate integrations. Omarchy’s Git theme installer filters Lua and does not install the shell plugin.

The shell keeps Carbon-owned components in `shell/hypershell/` and its Omarchy bar adapters in `shell/omarchy/plugins/bar/`. The latter path follows Omarchy’s installed plugin structure. Omarchy plugin patches and the notification bridge follow the same structure under `integrations/omarchy/shell/plugins/`. Theme files remain at the Carbon root for Omarchy to load.

## Install

From this directory on an Omarchy workstation, copy the theme files into Omarchy's themes directory and select Carbon. This updates local files with matching names.

```sh
theme_dir="$HOME/.config/omarchy/themes/carbon"
mkdir -p "$theme_dir"
cp -R backgrounds shell integrations chromium.theme colors.toml hyprland.lua hypershell-gecko.css icons.theme preview.png shell.toml "$theme_dir/"
omarchy theme set "Carbon"
```

Carbon includes SVGs for its shell controls. Omarchy reads `icons.theme` to
select the separate `Yaru-purple-dark` system icon theme. The
`yaru-icon-theme` package included in stock Omarchy supplies it.

## Enable the Carbon shell

With Quickshell, Python 3.11 or newer, and an Omarchy version that supports
full-bar plugins, run these commands from this directory. They install the
HyperShell plugin and replace earlier copies of Carbon's hooks.

```sh
plugin_dir="$HOME/.config/omarchy/plugins/hypershell.bar"
omarchy plugin validate ./shell
mkdir -p "$plugin_dir"
cp -R shell/. "$plugin_dir/"
omarchy-shell shell rescanPlugins
omarchy hook install theme-set integrations/omarchy/linear-carbon-notch
omarchy hook install post-boot integrations/omarchy/linear-carbon-notch
omarchy hook install post-boot integrations/omarchy/hypershell-browser-theme
install -Dm644 integrations/omarchy/hypershell-theme.path "$HOME/.config/systemd/user/hypershell-theme.path"
install -Dm644 integrations/omarchy/hypershell-theme.service "$HOME/.config/systemd/user/hypershell-theme.service"
systemctl --user daemon-reload
systemctl --user enable --now hypershell-theme.path
omarchy theme set "Carbon"
omarchy-hook post-boot
```

Selecting Carbon loads HyperShell as Omarchy's active bar and unloads the
previous bar. The same setup runs at login. Switching to another theme
restores the previous bar, or Omarchy's built-in bar if that plugin was removed.
The user path unit detects the applied theme even when Omarchy is still updating
app colors. Repeat the installation commands to update an existing installation.

Carbon supplies a charcoal browser frame using Omarchy's `chromium.theme`
format. The theme watcher updates Omarchy's color policy for installed Brave,
Brave Origin, Chromium, Chrome, and Edge.

- **Desktop frame.** The bezel follows the screen edges. Tiled windows sit inside it with rounded corners.
- **Top panel.** Click the compact panel at top center to expand system controls. In gapless mode, hover at the top edge to reveal it.
- **Extended dock.** Run `integrations/omarchy/setup-app-launcher` and enable the cloned dock plugin so Omarchy's dock extends end-to-end as a 42 px bar on `bottom`, `left`, or `right`, honoring `always`, `first-app`, `hidden`, `off` and `auto`, `glassy`, or `none` backgrounds, with the tray and calendar integrated in the same layer.
- **Tray.** The tray chevron sits at the end of the extended dock bar beside the date button. Click the chevron to reveal tray icons, or click the date to toggle the calendar.
- **Notifications.** Hover at the top-right corner to preview notifications. The preview closes when the pointer leaves. Click to pin the drawer. Click the corner again, click outside, or press Escape to close it. Arrivals can also briefly open a preview.
- **Transparency.** Carbon Settings saves one fill opacity and blur in `~/.config/omarchy/hypershell-carbon.json`. The frame, notch, corners, and dock bar read it directly, and `shell/hypershell/carbon-surfaces.py` copies it into the active theme's `shell.toml` so Omarchy's launcher, menus, popups, and notifications match. Every surface blurs what is behind it, windows included. While the frame is see-through, tiles, highlights, and tracks inside these surfaces use a light wash rather than solid grey, and dialogs blur only their card.

The top panel shows workspaces on its monitor. If your Hyprland configuration
supplies a dynamic workspace model, Carbon uses it automatically.
When the bar's left section includes Dynamic Workspaces or Omarchy's workspace
widget, Carbon shows it in the top panel in place of the workspace marks. Click
the active Dynamic Workspaces indicator to cycle its layout.
When Omarchy's Indicators widget is configured on the bar, Carbon places it in
the expanded top panel as equally spaced buttons that fill the row. Its
available inactive indicators stay visible there.

`shell/hypershell/CarbonShell.qml` composes the desktop frame, top panel, tray placement, and notification corner. Omarchy owns the dock. The top-panel components live in `shell/hypershell/top-panel/`;
shared Carbon components live in `shell/hypershell/`, Omarchy bar adapters live in `shell/omarchy/plugins/bar/`, and the plugin entry point remains in `shell/`.
Use QML anchors to place a surface at the left, center, or right of any row.
Each surface owns its trigger and dismissal rules. `shell/hypershell/PanelReveal.qml`
animates opening and closing with the same easing. A surface can supply its
own duration or follow Hyprland's animations setting. Omarchy hooks, plugin
patches, and setup scripts live in `integrations/omarchy/`.

The control center hosts Omarchy's installed built-in widgets. If an Omarchy
version leaves a configured widget without a component after switching bars,
Carbon loads that first-party widget from its installed manifest after a short
delay. It prefers the shell's registry whenever a component is available; no
copies of the built-in panels are bundled with Carbon.

## Follow Carbon in Firefox and Zen

In the browser, open `about:profiles` and copy the **Root Directory** of the
profile you want to theme. Run this from the Carbon directory with that path:

```sh
integrations/omarchy/setup-gecko-theme "/absolute/path/to/browser/profile"
```

In that profile, set `toolkit.legacyUserProfileCustomizations.stylesheets` to
`true` in `about:config`. Restart the browser after setup and after switching
desktop themes. The browser loads the charcoal and blue accents when Carbon
is active and returns to its selected theme when you restart it under another
desktop theme. The import only styles the browser window, and the setup
preserves the profile's existing theme, Zen workspace colors, and CSS rules.
Remove the `hypershell-gecko.css` import from `chrome/userChrome.css` to opt out.

## Use the bottom-attached app launcher

Run `integrations/omarchy/setup-app-launcher` to install or update the dock clone. On Carbon, Omarchy's app grid grows up from the dock as a compact search box and retracts into the dock on dismissal. Type to widen it and show matches, or choose **All apps** to browse. The stock layout is used with other themes. The **Apps** entry points and existing Super keybindings continue to call Omarchy's launcher.

Run the setup script again after an Omarchy update to refresh the clone.
To check compatibility without changing the installed clone or restarting the shell,
run `integrations/omarchy/setup-app-launcher --check`. If the existing clone has
local changes, reconcile them before updating; the installer preserves them.
The installer applies a small patch so the Omarchy dock appears only on floating
workspaces, while taking the rest of the dock window from the installed Omarchy
version. An existing `.carbon-local-DockWindow.qml` overlay is retained as a
backup but no longer loaded. The compatibility check fails if a patch no longer
applies after an Omarchy update. Named floating workspaces also require the
current Dynamic Workspaces backend, loaded by Hyprland; without it the dock
cannot determine their layout.

## Use the bottom-attached Omarchy menu

Run `integrations/omarchy/setup-omarchy-menu` from this directory to install or update the menu clone. Carbon's menu uses the same dock-edge reveal as the app search and puts the stock menu sections beside their commands. Other themes and script-driven selectors use Omarchy's default layout. Run the setup script again after an Omarchy update to refresh the clone.

Run `integrations/omarchy/setup-omarchy-menu --check` to validate the patch
against the installed Omarchy menu without changing the clone or restarting
the shell.

## Use the notification corner for arrivals

Run `integrations/omarchy/setup-notification-corner` once from this directory. It creates a local clone of Omarchy's notification plugin so the Carbon corner can show new arrivals and the history in the same place. The clone uses Omarchy's regular presentation on other themes. Run the setup script again after an Omarchy update to refresh the clone.

Run `integrations/omarchy/setup-notification-corner --check` to check compatibility
without changing the installed clone or restarting the shell. Both checks validate
the generated plugin and source patch points, not the live behavior. They were
last verified against Omarchy 4.6.1-1.

## License

[MIT](LICENSE)
