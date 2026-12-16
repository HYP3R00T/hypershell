# Development

Run commands from the repository root unless noted. [Contributing](../CONTRIBUTING.md) covers branches, commits, and pull requests. [AGENTS.md](../AGENTS.md) covers agent boundaries.

## Set up the tools

Install Git, Bash, and Mise, then activate Mise in Bash or Zsh. Review [mise.toml](../mise.toml), then run:

```sh
mise trust mise.toml
mise install
```

[mise.lock](../mise.lock) records tool versions. The Mise [entry hook](../scripts/enter_project.sh) can set up the local Git hooks and install Commitizen when uv is available.

## Work on a change

Read the affected source, its README and [architecture](architecture.md). Keep the change focused, run the relevant checks, and update any docs affected by the change.

## Repository checks

- Before pushing, run `prek run --all-files`. For new or specific files, use `prek run --files PATH …`.
- For Markdown, run `rumdl check PATH …` and verify links and headings.
- For Bash, run `shellcheck PATH …`.
- For the website, run `pnpm check` and `pnpm build` from `website/`.
- For theme or shell behavior, exercise the affected surface in Omarchy. Check startup and theme switching when relevant.

[Prek's configuration](../.pre-commit-config.yaml) defines the hooks. Some fix whitespace and line endings, so review the diff after running them. Commitizen checks commit messages.

## Website

Run `mise exec -- pnpm --dir website install --frozen-lockfile` to install dependencies. Run `mise run site` to open the preview. Use `mise run biome` to apply Biome fixes or `mise run dicon -- ICON` to add an SVGRepo icon. [Website CI](../.github/workflows/website.yml) checks and builds the site and deploys from `main`.

## Omarchy

Installing changes the running desktop.

- `mise run install-plugins` copies every plugin in `plugins/` to `~/.config/omarchy/plugins/`, validates each and restarts the shell. `./scripts/install-plugins.sh <id>…` installs only those.
- `mise run install-theme cinder` copies the theme's defaults to `~/.local/share/hypershell/themes/cinder/` and builds `~/.config/omarchy/themes/cinder/` with the user's settings. Run it after every theme edit.
- `qs log -p /usr/share/omarchy/shell` shows the shell log; filter it for `hyperoot`.

After an Omarchy update, follow [maintenance](maintenance.md). See the [wallpaper instructions](../README.md#install-standalone-wallpapers) for standalone wallpapers.

## Documentation

- [Architecture](architecture.md) describes how the pieces fit and must match the code.
- [Omarchy dependencies](omarchy-dependencies.md) lists every Omarchy behaviour the code relies on, with a check. Add an entry when code starts relying on something new.
- [Maintenance](maintenance.md) is the post-update check.
- [Decisions](decisions.md) records the owner's choices, newest first.
- Each plugin README follows one format: what it does, install, settings, and what it relies on.

Keep prose paragraphs on one source line. Use headings and lists for explanations. Reserve tables for short comparisons or lookups, and preserve structural line breaks in tables and code blocks.
