-- Run with: lua plugins/dynamic-workspaces/tests/backend.lua
local monitor = { name = "test", focused = true }
local numbered = { id = 1, name = "1", windows = 1, monitor = monitor }
local named = { name = "omarchy-dynamic-0-11", windows = 1, monitor = monitor, tiled_layout = "scrolling" }
local other = { name = "omarchy-dynamic-0-12", windows = 1, monitor = monitor, tiled_layout = "dwindle" }
monitor.active_workspace = named

o = { workspaces = { slots = 10, workspace_id = function() return 1 end }, bind_expressions = {} }
local handlers, commands, actions = {}, {}, {}
local function action(kind)
  return function(value) value.kind = kind; return value end
end
hl = {
  get_monitor = function() return monitor end,
  get_active_monitor = function() return monitor end,
  get_workspaces = function() return { numbered, named, other } end,
  get_workspace_windows = function() return {} end,
  on = function(event, callback) handlers[event] = callback end,
  workspace_rule = function() end,
  exec_cmd = function(command) commands[#commands + 1] = command end,
  dispatch = function(value) actions[#actions + 1] = value end,
  dsp = { window = { tag = action("tag"), float = action("float") } },
  timer = function(callback) callback() end,
}

dofile("plugins/dynamic-workspaces/plugin/backend.lua")

local model = o.dynamic_workspace_model("test")
assert(model:match('"key":"name:omarchy%-dynamic%-0%-11","occupied":true,"active":true'))
assert(model:match('"key":"name:omarchy%-dynamic%-0%-12","occupied":true,"active":false'))
assert(o.dynamic_workspace_layout(named.name) == "scrolling")
assert(o.dynamic_workspace_layout(numbered.name) == "")
o.cycle_workspace_layout(false)()
assert(o.dynamic_workspace_layout(named.name) == "floating")
assert(commands[#commands]:find("omarchy.dock refresh", 1, true))
assert(handlers["window.open"] and handlers["window.move_to_workspace"])
local window = { workspace = named, floating = false }
handlers["window.open"](window)
assert(actions[#actions].kind == "float" and actions[#actions].action == "on")
actions = {}
handlers["window.move_to_workspace"](window, named)
assert(actions[#actions].kind == "float" and actions[#actions].action == "on")
o.cycle_workspace_layout(false)()
assert(o.dynamic_workspace_layout(named.name) == "dwindle")
print("Named workspace model and layout checks passed")
