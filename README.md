# Local Workspaces for Omarchy

Niri-style, monitor-local workspaces for Hyprland and Omarchy, with compaction
that preserves window layouts and keeps workspaces accessible when a monitor
is disconnected or disabled.

Every monitor receives ten workspaces. The plugin uses Omarchy's saved
block for each physical display, so reconnecting screens in a different
order keeps the same shortcuts. On older installations without saved
blocks, it uses Hyprland's monitor ID.

| Block | Workspace range | Local shortcuts |
| --- | --- | --- |
| 0 | 1–10 | Super+1 through Super+0 |
| 1 | 11–20 | Super+1 through Super+0 |
| 2 | 21–30 | Super+1 through Super+0 |

The bar displays local numbers, shows occupied workspaces plus one next empty
slot, keeps each monitor's active workspace visible, and switches the
corresponding workspace when clicked. When a gap is created, later workspaces
on that monitor compact down by changing the IDs of whole workspaces. Window
order, tiling splits, floating positions, and the focused workspace are
preserved; windows are not individually moved to rebuild the layout. Closing
the final window in the active workspace focuses a replacement only when a later
workspace compacts into that slot; otherwise, it leaves the empty workspace
active and ready for the next window.

Super+Tab and Super+Shift+Tab follow the visible buttons, skipping unused gaps.
Scroll over the buttons to move through them without wrapping at either end.
Window close/move events arriving together share one compaction pass.

When a monitor is disconnected or disabled, Hyprland moves its workspaces
and windows to an available monitor. The receiving bar also shows these
workspaces, marked with an arrow and their original workspace ID (for example,
`↳11`). Click them or use Super+Tab / Super+Shift+Tab to reach them. They stay
separate, even if all ten local slots are already occupied. Empty guest
workspaces are hidden unless active. Super+1 through Super+0 still address
the receiving monitor's own ten slots.

Hyprland chooses the fallback monitor; with two screens, this is the remaining
screen. When workspaces move back to a reconnected monitor, their buttons
follow them automatically.

## Install

Add and enable the Omarchy bar plugin:

```bash
omarchy plugin add https://github.com/selmant/omarchy-local-workspaces.git --enable
```

Then install the accompanying Hyprland integration:

```bash
~/.config/omarchy/plugins/selmant.local-workspaces/install-hyprland.sh
```

The installer backs up `hyprland.lua` and `bindings.lua` once, copies the
owned helper files, adds clearly marked configuration blocks, reloads
Hyprland, and checks for configuration errors.

## Update

Update the plugin, then rerun the integration installer to update the copied
Hyprland module and shortcut helper:

```bash
omarchy plugin update selmant.local-workspaces
~/.config/omarchy/plugins/selmant.local-workspaces/install-hyprland.sh
omarchy restart shell
```

Restarting the shell ensures the bar loads the updated widget instead of a
cached component. See [CHANGELOG.md](CHANGELOG.md) for release changes.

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
| Super+Tab / Super+Shift+Tab | Next / previous visible workspace, including guest workspaces |

## Notes

- Requires Hyprland's Lua `hl.dsp.workspace.change_id` API (available in 0.56).
- Runtime dependencies: Omarchy with its Quickshell bar, Hyprland and `hyprctl`,
  Bash, and `jq`.
- The bar and shortcuts read the display assignments Omarchy writes to
  `$XDG_STATE_HOME/omarchy/monitors/workspaces` (normally under `~/.local/state`).
- Named and special workspaces such as the scratchpad and minimized windows
  are left out of numbering and compaction.
- The plugin changes no files under `/usr/share/omarchy`.
- This is intentionally a shell plugin plus a small Hyprland integration:
  Omarchy plugins control the bar, while Hyprland owns workspace dispatch and
  keybindings.

## Development checks

Run the regression checks from the repository root (requires Lua 5.3 or newer,
Python 3, Node.js, Bash, and `jq`):

```bash
lua tests/compaction.lua
python3 tests/navigation.py
```

These use simulated compositor state and do not change the running desktop.
