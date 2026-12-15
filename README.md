# HyperShell

A collection of themes, wallpapers, and shell plugins for Omarchy.

Run `mise run site` to open the [interactive website preview](website/).

## Plugins

[**Dynamic Workspaces**](https://github.com/HYP3R00T/omarchy-dynamic-workspaces) and [**Workspace Scenes**](https://github.com/HYP3R00T/omarchy-workspace-scenes) are maintained in separate repositories.

## Themes

[**Carbon**](themes/carbon/) pairs charcoal surfaces with blue accents and
muted syntax colors.
It includes a matching wallpaper and colors for the shell, Hyprland, the
terminal, and Chromium-family browsers.

![Carbon desktop preview](themes/carbon/carbon.webp)

### Install Carbon

Follow the [Carbon installation guide](themes/carbon/README.md) to apply the theme
and enable the optional desktop panels.

### Develop Carbon locally

From the repository root, link the theme into Omarchy's theme directory. If
that destination already contains a theme folder, move it aside first.

```sh
mkdir -p "$HOME/.config/omarchy/themes"
ln -sT "$PWD/themes/carbon" "$HOME/.config/omarchy/themes/carbon"
```

Edit the files in `themes/carbon/` and run `omarchy theme set "Carbon"`
to preview your changes. Omarchy rebuilds its active theme when you run that
command, including the generated application colors and wallpaper.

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
| `wallpapers/` | Standalone wallpapers and [artist credits](wallpapers/CREDITS.md) |

See the [development guide](docs/development.md) for setup and verification, the [design index](docs/designs/SITEMAP.md) for feature designs, and [Contributing](CONTRIBUTING.md) for submitting changes. See [LICENSE](LICENSE) for licensing.
