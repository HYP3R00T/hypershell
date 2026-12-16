# HyperShell

A collection of themes, wallpapers, and shell plugins for Omarchy.

Run `mise run site` to open the [interactive website preview](website/).

## Plugins

- [**Bar Dock**](plugins/hyperoot.dock/) - pinned and running apps from Omarchy's dock, shown in the bar.
- [**Screen Frame**](plugins/hyperoot.frame/) - a solid frame with rounded inner corners around the desktop, for themes that opt in (Cinder).
- [**Notch Bar**](plugins/hyperoot.bar/) - a replacement bar: a notch hanging from the frame that opens into a control centre with your bar widgets and their panels, plus a bottom strip and a notification corner that new notifications slide out of, or a plain bar on other themes.
- [**Notch Launcher**](plugins/hyperoot.launcher/) - an app search card that grows out of the notch (Super+Space).
- [**Bottom Menu**](plugins/hyperoot.menu/) - Omarchy's menu as a card with a sidebar (Super+Alt+Space).
- [**HypeShell Settings**](plugins/hyperoot.settings/) - a settings window for the accent and palette (Super+Ctrl+/).

Install or update every plugin in `plugins/` with `mise run install-plugins`. It copies each folder into `~/.config/omarchy/plugins/`, validates it, and restarts the shell; enable a new one once with `omarchy plugin enable <id>`, or select the bar with `omarchy bar use hyperoot.bar`.

[**Dynamic Workspaces**](https://github.com/HYP3R00T/omarchy-dynamic-workspaces) and [**Workspace Scenes**](https://github.com/HYP3R00T/omarchy-workspace-scenes) are maintained in separate repositories.

## Themes

Each theme lives in its own folder under `themes/`.

- [**Cinder**](themes/cinder/) - a frame-style theme with pure black and neutral grey surfaces and a neutral accent you can change. Draws its frame and notch through the Screen Frame and Notch Bar plugins; see the [architecture](docs/architecture.md).

## Install standalone wallpapers

Put images or videos in `wallpapers/`, then run this from the repository root:

```sh
mise run install-wallpapers
```

You can also run `./scripts/install-wallpaper.sh` directly. Both commands copy
all supported files into the active theme's personal Omarchy wallpaper folder.
Files in subfolders appear together in the picker, so each filename must be
unique. Running the command again updates matching files by name and keeps
other wallpapers in that folder. Press **Super + Ctrl + W** to choose one.

## Repository layout

| Directory | Contents |
| --- | --- |
| `themes/` | One folder per theme, including its matching wallpapers |
| `plugins/` | One folder per Omarchy shell plugin |
| `wallpapers/` | Standalone wallpapers and [artist credits](wallpapers/CREDITS.md); Cinder's own are in `themes/cinder/backgrounds/` |

See the [development guide](docs/development.md) for setup and verification, the [architecture](docs/architecture.md) for how the pieces fit, [maintenance](docs/maintenance.md) for the check after an Omarchy update, and [Contributing](CONTRIBUTING.md) for submitting changes. See [LICENSE](LICENSE) for licensing.
