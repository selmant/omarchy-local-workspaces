-- Use Omarchy's saved block for the physical display when available. Session
-- IDs can be reassigned after a hotplug, even on the same connector.
local groups = {}
local rules = {}

local function remove_workspace_group(monitor)
  local group = monitor and groups[monitor.name]
  if not group then return end
  groups[monitor.name] = nil
  for _, rule in ipairs(group.rules) do rule:set_enabled(false) end
end

local function assign_workspace_group(monitor)
  if not monitor or monitor.is_mirror then return end
  local manager = o and o.workspaces
  local base = manager and manager.workspace_id
    and manager.workspace_id(monitor, 1) - 1 or monitor.id * 10
  local name = monitor.name
  if groups[name] and groups[name].base == base then return end
  remove_workspace_group(monitor)

  -- Reuse rule handles across reconnects instead of accumulating ten more
  -- rules each time the display wakes up.
  rules[name] = rules[name] or {}
  local group = rules[name][base]
  if group then
    for _, rule in ipairs(group.rules) do rule:set_enabled(true) end
  else
    group = { base = base, rules = {} }
    for offset = 1, 10 do
      group.rules[offset] = hl.workspace_rule({
        workspace = tostring(base + offset),
        monitor = name,
        default = offset == 1,
        persistent = true,
      })
    end
    rules[name][base] = group
  end
  groups[name] = group
end

for _, monitor in ipairs(hl.get_monitors()) do
  assign_workspace_group(monitor)
end
hl.on("monitor.added", assign_workspace_group)
hl.on("monitor.removed", remove_workspace_group)

local compacting = false
local pending = false
local pending_focus_replacement = false

local function change_id(workspace, id)
  hl.dispatch(hl.dsp.workspace.change_id({ workspace = workspace, id = id }))
  if workspace.id ~= id then
    error("Local Workspaces: could not change workspace ID to " .. id)
  end
end

local function temporary_id()
  local id = 1
  for _, group in pairs(groups) do
    id = math.max(id, group.base + 11)
  end
  for _, workspace in ipairs(hl.get_workspaces()) do
    -- Named and special workspaces have no numeric ID on Hyprland 0.57.
    if workspace.id then id = math.max(id, workspace.id + 1) end
  end
  return id
end

local function compact_group(monitor, focus_replacement)
  local group = groups[monitor.name]
  if not group or monitor.is_mirror then return end
  local base = group.base
  local active = monitor.active_workspace
  local active_id = active and active.id
  local replace_empty = focus_replacement and active_id
    and active_id > base and active_id <= base + 10
    and #hl.get_workspace_windows(active) == 0

  local target = base + 1
  for source = base + 1, base + 10 do
    local workspace = hl.get_workspace(tostring(source))
    if workspace and workspace.monitor == monitor
        and #hl.get_workspace_windows(workspace) > 0 then
      if source ~= target then
        local empty = hl.get_workspace(tostring(target))
        -- Never swap with a workspace hosted on a different monitor.
        if empty and (empty.monitor ~= monitor or #hl.get_workspace_windows(empty) > 0) then
          return
        end
        -- Persistent empty slots also own their IDs. Swap via an unused ID
        -- without moving any windows or rebuilding either workspace's layout.
        if empty then change_id(empty, temporary_id()) end
        local ok, message = pcall(change_id, workspace, target)
        if not ok then
          if empty then change_id(empty, target) end
          error(message)
        end
        if empty then change_id(empty, source) end
      end
      target = target + 1
    end
  end

  -- An occupied active workspace follows its own object through renumbering.
  -- For a closed last window, show a replacement only if it filled that slot.
  -- Otherwise retain the empty workspace, including on an unfocused monitor.
  if replace_empty then
    local replacement = hl.get_workspace(tostring(active_id))
    if replacement and replacement.monitor == monitor
        and #hl.get_workspace_windows(replacement) > 0 then
      if monitor == hl.get_active_monitor() then
        hl.dispatch(hl.dsp.focus({ workspace = replacement }))
      else
        monitor:set_workspace({ workspace = replacement.name })
      end
    end
  end
end

local function compact_all(focus_replacement)
  if compacting then return end
  compacting = true
  local ok, message = pcall(function()
    for _, monitor in ipairs(hl.get_monitors()) do
      compact_group(monitor, focus_replacement)
    end
  end)
  compacting = false
  if not ok then error(message) end
end

local function schedule_compaction(focus_replacement)
  if compacting then return end
  pending_focus_replacement = pending_focus_replacement or focus_replacement
  if pending then return end
  pending = true
  hl.timer(function()
    local replace = pending_focus_replacement
    pending = false
    pending_focus_replacement = false
    compact_all(replace)
  end, { timeout = 10, type = "oneshot" })
end

hl.on("window.destroy", function()
  schedule_compaction(true)
end)
hl.on("window.move_to_workspace", function()
  schedule_compaction(false)
end)
