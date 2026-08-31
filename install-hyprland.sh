#!/usr/bin/env bash
set -euo pipefail

plugin_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
config_home=${XDG_CONFIG_HOME:-"$HOME/.config"}
hypr_dir="$config_home/hypr"
bin_dir="$HOME/.local/bin"
hyprland_file="$hypr_dir/hyprland.lua"
bindings_file="$hypr_dir/bindings.lua"

[[ -f "$hyprland_file" ]] || {
  echo "Expected Omarchy Hyprland config at $hyprland_file" >&2
  exit 1
}

backup_once() {
  local file=$1
  local backup="${file}.bak.local-workspaces"
  [[ -e "$backup" ]] || cp -- "$file" "$backup"
}

replace_managed_block() {
  local target=$1 source=$2 label=$3
  local begin="-- BEGIN $label"
  local end="-- END $label"
  local temporary

  backup_once "$target"
  temporary=$(mktemp "${target}.XXXXXX")
  awk -v begin="$begin" -v end="$end" '
    $0 == begin { skipping = 1; next }
    $0 == end { skipping = 0; next }
    !skipping { print }
  ' "$target" >"$temporary"
  {
    printf '\n%s\n' "$begin"
    cat "$source"
    printf '%s\n' "$end"
  } >>"$temporary"
  mv -- "$temporary" "$target"
}

mkdir -p "$hypr_dir" "$bin_dir"
install -m 0644 "$plugin_dir/hypr/local-workspaces.lua" "$hypr_dir/local-workspaces.lua"
install -m 0755 "$plugin_dir/bin/omarchy-local-workspace" "$bin_dir/omarchy-local-workspace"

require_snippet=$(mktemp)
printf '%s\n' 'require("hypr.local-workspaces")' >"$require_snippet"
replace_managed_block "$hyprland_file" "$require_snippet" "omarchy-local-workspaces"
rm -f -- "$require_snippet"

replace_managed_block "$bindings_file" "$plugin_dir/hypr/bindings.lua" "omarchy-local-workspaces-bindings"

hyprctl reload
hyprctl configerrors
printf '%s\n' 'Installed Local Workspaces Hyprland integration.'
