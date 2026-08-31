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

local function compact_group(first, last)
  local target = first
  for source = first, last do
    local windows = hl.get_workspace_windows(tostring(source))
    if #windows > 0 then
      if source ~= target then
        for _, window in ipairs(windows) do
          hl.dispatch(hl.dsp.window.move({
            workspace = tostring(target),
            follow = false,
            window = window,
          }))
        end
      end
      target = target + 1
    end
  end
end

local function focus_replacement_workspace()
  local monitor = hl.get_active_monitor()
  local active = hl.get_active_workspace()
  if monitor == nil or active == nil then return end

  local first = workspace_base(monitor) + 1
  local last = first + 9
  if #hl.get_workspace_windows(tostring(active.id)) > 0 then return end

  for id = active.id, last do
    if #hl.get_workspace_windows(tostring(id)) > 0 then
      hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
      return
    end
  end
  for id = active.id - 1, first, -1 do
    if #hl.get_workspace_windows(tostring(id)) > 0 then
      hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
      return
    end
  end
  hl.dispatch(hl.dsp.focus({ workspace = tostring(first) }))
end

local function compact_all(focus_replacement)
  if compacting then return end
  compacting = true
  for _, monitor in ipairs(hl.get_monitors()) do
    local base = workspace_base(monitor)
    compact_group(base + 1, base + 10)
  end
  compacting = false
  if focus_replacement then focus_replacement_workspace() end
end

local function schedule_compaction(focus_replacement)
  if compacting then return end
  hl.timer(function()
    compact_all(focus_replacement)
  end, { timeout = 1, type = "oneshot" })
end

hl.on("window.destroy", function()
  schedule_compaction(true)
end)
hl.on("window.move_to_workspace", function()
  schedule_compaction(false)
end)
