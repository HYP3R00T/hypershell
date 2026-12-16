# Repository instructions

HypeShell is a theme (Cinder) and six Omarchy shell plugins that turn the desktop into a frame with a notch that is the bar and the hub for everything else. It runs on top of Omarchy without patching it.

## What to read

- **Something broke after an Omarchy update:** start with [maintenance](docs/maintenance.md), then [Omarchy dependencies](docs/omarchy-dependencies.md). The dependency list says which Omarchy file each piece relies on and how to check it.
- **How the pieces fit:** [architecture](docs/architecture.md).
- **Why something is the way it is:** [decisions](docs/decisions.md). Don't undo a recorded decision without asking.
- **One plugin or the theme:** its own README in `plugins/<id>/` or `themes/cinder/`.
- **Tooling, checks and the website:** the [development guide](docs/development.md) and the [website README](website/README.md).

## Rules for HypeShell code

- Never edit, copy over or hook anything under `/usr/share/omarchy`. Use plugin APIs, `omarchy` commands and user files. When a fix needs an Omarchy internal, record it in [Omarchy dependencies](docs/omarchy-dependencies.md) with a check and a fallback.
- Install plugins by copying (`mise run install-plugins`), never by symlink. Install the theme with `mise run install-theme cinder`, never `omarchy theme install`.
- Only `plugins/hyperoot.settings/bin/apply-theme.sh` writes `~/.config/hypershell/settings.toml` and `~/.config/omarchy/themes/cinder/`.
- Frameshell (GPL-3.0) is a visual reference only. Reimplement behaviours; never copy its code or images.
- Before adding a key binding, check `hyprctl binds -j` and `~/.config/hypr/bindings.lua` for clashes.
- Update the affected README, [architecture](docs/architecture.md) and [Omarchy dependencies](docs/omarchy-dependencies.md) in the same commit as the change.

## Operating boundaries

- Inspect existing changes before editing and preserve unrelated work. Get explicit authorization before overwriting unrelated work or running destructive commands.
- Ask before expanding scope, adding dependencies, changing public interfaces, performing migrations, or taking difficult-to-reverse actions.
- Commit, push, open a pull request, merge, or change external systems only when explicitly requested.
- Keep secrets, credentials, private data, and local `.env` contents out of commits.
- Report important assumptions, risks, limitations, and verification results in the handoff.
