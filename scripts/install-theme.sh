#!/usr/bin/env bash
# Install a repository theme for HypeShell Settings: copy its defaults to
# ~/.local/share/hypershell/themes/<theme>, then build the theme Omarchy
# applies, ~/.config/omarchy/themes/<theme>, from those defaults and the
# user's choices in ~/.config/hypershell/settings.toml. The built theme is
# refreshed when it is the current one. Rerun this after editing the theme.
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
theme=${1:-cinder}
if [[ ! $theme =~ ^[a-z0-9][a-z0-9-]*$ || ! -f $repo_dir/themes/$theme/colors.toml ]]; then
  printf 'No theme named %s in %s/themes\n' "$theme" "$repo_dir" >&2
  exit 2
fi

defaults=${XDG_DATA_HOME:-$HOME/.local/share}/hypershell/themes/$theme
mkdir -p -- "$defaults"
rsync -a --delete -- "$repo_dir/themes/$theme/" "$defaults/"
"$repo_dir/plugins/hyperoot.settings/bin/apply-theme.sh" "$theme"
