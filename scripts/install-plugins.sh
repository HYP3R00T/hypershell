#!/usr/bin/env bash
# Copy the repository's shell plugins into Omarchy's plugin folder, validate
# them, and restart the shell. Omarchy refuses symlinked plugin folders, so the
# plugins are copied. Pass plugin ids to install only those; with no arguments
# every plugins/hyperoot.* folder is installed.
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
target_root=${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins

ids=("$@")
if (( ${#ids[@]} == 0 )); then
  shopt -s nullglob
  for dir in "$repo_dir"/plugins/hyperoot.*/; do
    dir=${dir%/}
    ids+=("${dir##*/}")
  done
fi

if (( ${#ids[@]} == 0 )); then
  printf 'No plugins found in %s/plugins\n' "$repo_dir" >&2
  exit 1
fi

mkdir -p -- "$target_root"
for id in "${ids[@]}"; do
  if [[ ! $id =~ ^[A-Za-z0-9_-]+\.[A-Za-z0-9_.-]+$ ]]; then
    printf 'Not a plugin id: %s\n' "$id" >&2
    exit 2
  fi
  source_dir="$repo_dir/plugins/$id"
  if [[ ! -f $source_dir/manifest.json ]]; then
    printf 'No manifest at %s\n' "$source_dir" >&2
    exit 1
  fi
  rsync -a --delete -- "$source_dir/" "$target_root/$id/"
  omarchy plugin validate "$target_root/$id"
  printf 'Installed %s\n' "$id"
done

omarchy restart shell
