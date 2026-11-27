# Carbon

Carbon is an Omarchy theme with charcoal surfaces, blue accents, and a matching
wallpaper. Omarchy uses `colors.toml` to apply Carbon to supported apps,
including terminals, Neovim, VS Code, and btop. The optional Carbon shell adds
a desktop frame, compact top panel, and full-width bottom dock.

![Carbon desktop with its top panel, terminal, and Neovim](carbon.webp)

## Install

From this directory on an Omarchy workstation, copy the theme files into Omarchy's themes directory and select Carbon. This updates local files with matching names.

```sh
theme_dir="$HOME/.config/omarchy/themes/carbon"
mkdir -p "$theme_dir"
cp -R backgrounds shell integrations chromium.theme colors.toml hyprland.lua icons.theme preview.png shell.toml "$theme_dir/"
omarchy theme set "Carbon"
```

Carbon includes SVGs for its shell controls. Omarchy reads `icons.theme` to
select the separate `Yaru-purple-dark` system icon theme. The
`yaru-icon-theme` package included in stock Omarchy supplies it.

## Enable the Carbon shell

With Quickshell and Python 3.11 or newer installed, run these commands from
this directory.

```sh
omarchy hook install theme-set integrations/omarchy/linear-carbon-notch
omarchy hook install post-boot integrations/omarchy/linear-carbon-notch
omarchy theme set "Carbon"
```

When upgrading from an older Carbon checkout, reinstall both hooks before
selecting Carbon. Omarchy copies hook files, and these commands replace the
installed copies with hooks that launch `shell/shell.qml` directly.

Selecting Carbon starts its panels. Switching themes stops them and restores
the Omarchy bar if Carbon hid it. The same setup runs at login.

| Surface | Location and interaction |
| --- | --- |
| Desktop frame | The bezel follows the screen edges. Tiled windows are inset from it and have rounded corners. |
| Top panel | The compact panel sits at top center. Click to expand system controls. In gapless mode, hover at the top edge to reveal the panel. |
| Bottom dock | The full-width strip shows the launcher, apps, tray, and date. Click the date to open the bottom-right calendar. Click outside or press Escape to close it. |
| Notifications | Hover at the top-right corner for a preview that closes when the pointer leaves. Click to pin the drawer. Click the corner again, click outside, or press Escape to close it. Arrivals can briefly open a preview. |

The top panel shows workspaces on its monitor. If your Hyprland configuration
supplies a dynamic workspace model, Carbon uses it automatically.

`shell/shell.qml` composes the desktop frame, panels, and notification corner.
Use QML anchors to place a surface at the left, center, or right of any row.
Each surface owns its trigger and dismissal rules. `shell/PanelReveal.qml`
animates opening and closing with the same easing. A surface can supply its
own duration or follow Hyprland's animations setting. Omarchy hooks, plugin
patches, and setup scripts live in `integrations/omarchy/`.

## Use the bottom-attached app launcher

Run `integrations/omarchy/setup-app-launcher` once to install the dock clone. It updates Omarchy's app grid to open as a compact search box on Carbon. Type to widen the launcher and show matches, or choose **All apps** to browse. The stock layout is used with other themes. The **Apps** entry points and existing Super keybindings continue to call Omarchy's launcher.

Run the setup script again after an Omarchy update to refresh the clone.

## Use the bottom-attached Omarchy menu

Run `integrations/omarchy/setup-omarchy-menu` once from this directory. The Carbon layout puts the stock menu sections beside their commands and keeps the native wallpaper selector. Other themes and script-driven selectors use Omarchy's default layout. Run the setup script again after an Omarchy update to refresh the clone.

## Use the notification corner for arrivals

Run `integrations/omarchy/setup-notification-corner` once from this directory. It creates a local clone of Omarchy's notification plugin so the Carbon corner can show new arrivals and the history in the same place. The clone uses Omarchy's regular presentation on other themes. Run the setup script again after an Omarchy update to refresh the clone.

## License

[MIT](LICENSE)
