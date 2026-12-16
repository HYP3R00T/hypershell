#!/usr/bin/env bash
# Build an installed HypeShell theme from its defaults and the user's choices,
# then refresh it if it is the current theme.
#
#   apply-theme.sh [--set key=value]... [--unset key]... <theme>
#
# The user's choices live in ~/.config/hypershell/settings.toml, one section
# per theme, and this script is their only writer. The theme's defaults live
# in ~/.local/share/hypershell/themes/<theme>, copied there from the
# repository by scripts/install-theme.sh. The theme Omarchy applies,
# ~/.config/omarchy/themes/<theme>, is built from the two and replaced as a
# whole, so it is derived state: edit the defaults or the settings, never it.
# When the theme is the current one, the running desktop is updated in place
# (see live_update), and a full `omarchy theme refresh` is only the fallback.
#
# Keys:
#   accent   #rrggbb. Replaces colors.toml's accent and every shell.toml value
#            on a line marked "# accent".
#   palette  A name. palettes/<name>.toml in the theme, when present, sets the
#            colors.toml keys it names. "default" (or none) keeps the theme's.
set -euo pipefail

config_home=${XDG_CONFIG_HOME:-$HOME/.config}
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
state_home=${XDG_STATE_HOME:-$HOME/.local/state}
settings=$config_home/hypershell/settings.toml

sets=()
unsets=()
while (( $# > 1 )); do
  case $1 in
    --set) sets+=("$2"); shift 2 ;;
    --unset) unsets+=("$2"); shift 2 ;;
    *) break ;;
  esac
done
theme=${1:-}
if [[ ! $theme =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo "Usage: apply-theme.sh [--set key=value]... [--unset key]... <theme>" >&2
  exit 2
fi

valid() {
  case $1 in
    accent) [[ $2 =~ ^#[0-9a-fA-F]{6}$ ]] ;;
    palette) [[ $2 =~ ^[a-z0-9][a-z0-9-]*$ ]] ;;
    *) return 1 ;;
  esac
}

# Write one key of this theme's section in settings.toml; an empty value
# removes it. Other sections and comments are kept as they are.
write_setting() {
  local key=$1 value=$2 tmp
  mkdir -p -- "${settings%/*}"
  [[ -f $settings ]] || printf '# HypeShell settings, written by HypeShell Settings.\n# Theme defaults stay in the theme; these are your choices over them.\n' >"$settings"
  tmp=$(mktemp "$settings.XXXXXX")
  awk -v section="$theme" -v key="$key" -v value="$value" '
    function emit() { if (!done && value != "") print key " = \"" value "\""; done = 1 }
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ {
      if (in_section) emit()
      in_section = ($0 ~ "^[[:space:]]*\\[" section "\\][[:space:]]*$")
      if (in_section) seen = 1
      print
      next
    }
    in_section && $0 ~ "^[[:space:]]*" key "[[:space:]]*=" { emit(); next }
    { print }
    END {
      if (in_section) emit()
      else if (!seen && value != "") { print ""; print "[" section "]"; print key " = \"" value "\"" }
    }
  ' "$settings" >"$tmp"
  mv -- "$tmp" "$settings"
}

read_setting() {
  [[ -f $settings ]] || return 0
  awk -v section="$theme" -v key="$1" '
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ { in_section = ($0 ~ "^[[:space:]]*\\[" section "\\][[:space:]]*$"); next }
    in_section && match($0, "^[[:space:]]*" key "[[:space:]]*=[[:space:]]*\"[^\"]*\"") {
      line = substr($0, RSTART, RLENGTH); sub(/^[^"]*"/, "", line); sub(/"$/, "", line); print line; exit
    }
  ' "$settings"
}

previous_palette=$(read_setting palette)

for pair in "${sets[@]}"; do
  key=${pair%%=*}
  value=${pair#*=}
  if ! valid "$key" "$value"; then
    echo "Not a valid $key: $value" >&2
    exit 2
  fi
  write_setting "$key" "$value"
done
for key in "${unsets[@]}"; do
  [[ $key == accent || $key == palette ]] || { echo "Unknown key: $key" >&2; exit 2; }
  write_setting "$key" ""
done

source_dir=$data_home/hypershell/themes/$theme
dest=$config_home/omarchy/themes/$theme
if [[ ! -f $source_dir/colors.toml ]]; then
  echo "No defaults for $theme in $source_dir. Run scripts/install-theme.sh $theme from the HypeShell repository." >&2
  exit 1
fi
if [[ -e $dest && ! -L $dest && ! -f $dest/.hypershell-generated ]]; then
  echo "$dest is a theme HypeShell did not build; leaving it alone." >&2
  exit 1
fi

accent=$(read_setting accent)
palette=$(read_setting palette)
valid accent "$accent" || accent=""
valid palette "$palette" || palette=""

mkdir -p -- "$state_home/hypershell"
build=$(mktemp -d "$state_home/hypershell/theme-build.XXXXXX")
trap 'rm -rf -- "$build"' EXIT
cp -a -- "$source_dir/." "$build/"

# A palette sets the colors.toml keys it names, in place.
if [[ -n $palette && $palette != default && -f $build/palettes/$palette.toml ]]; then
  awk '
    NR == FNR {
      if (match($0, /^[[:space:]]*[A-Za-z0-9_]+[[:space:]]*=/)) {
        k = $0; sub(/^[[:space:]]*/, "", k); sub(/[[:space:]]*=.*/, "", k); over[k] = $0; order[++n] = k
      }
      next
    }
    {
      if (match($0, /^[[:space:]]*[A-Za-z0-9_]+[[:space:]]*=/)) {
        k = $0; sub(/^[[:space:]]*/, "", k); sub(/[[:space:]]*=.*/, "", k)
        if (k in over) { print over[k]; used[k] = 1; next }
      }
      print
    }
    END { for (i = 1; i <= n; i++) if (!(order[i] in used)) print over[order[i]] }
  ' "$build/palettes/$palette.toml" "$build/colors.toml" >"$build/colors.toml.new"
  mv -- "$build/colors.toml.new" "$build/colors.toml"

  # shell.toml writes its colours as values. Each value that is a default
  # colors.toml colour the palette changes becomes the palette's colour.
  if [[ -f $build/shell.toml ]]; then
    awk '
      function val(line) { if (match(line, /"#[0-9a-fA-F]{6}"/)) return tolower(substr(line, RSTART + 1, 7)); return "" }
      function key(line) { k = line; sub(/^[[:space:]]*/, "", k); sub(/[[:space:]]*=.*/, "", k); return k }
      FILENAME == ARGV[1] { if (match($0, /^[[:space:]]*[A-Za-z0-9_]+[[:space:]]*=/) && val($0) != "") def[key($0)] = val($0); next }
      FILENAME == ARGV[2] {
        if (match($0, /^[[:space:]]*[A-Za-z0-9_]+[[:space:]]*=/) && val($0) != "") { k = key($0); if ((k in def) && def[k] != val($0)) map[def[k]] = val($0) }
        next
      }
      {
        line = $0
        if (match(line, /"#[0-9a-fA-F]{6}"/)) {
          old = tolower(substr(line, RSTART + 1, 7))
          if (old in map) line = substr(line, 1, RSTART) map[old] substr(line, RSTART + 8)
        }
        print line
      }
    ' "$source_dir/colors.toml" "$build/palettes/$palette.toml" "$build/shell.toml" >"$build/shell.toml.new"
    mv -- "$build/shell.toml.new" "$build/shell.toml"
  fi
fi

if [[ -n $accent ]]; then
  sed -i -E "s/^([[:space:]]*accent[[:space:]]*=[[:space:]]*)\"#[0-9a-fA-F]{6}\"/\1\"$accent\"/" "$build/colors.toml"
  [[ -f $build/shell.toml ]] && sed -i -E "/# accent[[:space:]]*$/ s/\"#[0-9a-fA-F]{6}\"/\"$accent\"/" "$build/shell.toml"
fi

# Chromium-based browsers tint their whole frame from one seed colour, which
# Omarchy's template takes from `background`; seeded that light, Brave's
# toolbar comes out pale. The theme ships its own chromium.theme from the
# palette's darkest surface instead, and Omarchy keeps a file a theme ships.
darker=$(sed -nE 's/^[[:space:]]*darker_background[[:space:]]*=[[:space:]]*"#([0-9a-fA-F]{6})".*/\1/p' "$build/colors.toml" | head -1)
if [[ -n $darker ]]; then
  printf '%d,%d,%d\n' "0x${darker:0:2}" "0x${darker:2:2}" "0x${darker:4:2}" >"$build/chromium.theme"
fi

touch -- "$build/.hypershell-generated"
mkdir -p -- "${dest%/*}"
old=""
if [[ -L $dest ]]; then
  echo "Replacing the link $dest -> $(readlink -- "$dest") with a built theme."
  rm -- "$dest"
elif [[ -e $dest ]]; then
  old=$(mktemp -d "$state_home/hypershell/theme-old.XXXXXX")
  mv -- "$dest" "$old/$theme"
fi
mv -- "$build" "$dest"
trap - EXIT
[[ -z $old ]] || rm -rf -- "$old"

# Bring the running desktop up to date without re-applying the theme.
#
# `omarchy theme set` restages the whole theme folder, reloads Hyprland and
# pushes the palette through the shell's theme transition, which visibly
# rebuilds things. A change of colours needs none of that: render the theme's
# files with Omarchy's own template renderer, copy over only the files whose
# contents changed, hand the shell its new palette, and run the same per-app
# retints `omarchy theme set` runs. Hyprland reloads only if its file changed.
# This holds Omarchy's theme-set lock, so it never interleaves with a switch.
live_update() {
  local current_dir=$state_home/omarchy/current/theme
  local next_dir=$state_home/omarchy/current/next-theme
  local file name
  local -a changed=()

  exec 9>"${XDG_RUNTIME_DIR:-/tmp}/omarchy-theme-set.lock"
  flock -w 10 9 || return 1
  if [[ -e $next_dir || ! -d $current_dir ]]; then
    exec 9>&-
    return 1
  fi
  cp -a -- "$dest/." "$next_dir/"
  rm -f -- "$next_dir/.hypershell-generated"
  if ! omarchy-theme-set-templates; then
    rm -rf -- "$next_dir"
    exec 9>&-
    return 1
  fi
  for file in "$next_dir"/*; do
    [[ -f $file && ! -L $file ]] || continue
    name=${file##*/}
    cmp -s -- "$file" "$current_dir/$name" && continue
    cp -- "$file" "$current_dir/.$name.new"
    mv -- "$current_dir/.$name.new" "$current_dir/$name"
    changed+=("$name")
  done
  rm -rf -- "$next_dir"
  exec 9>&-

  (( ${#changed[@]} > 0 )) || return 0
  echo "Updated in place: ${changed[*]}"

  local colors shell_toml
  colors=$(base64 -w 0 "$current_dir/colors.toml")
  shell_toml=$([[ -f $current_dir/shell.toml ]] && base64 -w 0 "$current_dir/shell.toml" || true)
  timeout 2 omarchy-shell shell applyTheme "$colors" "$shell_toml" >/dev/null 2>&1 || true

  local -a visible=(omarchy-theme-set-icons omarchy-restart-terminal omarchy-theme-set-foot
    omarchy-theme-set-tmux omarchy-restart-btop omarchy-restart-opencode omarchy-restart-helix
    omarchy-theme-set-hunk)
  [[ " ${changed[*]} " == *" hyprland.lua "* ]] && visible+=(omarchy-restart-hyprctl)
  local command
  for command in "${visible[@]}"; do
    command -v "$command" >/dev/null && "$command" </dev/null >/dev/null 2>&1 &
  done
  wait

  # Configs other apps read on their next refresh or launch; nothing on
  # screen waits for them.
  (
    for command in omarchy-theme-set-gnome omarchy-theme-set-qt omarchy-theme-set-pi \
      omarchy-theme-set-claude omarchy-theme-set-hermes omarchy-theme-set-t3code \
      omarchy-theme-set-herdr-app omarchy-theme-set-browser omarchy-theme-set-splash \
      omarchy-theme-set-vscode omarchy-theme-set-obsidian omarchy-theme-set-keyboard \
      omarchy-theme-set-fcitx5; do
      command -v "$command" >/dev/null && "$command" || true
    done
  ) </dev/null >/dev/null 2>&1 &
  disown
}

current=$(cat "$state_home/omarchy/current/theme.name" 2>/dev/null || true)
if [[ $current == "$theme" ]]; then
  live_update || omarchy-theme-refresh
  # Each palette has its own wallpapers (see wallpapers.sh): a new palette
  # brings its own, an accent change redraws a generated one.
  wallpapers=$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/wallpapers.sh
  if [[ -x $wallpapers ]]; then
    if [[ $(read_setting palette) != "$previous_palette" ]]; then
      "$wallpapers" follow "$theme" || true
    else
      "$wallpapers" refresh "$theme" || true
    fi
  fi
fi
echo "Applied $theme${accent:+ with accent $accent}${palette:+, palette $palette}."
