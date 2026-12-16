# Feature designs

See the [development guide](../development.md#designs-and-documentation) for design ownership and maintenance.

## Omarchy surface inventory

[Source and theme planning map](omarchy-surface-inventory.md) for the installed shell, palette, tray, panels, overlays, and visual review checklist. Initial captures for 26 Omarchy 4.6.1-1 surfaces are recorded; hardware-specific, authenticated, multi-monitor, and error states remain outstanding.

## Cinder theme

[Frame-style theme design](cinder-theme.md): design numbers, palette, glass-ready rules, phases, and the personal settings that override the theme.

- **Review** Phase 0/1 numbers proposed; awaiting a visual pass.
- **Implementation** Phase 1 (theme only) in `themes/cinder/`. Frame, notch, drawers and glass mode not built.

## Layers, transparency, and blur

[How Omarchy stacks surfaces and how Hyprland draws transparency and blur](layers-transparency-blur.md), with the pitfalls Carbon hit and a checklist for see-through themes. Restored from the first Carbon attempt for Cinder's glass mode.

- **Review** Reference guide; no approval needed.
- **Implementation** Carbon dropped transparency on 2026-12-15; the Carbon sections record that attempt.
