# Feature designs

See the [development guide](../development.md#designs-and-documentation) for design ownership and maintenance.

## Cinder theme

[Frame-style theme design](cinder-theme.md): design numbers, palette, glass-ready rules, phases, and the personal settings that override the theme.

- **Review** Phases 1 to 3 built; awaiting a visual pass.
- **Implementation** Theme in `themes/cinder/`, frame in `plugins/hyperoot.frame/`, notch island in `plugins/hyperoot.notch/`. Drawers and glass mode not built.

## Layers, transparency, and blur

[How Omarchy stacks surfaces and how Hyprland draws transparency and blur](layers-transparency-blur.md), with the pitfalls Carbon hit and a checklist for see-through themes. Restored from the first Carbon attempt for Cinder's glass mode.

- **Review** Reference guide; no approval needed.
- **Implementation** Carbon dropped transparency on 2026-12-15; the Carbon sections record that attempt.
