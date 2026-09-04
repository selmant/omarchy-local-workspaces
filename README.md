# Local Workspaces for Omarchy

Niri-style, monitor-local workspaces for Hyprland and Omarchy.

Every monitor receives ten workspaces based on its Hyprland monitor ID:

| Monitor ID | Workspace range | Local shortcuts |
| --- | --- | --- |
| 0 | 1–10 | Super+1 through Super+0 |
| 1 | 11–20 | Super+1 through Super+0 |
| 2 | 21–30 | Super+1 through Super+0 |

The bar displays local numbers, shows occupied workspaces plus one next empty
slot, and switches the corresponding workspace when clicked. When a gap is
created, later workspaces on that monitor compact down. Closing the final
window in the active workspace focuses a replacement only when a later
workspace compacts into that slot; otherwise, it leaves the empty workspace
active and ready for the next window.

## Install

Add and enable the Omarchy bar plugin:

```bash
omarchy plugin add https://github.com/<your-user>/omarchy-local-workspaces.git --enable
```

Then install the accompanying Hyprland integration:

```bash
~/.config/omarchy/plugins/selmant.local-workspaces/install-hyprland.sh
```

The installer backs up `hyprland.lua` and `bindings.lua` once, copies the
owned helper files, adds clearly marked configuration blocks, reloads
Hyprland, and checks for configuration errors.

## Remove

First remove the Hyprland integration:

```bash
~/.config/omarchy/plugins/selmant.local-workspaces/uninstall-hyprland.sh
```

Then remove the bar plugin:

```bash
omarchy plugin remove selmant.local-workspaces
```

The installer’s one-time backups remain alongside your original Hyprland
configuration as `*.bak.local-workspaces`.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| Super+1 … Super+0 | Switch to local workspace 1 … 10 |
| Super+Shift+1 … Super+Shift+0 | Move focused window to local workspace 1 … 10 |
| Super+Shift+Alt+1 … Super+Shift+Alt+0 | Move focused window silently |
| Super+Tab / Super+Shift+Tab | Next / previous local workspace |

## Notes

- Monitor IDs are assigned by Hyprland for the current session. Adding a new
  monitor creates its next ten-workspace range automatically.
- The plugin changes no files under `/usr/share/omarchy`.
- This is intentionally a shell plugin plus a small Hyprland integration:
  Omarchy plugins control the bar, while Hyprland owns workspace dispatch and
  keybindings.
