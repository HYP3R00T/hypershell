-- Run with: lua plugins/dynamic-workspaces/tests/backend.lua
local test_dir = os.tmpname()
os.remove(test_dir)
assert(os.execute("mkdir -p " .. test_dir .. "/hypr/test"))
local original_getenv = os.getenv
os.getenv = function(name)
  if name == "XDG_RUNTIME_DIR" then return test_dir end
  if name == "HYPRLAND_INSTANCE_SIGNATURE" then return "test" end
  return original_getenv(name)
end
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
monitor.active_workspace = other
o.cycle_workspace_layout(false)()
assert(o.dynamic_workspace_layout(other.name) == "scrolling")
monitor.active_workspace = named
-- A configuration reload creates a new backend, but the session mode and
-- event listeners must survive it.
handlers = {}
dofile("plugins/dynamic-workspaces/plugin/backend.lua")
assert(o.dynamic_workspace_layout(named.name) == "floating")
assert(o.dynamic_workspace_layout(other.name) == "scrolling")
assert(handlers["window.open"] and handlers["window.move_to_workspace"])
local window = { workspace = named, floating = false }
handlers["window.open"](window)
assert(actions[#actions].kind == "float" and actions[#actions].action == "on")
actions = {}
handlers["window.move_to_workspace"](window, named)
assert(actions[#actions].kind == "float" and actions[#actions].action == "on")
o.cycle_workspace_layout(false)()
assert(o.dynamic_workspace_layout(named.name) == "dwindle")
dofile("plugins/dynamic-workspaces/plugin/backend.lua")
assert(o.dynamic_workspace_layout(named.name) == "dwindle")
-- A failed write must leave the previously saved modes intact.
local original_open = io.open
io.open = function(path, mode)
  if mode == "w" and path:match("hypershell%-named%-layouts%.tmp$") then
    return { write = function() return nil, "simulated write failure" end, close = function() return true end }
  end
  return original_open(path, mode)
end
o.cycle_workspace_layout(false)()
io.open = original_open
dofile("plugins/dynamic-workspaces/plugin/backend.lua")
assert(o.dynamic_workspace_layout(named.name) == "dwindle")
os.getenv = original_getenv
os.remove(test_dir .. "/hypr/test/hypershell-named-layouts")
os.remove(test_dir .. "/hypr/test")
os.remove(test_dir .. "/hypr")
os.remove(test_dir)
print("Named workspace model and layout checks passed")
