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

Read the affected source and [design](designs/SITEMAP.md). Keep the change focused, run the relevant checks, and update any docs affected by the change.

## Repository checks

- Before pushing, run `prek run --all-files`. For new or specific files, use `prek run --files PATH …`.
- For Markdown, run `rumdl check PATH …` and verify links and headings.
- For Bash, run `shellcheck PATH …`.
- For the website, run `pnpm check` and `pnpm build` from `website/`.
- For Carbon shell behavior, exercise the affected surface in Omarchy. Check startup and theme switching when relevant.

[Prek's configuration](../.pre-commit-config.yaml) defines the hooks. Some fix whitespace and line endings, so review the diff after running them. Commitizen checks commit messages.

## Website

Run `mise exec -- pnpm --dir website install --frozen-lockfile` to install dependencies. Run `mise run site` to open the preview. Use `mise run biome` to apply Biome fixes or `mise run dicon -- ICON` to add an SVGRepo icon. [Website CI](../.github/workflows/website.yml) checks and builds the site and deploys from `main`.

## Carbon and Omarchy

Follow the [Carbon guide](../themes/carbon/README.md) to install and preview the theme. The [shell design](designs/carbon-shell.md#find-the-current-code) maps the QML and integrations. Applying Carbon changes the active desktop. See the [wallpaper instructions](../README.md#install-standalone-wallpapers) for standalone wallpapers.

## Designs and documentation

Keep feature designs in [docs/designs/](designs/SITEMAP.md) and register them in the index. Record review and implementation status separately. Put requirements, decisions, trade-offs, and verification in the owning design. Keep prose paragraphs on one source line. Use headings and lists for explanations. Reserve tables for short comparisons or lookups, and preserve structural line breaks in tables and code blocks.
