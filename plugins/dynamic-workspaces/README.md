# Dynamic Workspaces

Dynamic Workspaces adds a per-monitor workspace model and an Omarchy bar widget. It shows occupied workspaces and one empty workspace at the end. After a monitor's numbered slots are used, named workspaces provide additional slots. The widget can focus workspaces, scroll through them, and cycle the active workspace's layout. Carbon's top panel uses the model when available and falls back to its own workspace list otherwise.

The Hyprland Lua backend and shell widget are installed together. They depend on Omarchy's Hyprland Lua configuration, `o.workspaces` helpers, and bar widget API. The migration was checked against Omarchy 4.6.0-1 and Hyprland 0.57.2; check behavior after Omarchy updates.

## Install

On an Omarchy workstation, run from the HyperShell checkout:

```sh
bash plugins/dynamic-workspaces/install
```

The installer validates the widget and copies its files to `~/.config/omarchy/plugins/hyperoot.workspaces/`. It accepts the exact previous dotfiles widget, tracks installed files for updates, and refuses to overwrite other local changes. Run it again after updating HyperShell. It does not edit Hyprland bindings or your bar layout.

Load the backend from `~/.config/hypr/bindings.lua`, after Omarchy's defaults have loaded:

```lua
dofile(os.getenv("HOME") .. "/.config/omarchy/plugins/hyperoot.workspaces/backend.lua")
```

Bind the desired actions using `o.step_dynamic_workspace`, `o.focus_dynamic_workspace_index`, `o.move_dynamic_workspace_index`, and `o.cycle_workspace_layout`. Add `hyperoot.workspaces` to the bar with `omarchy bar put hyperoot.workspaces --section left`, replacing the stock workspace widget if desired. Reload Hyprland and check `hyprctl configerrors`; the shell reloads the widget on installation. The personal dotfiles setup installs the plugin before deploying its bindings and bar selection.

## Verify

Check the widget and shortcuts on each monitor: focus occupied and empty workspaces, move a window with and without following, cycle layouts, and click the active widget to cycle the layout. Exercise named overflow workspaces, monitor disconnect and reconnect, and Carbon's indicators when applicable. The Carbon dock integration reads named-workspace layout modes from this backend. Named modes survive Hyprland configuration reloads for the current desktop session.

Run the backend regression checks from the repository root with `lua plugins/dynamic-workspaces/tests/backend.lua`.
