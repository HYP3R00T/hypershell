# Bottom Menu

Bottom Menu is Carbon v1's Omarchy menu rebuilt as an Omarchy plugin (kind `menu`). It is a card that grows up out of the [Notch Bar](../hyperoot.bar/)'s bottom strip. A search field sits on top, the root sections are listed in a sidebar, and the chosen section opens on the right.

## What it does

- **Opening.** Run `omarchy-shell shell toggle hyperoot.menu '{}'`. The payload can also be `{"menu":"appearance.top-bar"}` to open at a route, or `{"query":"theme"}` to start a search. A plain open lands on Appearance, as v1 did.
- **Keys.**
  - Up and Down move through the rows, and Enter runs the selected row.
  - Tab and Shift+Tab switch sections.
  - Left goes back out of a submenu while the search field is empty.
  - Escape clears the search, then goes back one level, then closes.
- **Search.** A search covers the whole menu. An exact alias ranks first, and each result shows where it lives.
- **Rows.** The rows are Omarchy's own: `$OMARCHY_PATH/default/omarchy/omarchy-menu.jsonc` plus the user's `~/.config/omarchy/extensions/omarchy-menu.jsonc`, read as documented.
  - The `when`, `checked` and `disabled` guards run in one batched shell, as Omarchy's menu runs them.
  - Actions run through `bash -lc`.
  - A `target` row opens the submenu it names.
- **Rows that open elsewhere.**
  - A row backed by one of the shell's row providers (fonts, languages, kernels, snapshots) opens in Omarchy's own menu at that route, because the shell does not expose those rows.
  - Apps opens Notch Launcher's full grid.
- **Other themes.** On a theme with no `[notch]` and `[strip]` in `hypershell.toml`, it opens Omarchy's own menu instead.
- **Layer.** Its layer namespace is `hyperoot-menu`.
- **Glass.** In glass mode the card hands its outline to the Notch Bar's glass ring through `../hyperoot.bar/GlassBridge.qml` and draws only its content, so it and the strip are one blurred surface. Without the Notch Bar it paints its own card.

Labels are in English. Omarchy's menu translations are part of the shell and are not read here.

## Install

```sh
./scripts/install-plugins.sh hyperoot.menu
omarchy plugin enable hyperoot.menu
```

To bind it to a key, add this to `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + ALT + SPACE", "Omarchy menu", "omarchy-shell shell toggle hyperoot.menu '{}'")
```

## Settings

None of its own. Add rows in `~/.config/omarchy/extensions/omarchy-menu.jsonc`, as for Omarchy's menu.

## Relies on

The `menu` plugin kind, Omarchy's menu definition and `omarchy-menu` for provider-backed rows. See [Omarchy dependencies](../../docs/omarchy-dependencies.md#menu-definition).
