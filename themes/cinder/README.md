# Cinder

A frame-style Omarchy theme: warm near-black surfaces, an ember accent, rounded windows inside an even gap, and Omarchy's bar at the bottom in the frame colour.

This is Phase 1 of the [Cinder design](../../docs/designs/cinder-theme.md): the theme alone. The screen frame, notch island and edge drawers arrive later as `hyperoot.*` plugins that read [hypershell.toml](hypershell.toml).

## Install

Symlink the folder so Omarchy keeps its `hyprland.lua`, then apply it:

```sh
ln -s "$PWD/themes/cinder" ~/.config/omarchy/themes/cinder
omarchy theme set cinder
```

Put the bar at the bottom with `hyperoot.dock` in its centre in `~/.config/omarchy/shell.json`, and keep the Omarchy corner and gap toggles off. The design lists [personal settings that override the theme](../../docs/designs/cinder-theme.md#personal-settings-that-fight-the-theme).
