#!/usr/bin/env bash
# The wallpapers that go with a HypeShell theme's current palette.
#
#   wallpapers.sh list <theme>          the current background, then the set
#   wallpapers.sh pick <theme> <file>   set it, and remember it for the palette
#   wallpapers.sh follow <theme>        after a palette change: the palette's
#                                       remembered wallpaper, else its first
#   wallpapers.sh refresh <theme>       after an accent change: redraw a
#                                       generated wallpaper, and show it again
#                                       if it is the one on screen
#
# A palette's set is, in order:
#   - the user's own: ~/.config/omarchy/backgrounds/<theme>/ for the default
#     palette, ~/.config/omarchy/backgrounds/<theme>-<palette>/ for another;
#   - Omarchy's stock backgrounds for the palette's theme, read in place from
#     $OMARCHY_PATH/themes/<name>/backgrounds/ ("backgrounds" in the theme's
#     palettes/index.json), never copied;
#   - for the default palette, the theme's own backgrounds/ (in the built
#     theme, ~/.config/omarchy/themes/<theme>/backgrounds/);
#   - when that leaves nothing, one drawn from the palette with Omarchy's own
#     omarchy-theme-bg-generate, kept in ~/.local/state/hypershell/backgrounds/.
# The last pick per palette is kept in ~/.local/state/hypershell/wallpapers.json.
set -euo pipefail

config_home=${XDG_CONFIG_HOME:-$HOME/.config}
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
state_home=${XDG_STATE_HOME:-$HOME/.local/state}
omarchy_path=${OMARCHY_PATH:-/usr/share/omarchy}
settings=$config_home/hypershell/settings.toml
remembered=$state_home/hypershell/wallpapers.json

command=${1:-}
theme=${2:-}
if [[ ! $command =~ ^(list|pick|follow|refresh)$ || ! $theme =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo "Usage: wallpapers.sh list|follow <theme> | wallpapers.sh pick <theme> <file>" >&2
  exit 2
fi

palette=$(
  [[ -f $settings ]] && awk -v section="$theme" '
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ { in_section = ($0 ~ "^[[:space:]]*\\[" section "\\][[:space:]]*$"); next }
    in_section && match($0, /^[[:space:]]*palette[[:space:]]*=[[:space:]]*"[a-z0-9-]+"/) {
      line = substr($0, RSTART, RLENGTH); sub(/^[^"]*"/, "", line); sub(/"$/, "", line); print line; exit
    }
  ' "$settings" || true
)
palette=${palette:-default}

stock=$(jq -r --arg id "$palette" '.[] | select(.id == $id) | .backgrounds // empty' \
  "$data_home/hypershell/themes/$theme/palettes/index.json" 2>/dev/null || true)
[[ $stock =~ ^[a-z0-9][a-z0-9-]*$ ]] || stock=""

if [[ $palette == default ]]; then
  user_dir=$config_home/omarchy/backgrounds/$theme
else
  user_dir=$config_home/omarchy/backgrounds/$theme-$palette
fi
generated_dir=$state_home/hypershell/backgrounds/$theme-$palette

media() {
  local dir
  for dir in "$@"; do
    [[ -d $dir ]] || continue
    find -L "$dir" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
      -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.webp' \) 2>/dev/null | sort
  done
}

own_set() {
  local -a dirs=("$user_dir")
  [[ -n $stock ]] && dirs+=("$omarchy_path/themes/$stock/backgrounds")
  [[ $palette == default ]] && dirs+=("$config_home/omarchy/themes/$theme/backgrounds")
  media "${dirs[@]}"
}
set_of() {
  local found
  found=$(own_set)
  [[ -n $found ]] || found=$(media "$generated_dir")
  [[ -n $found ]] && printf '%s\n' "$found" | head -200
  return 0
}

# One wallpaper drawn from the built theme's colours (so its accent too), for
# a palette that has no other. Drawn again on every apply.
generate() {
  [[ -n $(own_set) ]] && return 0
  command -v omarchy-theme-bg-generate >/dev/null || return 0
  local colors=$config_home/omarchy/themes/$theme/colors.toml
  [[ -f $colors ]] || return 0
  mkdir -p -- "$generated_dir"
  local tmp
  tmp=$(mktemp -d)
  cp -- "$colors" "$tmp/colors.toml"
  if omarchy-theme-bg-generate "$tmp" >/dev/null 2>&1 && [[ -f $tmp/backgrounds/omarchy.png ]]; then
    mv -- "$tmp/backgrounds/omarchy.png" "$generated_dir/omarchy.png"
  fi
  rm -rf -- "$tmp"
}

remember() {
  mkdir -p -- "${remembered%/*}"
  local tmp
  tmp=$(mktemp "$remembered.XXXXXX")
  jq --arg key "$theme/$palette" --arg file "$1" '.[$key] = $file' "$remembered" 2>/dev/null >"$tmp" \
    || jq -n --arg key "$theme/$palette" --arg file "$1" '{($key): $file}' >"$tmp"
  mv -- "$tmp" "$remembered"
}

case $command in
  list)
    readlink "$state_home/omarchy/current/background" || echo
    set_of
    ;;
  pick)
    file=${3:-}
    if [[ -z $file ]] || ! set_of | grep -qxF -- "$file"; then
      echo "Not one of this palette's wallpapers: $file" >&2
      exit 2
    fi
    remember "$file"
    omarchy-theme-bg-set "$file"
    ;;
  follow)
    generate
    file=$(jq -r --arg key "$theme/$palette" '.[$key] // empty' "$remembered" 2>/dev/null || true)
    if [[ -z $file ]] || ! set_of | grep -qxF -- "$file"; then
      file=$(set_of | head -1)
    fi
    [[ -n $file ]] || exit 0
    [[ $(readlink "$state_home/omarchy/current/background" 2>/dev/null) == "$file" ]] && exit 0
    omarchy-theme-bg-set "$file"
    ;;
  refresh)
    generate
    current=$(readlink "$state_home/omarchy/current/background" 2>/dev/null || true)
    if [[ $current == "$generated_dir/omarchy.png" && -f $current ]]; then
      omarchy-theme-bg-set "$current"
    fi
    ;;
esac
