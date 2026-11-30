# Repository instructions

## What to read

- Start with the [development guide](docs/development.md) for tooling, checks, and documentation maintenance.
- For Carbon, read the [theme guide](themes/carbon/README.md) before changing theme files, Quickshell surfaces, or Omarchy integrations.
- For the website, read the [website README](website/README.md) and inspect the affected Astro pages and TypeScript.
- Use the [design index](docs/designs/SITEMAP.md) to find relevant designs and their status. Follow the closest applicable `AGENTS.md`.

## Operating boundaries

- Inspect existing changes before editing and preserve unrelated work. Get explicit authorization before overwriting unrelated work or running destructive commands.
- Ask before expanding scope, adding dependencies, changing public interfaces, performing migrations, or taking difficult-to-reverse actions.
- Commit, push, open a pull request, merge, or change external systems only when explicitly requested.
- Keep secrets, credentials, private data, and local `.env` contents out of commits.
- Report important assumptions, risks, limitations, and verification results in the handoff.
