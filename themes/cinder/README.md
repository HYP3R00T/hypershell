# Cinder

A frame-style Omarchy theme: warm near-black surfaces, an ember accent, rounded windows inside an even gap, and Omarchy's bar at the bottom in the frame colour.

The screen frame and the notch island come from the [hyperoot.frame](../../plugins/hyperoot.frame/) and [hyperoot.notch](../../plugins/hyperoot.notch/) plugins, which draw only while a theme with a [hypershell.toml](hypershell.toml) is active. Edge drawers come later. See the [Cinder design](../../docs/designs/cinder-theme.md).

## Install

Symlink the folder so Omarchy keeps its `hyprland.lua`, then apply it:

```sh
ln -s "$PWD/themes/cinder" ~/.config/omarchy/themes/cinder
omarchy theme set cinder
```

Install and enable the plugins with `mise run install-plugins`, `omarchy plugin enable hyperoot.frame` and `omarchy plugin enable hyperoot.notch`. Put the bar at the bottom with `hyperoot.dock` in its centre in `~/.config/omarchy/shell.json`, and keep the Omarchy corner and gap toggles off. The design lists [personal settings that override the theme](../../docs/designs/cinder-theme.md#personal-settings-that-fight-the-theme).
