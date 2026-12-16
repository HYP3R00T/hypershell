# Notch Island

Notch Island is an Omarchy panel plugin that hangs a notch from the top edge of the [Screen Frame](../hyperoot.frame/) and grows it into an island under the pointer.

## Behavior

- Compact, the notch shows the network, the volume, the time, a playing indicator and the battery. It is `[notch] height` pixels tall from the screen edge, frame included, so with Cinder's numbers it never covers a window.
- On hover it grows (with Omarchy's motion settings, so reduced motion is respected) into an island with the date, the active media player and its previous, play/pause and next buttons, Wi-Fi, Bluetooth and volume tiles, and the three newest notifications. It collapses when the pointer leaves.
- Each tile opens Omarchy's own panel (`omarchy-shell shell toggle omarchy.network`, `omarchy.bluetooth`, `omarchy.audio`); scrolling on the volume tile changes the volume. The date opens the clock panel.
- Notifications are read-only from Omarchy's history at `~/.local/state/omarchy/notifications/history.json`. The plugin starts no notification server and never writes the file.
- `omarchy-shell hyperoot.notch open|close|toggle` opens the island on the focused screen, for a keybinding. It closes itself after six seconds unless the pointer is on it.
- It draws only while the active theme ships a `hypershell.toml` with an enabled `[notch]` section, and hides under fullscreen windows. Its layer namespace is `hyperoot-notch`.

## Settings

All sizes come from the theme's `hypershell.toml`:

```toml
[notch]
enabled = true
width = 200
height = 24
expanded-width = 480
```

## Install

Copy the folder (Omarchy refuses symlinked plugin folders) and enable it once:

```sh
mise run install-plugins
omarchy plugin enable hyperoot.notch
```
