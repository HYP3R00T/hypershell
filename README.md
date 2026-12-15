# HyperShell

A collection of themes, wallpapers, and shell plugins for Omarchy.

Run `mise run site` to open the [interactive website preview](website/).

## Plugins

[**Dynamic Workspaces**](https://github.com/HYP3R00T/omarchy-dynamic-workspaces) and [**Workspace Scenes**](https://github.com/HYP3R00T/omarchy-workspace-scenes) are maintained in separate repositories.

## Themes

No themes are published yet. Each theme will live in its own folder under `themes/`.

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
