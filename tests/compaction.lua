-- Run from the repository root: lua tests/compaction.lua
-- Model workspace identity separately from its mutable ID. Any attempt to
-- move individual windows fails because the mock exposes no window dispatcher.
local function setup(occupied, active_id, focused_id, blocks)
  local state = { workspaces = {}, handlers = {}, timers = {}, changes = 0 }
  local monitor = { id = 0, name = "test" }
  local other = { id = 1, name = "other" }
  state.monitor, state.other = monitor, other
  state.focused = focused_id == 1 and other or monitor
  function monitor:set_workspace(args)
    self.active_workspace = state.workspaces[tonumber(args.workspace)]
  end
  other.set_workspace = monitor.set_workspace
  for id = 1, 20 do
    state.workspaces[id] = {
      id = id, name = tostring(id), monitor = id <= 10 and monitor or other,
      windows = {}, layout = {},
    }
  end
  for _, id in ipairs(occupied) do
    state.workspaces[id].windows = { { id = id, x = 100, y = 200 } }
  end
  monitor.active_workspace = state.workspaces[active_id]
  other.active_workspace = state.workspaces[11]
  o = blocks and { workspaces = { workspace_id = function(output, slot)
    return blocks[output.name] * 10 + slot
  end } }
  state.rules = {}
  hl = {
    get_monitors = function() return { monitor, other } end,
    get_active_monitor = function() return state.focused end,
    get_workspaces = function()
      local result = {}
      for _, workspace in pairs(state.workspaces) do result[#result + 1] = workspace end
      return result
    end,
    get_workspace = function(id) return state.workspaces[tonumber(id)] end,
    get_workspace_windows = function(workspace)
      if type(workspace) ~= "table" then workspace = state.workspaces[tonumber(workspace)] end
      return workspace and workspace.windows or {}
    end,
    workspace_rule = function(rule)
      state.rules[tonumber(rule.workspace)] = rule
      function rule:set_enabled(value) self.enabled = value end
      return rule
    end,
    on = function(event, callback) state.handlers[event] = callback end,
    timer = function(callback) state.timers[#state.timers + 1] = callback end,
    dsp = {
      workspace = { change_id = function(args) return { kind = "id", args = args } end },
      focus = function(args) return { kind = "focus", args = args } end,
    },
    dispatch = function(action)
      local args = action.args
      if action.kind == "focus" then
        state.focused = args.workspace.monitor
        state.focused.active_workspace = args.workspace
        return
      end
      assert(state.workspaces[args.id] == nil, "ID collision")
      if state.fail_id == args.id then state.fail_id = nil; return end
      state.workspaces[args.workspace.id] = nil
      args.workspace.id, args.workspace.name = args.id, tostring(args.id)
      state.workspaces[args.id] = args.workspace
      state.changes = state.changes + 1
    end,
  }
  dofile("hypr/local-workspaces.lua")
  function state:emit(event, ...) self.handlers[event](...) end
  function state:flush()
    local timers = self.timers
    self.timers = {}
    for _, callback in ipairs(timers) do callback() end
  end
  return state
end

-- Every occupancy pattern, including gaps, full groups and empty groups.
for mask = 0, 1023 do
  local occupied = {}
  for id = 1, 10 do
    if mask & (1 << (id - 1)) ~= 0 then occupied[#occupied + 1] = id end
  end
  local state = setup(occupied, occupied[#occupied] or 10)
  local original, layouts, windows = {}, {}, {}
  local active = state.monitor.active_workspace
  for _, id in ipairs(occupied) do
    local workspace = state.workspaces[id]
    original[#original + 1] = workspace
    layouts[workspace], windows[workspace] = workspace.layout, workspace.windows
  end
  state:emit("window.destroy")
  state:flush()
  for id, workspace in ipairs(original) do
    assert(state.workspaces[id] == workspace, "Workspace order changed")
    assert(workspace.layout == layouts[workspace] and workspace.windows == windows[workspace])
  end
  assert(state.monitor.active_workspace == active, "Lost occupied workspace focus")
  for id = 1, 20 do assert(state.workspaces[id], "Persistent slot missing") end
  assert(#hl.get_workspaces() == 20, "Temporary workspace ID leaked")
end

local state = setup({1, 5}, 5)
local active = state.monitor.active_workspace
state:emit("window.move_to_workspace")
state:flush()
assert(state.monitor.active_workspace == active and active.id == 2, "Move-and-follow lost focus")

for _, focused in ipairs({0, 1}) do
  state = setup({1, 3}, 2, focused)
  local replacement, original_focus = state.workspaces[3], state.focused
  state:emit("window.move_to_workspace")
  state:emit("window.destroy")
  state:emit("window.destroy")
  assert(#state.timers == 1, "Burst was not coalesced")
  state:flush()
  assert(state.monitor.active_workspace == replacement, "Empty active slot did not show replacement")
  assert(state.focused == original_focus, "Background compaction stole monitor focus")
end

state = setup({1}, 2)
active = state.monitor.active_workspace
state:emit("window.destroy")
state:flush()
assert(state.monitor.active_workspace == active and active.id == 2, "Final empty slot was lost")

state = setup({1, 3}, 2)
local guest = {id = 21, name = "21", monitor = state.monitor, windows = {}, layout = {}}
state.workspaces[21] = guest
state.monitor.active_workspace = guest
state:emit("window.destroy")
state:flush()
assert(state.monitor.active_workspace == guest and guest.id == 21, "Guest workspace focus changed")

state = setup({3}, 3)
state.fail_id = 1
state:emit("window.destroy")
assert(not pcall(function() state:flush() end), "Failed ID change was ignored")
assert(state.workspaces[1] and state.workspaces[3] and #hl.get_workspaces() == 20)
state:emit("window.destroy")
state:flush()
assert(state.monitor.active_workspace.id == 1, "Compaction stayed locked after failure")

state = setup({3}, 3)
state.workspaces[1].monitor = state.other
state:emit("window.destroy")
state:flush()
assert(state.changes == 0, "Compaction touched a workspace on another monitor")

-- Hyprland 0.57 omits IDs for minimized windows, scratchpads and named workspaces.
state = setup({1, 4, 12}, 4)
local special = { name = "special:minimized", special = true, monitor = state.monitor, windows = { {} } }
state.workspaces.minimized = special
state.workspaces.named = { name = "project", monitor = state.other, windows = { {} } }
state:emit("window.move_to_workspace")
state:flush()
assert(state.monitor.active_workspace.id == 2 and #state.workspaces[11].windows == 1)
assert(state.workspaces.minimized == special and special.id == nil and #special.windows == 1)

-- A reconnected screen can have a different session ID from its saved block.
local blocks = { test = 1, other = 0 }
state = setup({3, 14}, 3, 0, blocks)
assert(state.rules[11].monitor == "test" and state.rules[1].monitor == "other")
for id, workspace in pairs(state.workspaces) do
  workspace.monitor = id <= 10 and state.other or state.monitor
end
state.monitor.active_workspace = state.workspaces[14]
state.other.active_workspace = state.workspaces[3]
state:emit("window.destroy")
state:flush()
assert(state.monitor.active_workspace.id == 11 and state.other.active_workspace.id == 1)
local previous = state.rules[11]
state:emit("monitor.removed", state.monitor)
assert(previous.enabled == false)
state:emit("monitor.added", state.monitor)
assert(previous.enabled and state.rules[11] == previous, "Disconnected display leaked rules")
state:emit("monitor.removed", state.monitor)
blocks.test = 3
state:emit("monitor.added", state.monitor)
assert(state.rules[31].monitor == "test" and state.rules[31].default)
state:emit("monitor.added", { name = "mirror", is_mirror = true })

print("Compaction: 1024 occupancy patterns and focus, burst, guest, rollback regressions passed")
