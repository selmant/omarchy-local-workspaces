#!/usr/bin/env bash
set -euo pipefail

config_home=${XDG_CONFIG_HOME:-"$HOME/.config"}
hypr_dir="$config_home/hypr"

remove_managed_block() {
  local target=$1 label=$2
  local begin="-- BEGIN $label"
  local end="-- END $label"
  local temporary

  [[ -f "$target" ]] || return 0
  temporary=$(mktemp "${target}.XXXXXX")
  awk -v begin="$begin" -v end="$end" '
    $0 == begin { skipping = 1; next }
    $0 == end { skipping = 0; next }
    !skipping { print }
  ' "$target" >"$temporary"
  mv -- "$temporary" "$target"
}

remove_managed_block "$hypr_dir/hyprland.lua" "omarchy-local-workspaces"
remove_managed_block "$hypr_dir/bindings.lua" "omarchy-local-workspaces-bindings"
rm -f -- "$hypr_dir/local-workspaces.lua" "$HOME/.local/bin/omarchy-local-workspace"

hyprctl reload
hyprctl configerrors
printf '%s\n' 'Removed Local Workspaces Hyprland integration.'
