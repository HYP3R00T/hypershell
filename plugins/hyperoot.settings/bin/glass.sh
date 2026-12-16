#!/bin/bash
# HypeShell glass mode: every HypeShell surface and every window see-through,
# with what is behind them blurred.
#
#   glass.sh [status|on|off|toggle]
#   glass.sh set opacity|blur <0-100>
#   glass.sh get                 prints opacity and blur
#
# Windows use Omarchy's own Glassy mode (omarchy-hyprland-window-transparency
# glassy), so terminals and GTK apps ask for blur the way Omarchy has them
# do; the mode the user had before is kept and given back on "off". The two
# levels are the user's, kept in [glass] of ~/.config/hypershell/settings.toml:
#
#   opacity  0-100, default 70: how solid the glass is. HypeShell surfaces at
#            alpha opacity/100; windows from 0.5 at 0 through Glassy's 0.75
#            at 50 to solid at 100.
#   blur     0-100, default 50: Hyprland's blur, none at 0, Omarchy's Glassy
#            look (size 4, 2 passes) at 50, size 8 with 3 passes at 100.
#
# The window opacity and blur are set by ../glass.lua, which
# ~/.config/hypr/hyprland.lua loads after Omarchy's toggles so it has the
# last word; a level change reloads Hyprland. HypeShell's own layers read the
# flag file below: its first line is on or off and its second the surfaces'
# alpha. It is rewritten in place, never replaced, so the shell's file
# watchers see each change. Cinder's hyprland.lua blurs the hyperoot-* layers
# while it says "on".
set -uo pipefail

state="${XDG_STATE_HOME:-$HOME/.local/state}/hypershell"
config="${XDG_CONFIG_HOME:-$HOME/.config}/hypershell"
flag="$state/glass"
saved="$state/glass-windows"
settings="$config/settings.toml"

current() {
  [[ $(head -c 2 "$flag" 2>/dev/null) == on ]] && echo on || echo off
}

# A whole number from settings.toml's [glass], or the default, clamped.
level() {
  local key=$1 fallback=$2 max=$3 value=""
  [[ -f $settings ]] && value=$(awk -v key="$key" '
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ { in_glass = ($0 ~ /^[[:space:]]*\[glass\][[:space:]]*$/); next }
    in_glass && $0 ~ "^[[:space:]]*" key "[[:space:]]*=" { sub(/^[^=]*=[[:space:]]*/, ""); sub(/[[:space:]#].*$/, ""); print; exit }
  ' "$settings")
  [[ $value =~ ^[0-9]+$ ]] || value=$fallback
  ((value > max)) && value=$max
  echo "$value"
}

# Write one key of [glass] in settings.toml; other sections stay as they are.
write_level() {
  local key=$1 value=$2 tmp
  mkdir -p -- "$config" || return 1
  [[ -f $settings ]] || printf '# HypeShell settings, written by HypeShell Settings.\n# Theme defaults stay in the theme; these are your choices over them.\n' >"$settings"
  tmp=$(mktemp "$settings.XXXXXX") || return 1
  awk -v key="$key" -v value="$value" '
    function emit() { if (!done) print key " = " value; done = 1 }
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ {
      if (in_glass) emit()
      in_glass = ($0 ~ /^[[:space:]]*\[glass\][[:space:]]*$/)
      if (in_glass) seen = 1
      print
      next
    }
    in_glass && $0 ~ "^[[:space:]]*" key "[[:space:]]*=" { emit(); next }
    { print }
    END {
      if (in_glass) emit()
      else if (!seen) { print ""; print "[glass]"; print key " = " value }
    }
  ' "$settings" >"$tmp" && mv -- "$tmp" "$settings"
}

# Settings from before opacity replaced transparency and darkness:
# transparency t drew surfaces at 0.7 * (1 - t/100).
if [[ -f $settings ]] && grep -qE '^[[:space:]]*transparency[[:space:]]*=' "$settings" \
  && ! grep -qE '^[[:space:]]*opacity[[:space:]]*=' "$settings"; then
  old=$(level transparency 50 100)
  write_level opacity "$(awk -v t="$old" 'BEGIN { printf "%d", 70 * (1 - t / 100) + 0.5 }')"
fi
if [[ -f $settings ]] && grep -qE '^[[:space:]]*(transparency|darkness)[[:space:]]*=' "$settings"; then
  tmp=$(mktemp "$settings.XXXXXX") && awk '
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ { in_glass = ($0 ~ /^[[:space:]]*\[glass\][[:space:]]*$/) }
    in_glass && /^[[:space:]]*(transparency|darkness)[[:space:]]*=/ { next }
    { print }
  ' "$settings" >"$tmp" && mv -- "$tmp" "$settings"
fi

opacity=$(level opacity 70 100)
blur=$(level blur 50 100)

write_flag() {
  local alpha
  alpha=$(awk -v o="$opacity" 'BEGIN { a = o / 100; if (a < 0.06) a = 0.06; printf "%.3f", a }')
  mkdir -p "$state" && printf '%s\nalpha=%s\n' "$1" "$alpha" >"$flag"
}

want="${1:-status}"
case $want in
  status) current; exit 0 ;;
  get) printf 'opacity=%s\nblur=%s\n' "$opacity" "$blur"; exit 0 ;;
  set)
    key=${2:-}
    value=${3:-}
    [[ $key =~ ^(opacity|blur)$ && $value =~ ^[0-9]+$ ]] || { echo "Usage: glass.sh set opacity|blur <0-100>" >&2; exit 2; }
    ((value > 100)) && value=100
    write_level "$key" "$value" || exit 1
    printf -v "$key" '%s' "$value"
    state_now=$(current)
    write_flag "$state_now"
    [[ $state_now == on ]] && omarchy-restart-hyprctl
    exit 0
    ;;
  toggle) [[ $(current) == on ]] && want=off || want=on ;;
  on | off) ;;
  *) echo "Usage: glass.sh [status|on|off|toggle|get|set opacity|blur <0-100>]" >&2; exit 2 ;;
esac

if [[ $want == on ]]; then
  mode=$(omarchy-hyprland-window-transparency)
  [[ $mode == glassy ]] || printf '%s\n' "$mode" >"$saved"
  write_flag on || exit 1
  # Omarchy's switch reloads Hyprland, which also picks up the layer blur.
  if ! omarchy-hyprland-window-transparency glassy; then
    write_flag off
    exit 1
  fi
else
  write_flag off || exit 1
  mode=$(cat "$saved" 2>/dev/null)
  [[ $mode =~ ^(opaque|transparent)$ ]] || mode=transparent
  # Its reload also puts Hyprland's own blur and opacity back.
  omarchy-hyprland-window-transparency "$mode" || exit 1
fi
