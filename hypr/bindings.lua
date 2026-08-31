-- Added by omarchy-local-workspaces. These bindings replace Omarchy's global
-- workspace number bindings with monitor-local 1–10 bindings.
local local_workspace_helper = (os.getenv("HOME") or "") .. "/.local/bin/omarchy-local-workspace"

for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  hl.unbind("SUPER + " .. key)
  hl.unbind("SUPER + SHIFT + " .. key)
  hl.unbind("SUPER + SHIFT + ALT + " .. key)

  o.bind("SUPER + " .. key, "Switch to local workspace " .. workspace, local_workspace_helper .. " focus " .. workspace)
  o.bind("SUPER + SHIFT + " .. key, "Move window to local workspace " .. workspace, local_workspace_helper .. " move " .. workspace)
  o.bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to local workspace " .. workspace, local_workspace_helper .. " move-silent " .. workspace)
end

hl.unbind("SUPER + TAB")
hl.unbind("SUPER + SHIFT + TAB")
o.bind("SUPER + TAB", "Next local workspace", local_workspace_helper .. " next")
o.bind("SUPER + SHIFT + TAB", "Previous local workspace", local_workspace_helper .. " previous")
