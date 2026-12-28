# Changelog

## Unreleased

- Fix compaction when a minimized window or another workspace without an ID exists.
- Follow Omarchy's saved display assignments across monitor changes, reuse
  workspace rules on reconnect, and skip mirrored displays.
- Show active and visiting workspaces on their host display and keep keyboard
  cycling in sync with the bar. Scroll over the bar buttons to switch workspaces.

## 1.1.0 — 2026-09-28

### Added

- Show occupied workspaces from disconnected or disabled monitors on the
  receiving screen, with an arrow and their original workspace ID.
- Include migrated workspaces in keyboard cycling, even when all ten local
  workspace slots are occupied.
- Add regression checks for compaction, focus, workspace visibility,
  navigation, and stale window counts after renumbering.

### Changed

- Compact whole workspaces by changing their IDs, preserving window order,
  tiling splits, floating positions, and focus.
- Make Super+Tab and Super+Shift+Tab follow the visible workspace buttons,
  skipping unused gaps while keeping one next empty slot.
- Combine bursts of window close and move events into one compaction pass.
- Document the Hyprland 0.56 requirement and how to update the copied
  integration files and reload the bar.

### Fixed

- Keep focus with an occupied workspace when compaction changes its number,
  including after a background window closes or a window is moved and followed.
- Keep each monitor's active empty workspace visible when another monitor
  has keyboard focus.
- Use refreshed Hyprland window counts for occupied indicators, preventing
  stale occupancy and extra empty slots after workspace IDs are swapped.
- Preserve the final empty workspace when no later workspace replaces it,
  and avoid stealing focus from migrated workspaces or another monitor.
