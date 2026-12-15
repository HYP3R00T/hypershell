#!/usr/bin/env python3
"""Project Carbon's surface settings onto Omarchy's shell colors.

Carbon draws its own frame, corners, notch, and dock bar from
~/.config/omarchy/hypershell-carbon.json. Omarchy draws the launcher, menus,
popups, notifications, tooltips, and polkit prompts from the active theme's
shell.toml. This script copies the one Carbon fill color and opacity into those
Omarchy roles so every surface blends and blurs identically, then pushes the result to
the running shell. It only touches the generated theme while Carbon is active,
so Omarchy's own values return when another theme is selected.
"""

import base64
import json
import os
import pathlib
import re
import subprocess
import sys

HOME = pathlib.Path.home()
CONFIG = HOME / ".config/omarchy/hypershell-carbon.json"
THEME = HOME / ".local/state/omarchy/current/theme"
THEME_NAME = HOME / ".local/state/omarchy/current/theme.name"
CARBON_THEMES = {"carbon", "linear-carbon"}

PRESETS = {
    "carbon": {"frame": "#090909", "ink": "#ececec"},
    "nord": {"frame": "#242933", "ink": "#eceff4"},
    "dracula": {"frame": "#1e1f29", "ink": "#f8f8f2"},
    "catppuccin": {"frame": "#11111b", "ink": "#cdd6f4"},
}

# Every Omarchy surface Carbon frames. Each gets the same opacity; tooltips
# and polkit prompts keep their raised fill so they stay legible.
SURFACES = ("bar", "popups", "tooltip", "menu", "launcher", "notifications", "polkit")
RAISED = ("tooltip", "polkit")
# Full-screen dim layers stay under hyprland.lua's 0.25 blur threshold, so only
# a dialog's card is blurred and the rest of the screen stays sharp.
SCRIMS = ("menu", "launcher", "polkit")
SCRIM_ALPHA = "0.20"


def load_settings():
    try:
        cfg = json.loads(CONFIG.read_text())
    except (OSError, ValueError):
        cfg = {}
    if not isinstance(cfg, dict):
        cfg = {}
    pal = PRESETS.get(str(cfg.get("preset") or "carbon"), PRESETS["carbon"])
    try:
        alpha = float(cfg.get("frameAlpha", 1.0))
    except (TypeError, ValueError):
        alpha = 1.0
    alpha = max(0.0, min(1.0, alpha))
    return pal, alpha


def set_key(lines, section, key, value):
    """Set `key = value` in `[section]`, keeping comments and other keys."""
    start = None
    for i, line in enumerate(lines):
        if re.match(rf"^\s*\[{re.escape(section)}\]\s*(#.*)?$", line):
            start = i
            break
    if start is None:
        return
    end = len(lines)
    for i in range(start + 1, len(lines)):
        if re.match(r"^\s*\[", lines[i]):
            end = i
            break
    pattern = re.compile(rf"^(\s*{re.escape(key)}\s*=\s*)(\"[^\"]*\"|'[^']*'|[^\s#]+)?(\s+#.*|\s*)$")
    for i in range(start + 1, end):
        m = pattern.match(lines[i])
        if m:
            lines[i] = f"{m.group(1)}{value}{m.group(3)}"
            return
    insert = end
    while insert > start + 1 and not lines[insert - 1].strip():
        insert -= 1
    lines.insert(insert, f"{key} = {value}")


def shipped_value(theme, section, key):
    """Read a value from the theme as shipped, before any projection."""
    path = HOME / ".config/omarchy/themes" / theme / "shell.toml"
    try:
        lines = path.read_text().split("\n")
    except OSError:
        return None
    current = ""
    for line in lines:
        m = re.match(r"^\s*\[([A-Za-z0-9_-]+)\]", line)
        if m:
            current = m.group(1)
            continue
        m = re.match(rf"^\s*{re.escape(key)}\s*=\s*(\"[^\"]*\"|[^\s#]+)", line)
        if m and current == section:
            return m.group(1)
    return None


def project(text, pal, alpha, theme):
    lines = text.split("\n")
    fill = f'"{pal["frame"]}"'
    opacity = f"{alpha:.2f}"
    for section in SURFACES:
        if section not in RAISED:
            set_key(lines, section, "background", fill)
        set_key(lines, section, "background-alpha", opacity)
    for section in SCRIMS:
        set_key(lines, section, "scrim-alpha", SCRIM_ALPHA)
    # A solid grey highlight would sit on a see-through card as an opaque
    # block, so translucent cards highlight with a light wash of the text color.
    for section in ("menu", "launcher"):
        if alpha < 0.98:
            set_key(lines, section, "selected-background", f'"{pal["ink"]}"')
            set_key(lines, section, "selected-background-alpha", "0.10")
        else:
            for key in ("selected-background", "selected-background-alpha"):
                value = shipped_value(theme, section, key)
                if value is not None:
                    set_key(lines, section, key, value)
    return "\n".join(lines)


def push_to_shell(shell_text):
    colors = THEME / "colors.toml"
    try:
        colors_raw = colors.read_bytes()
    except OSError:
        return
    subprocess.run(
        [
            "omarchy-shell", "-q", "shell", "applyTheme",
            base64.b64encode(colors_raw).decode(),
            base64.b64encode(shell_text.encode()).decode(),
        ],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def main():
    try:
        theme = THEME_NAME.read_text().strip()
    except OSError:
        return 0
    if theme not in CARBON_THEMES:
        return 0
    target = THEME / "shell.toml"
    try:
        current = target.read_text()
    except OSError:
        return 0
    pal, alpha = load_settings()
    updated = project(current, pal, alpha, theme)
    if updated != current:
        pending = target.with_name(f".shell.toml.{os.getpid()}")
        pending.write_text(updated)
        os.replace(pending, target)
    if "--no-push" not in sys.argv[1:]:
        push_to_shell(updated)
    return 0


if __name__ == "__main__":
    sys.exit(main())
