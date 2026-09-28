-- Ten compact local workspaces per monitor: 1–10, 11–20, 21–30, etc.
-- The range is calculated from Hyprland's monitor ID, so displays connected
-- later receive their own group automatically.
local function workspace_base(monitor)
  return monitor.id * 10
end

local function assign_workspace_group(monitor)
  local base = workspace_base(monitor)
  for offset = 1, 10 do
    hl.workspace_rule({
      workspace = tostring(base + offset),
      monitor = monitor.name,
      default = offset == 1,
      persistent = true,
    })
  end
end

for _, monitor in ipairs(hl.get_monitors()) do
  assign_workspace_group(monitor)
end
hl.on("monitor.added", assign_workspace_group)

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
  for _, monitor in ipairs(hl.get_monitors()) do
    id = math.max(id, workspace_base(monitor) + 11)
  end
  for _, workspace in ipairs(hl.get_workspaces()) do
    id = math.max(id, workspace.id + 1)
  end
  return id
end

local function compact_group(monitor, focus_replacement)
  local base = workspace_base(monitor)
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
