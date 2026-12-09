-- Keep occupied workspaces and one empty workspace at the end of each bar.
-- Numbered slots keep their existing shortcuts. Named workspaces extend the
-- list without using the following monitor's numbered slots.
local overflow_pattern = "^omarchy%-dynamic%-(%d+)%-(%d+)$"

local function workspace_list(monitor)
  local slots = o.workspaces.slots
  local base = o.workspaces.workspace_id(monitor, 1) - 1
  local block = base // slots
  local active = monitor.active_workspace
  local owned, guests, taken = {}, {}, {}
  local highest, active_empty = 0, nil

  for _, workspace in ipairs(hl.get_workspaces()) do
    local id = workspace.id or 0
    local overflow_block, overflow_slot = workspace.name:match(overflow_pattern)
    overflow_slot = tonumber(overflow_slot)
    if not workspace.special and (id > 0 or overflow_slot) then
      local slot
      local key = tostring(id)
      local local_workspace = workspace.monitor and workspace.monitor.name == monitor.name
      if id > base and id <= base + slots then
        slot = id - base
      elseif overflow_slot then
        key = "name:" .. workspace.name
        if tonumber(overflow_block) == block and overflow_slot > slots then
          if local_workspace then
            slot = overflow_slot
          else
            taken[overflow_slot] = true
          end
        end
      end

      local entry = {
        key = key,
        slot = slot,
        id = id,
        occupied = workspace.windows > 0,
        active = active ~= nil and workspace.name == active.name,
        guest = not slot,
      }
      if slot then
        if entry.occupied then
          highest = math.max(highest, slot)
          owned[#owned + 1] = entry
        elseif entry.active then
          active_empty = entry
        end
      elseif local_workspace and (entry.occupied or entry.active) then
        guests[#guests + 1] = entry
      end
    end
  end

  local trailing = highest + 1
  if active_empty then
    if active_empty.slot > highest then
      trailing = active_empty.slot
    else
      owned[#owned + 1] = active_empty
    end
  end
  while taken[trailing] do
    trailing = trailing + 1
  end

  table.sort(owned, function(left, right) return left.slot < right.slot end)
  table.sort(guests, function(left, right)
    if left.id > 0 and right.id > 0 then return left.id < right.id end
    if (left.id > 0) ~= (right.id > 0) then return left.id > 0 end
    return left.key < right.key
  end)
  for _, guest in ipairs(guests) do
    owned[#owned + 1] = guest
  end

  local key = trailing <= slots and tostring(base + trailing)
    or string.format("name:omarchy-dynamic-%d-%d", block, trailing)
  owned[#owned + 1] = {
    key = key,
    slot = trailing,
    occupied = false,
    active = active_empty ~= nil and active_empty.slot == trailing,
    guest = false,
  }
  return owned
end

-- Read by the bar with hyprctl repl. Keys contain only numeric IDs or the
-- generated names above, so their Lua-quoted form is also a JSON string.
function o.dynamic_workspace_model(monitor_name)
  local monitor = hl.get_monitor(monitor_name)
  local rows = {}
  if monitor then
    for _, entry in ipairs(workspace_list(monitor)) do
      rows[#rows + 1] = string.format(
        '{"key":%q,"occupied":%s,"active":%s,"guest":%s}',
        entry.key, tostring(entry.occupied), tostring(entry.active), tostring(entry.guest)
      )
    end
  end
  return "[" .. table.concat(rows, ",") .. "]"
end

local function focus(monitor, entry)
  if entry.slot and entry.slot <= o.workspaces.slots then
    o.workspaces.focus(entry.slot, monitor.name)()
  else
    if not monitor.focused then
      hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
    end
    hl.dispatch(hl.dsp.focus({ workspace = entry.key }))
  end
end

-- Called by the bar. Recheck the destination in case the list changed.
function o.focus_dynamic_workspace(monitor_name, key)
  return function()
    local monitor = hl.get_monitor(monitor_name)
    if not monitor then
      return
    end
    for _, entry in ipairs(workspace_list(monitor)) do
      if entry.key == key then
        focus(monitor, entry)
        return
      end
    end
  end
end

function o.step_dynamic_workspace(offset, move_window)
  local function step()
    local monitor = hl.get_active_monitor()
    local workspace = monitor and monitor.active_workspace
    if not workspace or workspace.special then
      return
    end

    local entries = workspace_list(monitor)
    local index
    for i, entry in ipairs(entries) do
      if entry.active then
        index = i
        break
      end
    end
    if not index then
      return
    end

    if move_window then
      local target = entries[index + offset]
      local window = hl.get_active_window()
      if not target or not window or window.pinned or not window.workspace
        or window.workspace.name ~= workspace.name then
        return
      end
      if target.slot and target.slot <= o.workspaces.slots then
        o.workspaces.move_window(target.slot)()
      else
        hl.dispatch(hl.dsp.window.move({ workspace = target.key, window = "address:" .. window.address }))
      end
    else
      local next_index = (index - 1 + offset) % #entries + 1
      if next_index ~= index then
        focus(monitor, entries[next_index])
      end
    end
  end
  o.bind_expressions[step] = string.format("o.step_dynamic_workspace(%d, %s)", offset, tostring(move_window))
  return step
end

function o.focus_dynamic_workspace_index(index)
  local function jump()
    local monitor = hl.get_active_monitor()
    if not monitor then
      return
    end
    local entries = workspace_list(monitor)
    local target = entries[index]
    if target then
      focus(monitor, target)
    end
  end
  o.bind_expressions[jump] = string.format("o.focus_dynamic_workspace_index(%d)", index)
  return jump
end

function o.move_dynamic_workspace_index(index, follow)
  local should_follow = follow ~= false
  local function move()
    local monitor = hl.get_active_monitor()
    local workspace = monitor and monitor.active_workspace
    if not monitor or not workspace or workspace.special then
      return
    end
    local entries = workspace_list(monitor)
    local target = entries[index]
    local window = hl.get_active_window()
    if not target or not window or window.pinned or not window.workspace
      or window.workspace.name ~= workspace.name then
      return
    end
    if target.slot and target.slot <= o.workspaces.slots then
      o.workspaces.move_window(target.slot, should_follow)()
    else
      if should_follow then
        hl.dispatch(hl.dsp.window.move({ workspace = target.key, window = "address:" .. window.address }))
      else
        hl.dispatch(hl.dsp.window.move({ workspace = target.key, window = "address:" .. window.address, follow = false }))
      end
    end
  end
  o.bind_expressions[move] = string.format("o.move_dynamic_workspace_index(%d, %s)", index, tostring(should_follow))
  return move
end

-- Hyprland reloads its Lua configuration on a theme change. Keep named modes
-- in the compositor's private runtime directory so they survive reloads but
-- do not leak into another session or change Omarchy's numbered layouts.
local runtime_dir = os.getenv("XDG_RUNTIME_DIR")
local instance = os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
local named_state = runtime_dir and instance and instance:match("^[%w_.-]+$")
  and (runtime_dir .. "/hypr/" .. instance .. "/hypershell-named-layouts") or nil

local function encode_name(name)
  return (name:gsub(".", function(char) return string.format("%02x", string.byte(char)) end))
end

local function read_named_modes()
  local modes = {}
  local file = named_state and io.open(named_state, "r")
  if not file then return modes end
  for line in file:lines() do
    local encoded, mode = line:match("^(%x+)\t([a-z]+)$")
    if encoded and #encoded % 2 == 0 and (mode == "dwindle" or mode == "scrolling" or mode == "floating") then
      local name = encoded:gsub("(%x%x)", function(byte) return string.char(tonumber(byte, 16)) end)
      modes[name] = mode
    end
  end
  file:close()
  return modes
end

local named_modes = read_named_modes()

local function save_named_modes()
  if not named_state then return end
  local file, err = io.open(named_state .. ".tmp", "w")
  if not file then print("Dynamic Workspaces: cannot save named layouts: " .. tostring(err)); return end
  for name, mode in pairs(named_modes) do
    local written, write_err = file:write(encode_name(name), "\t", mode, "\n")
    if not written then
      file:close()
      os.remove(named_state .. ".tmp")
      print("Dynamic Workspaces: cannot save named layouts: " .. tostring(write_err))
      return
    end
  end
  local ok, close_err = file:close()
  if not ok then
    os.remove(named_state .. ".tmp")
    print("Dynamic Workspaces: cannot save named layouts: " .. tostring(close_err))
    return
  end
  local renamed, rename_err = os.rename(named_state .. ".tmp", named_state)
  if not renamed then
    os.remove(named_state .. ".tmp")
    print("Dynamic Workspaces: cannot save named layouts: " .. tostring(rename_err))
  end
end
local named_watching = false
local named_cascade = 0
local FLOATED_TAG = "omarchy-mode-floated"
local WORKSPACE_TAG = "omarchy-floating-workspace"

-- The Omarchy dock reads numbered layouts from its own helper. Named
-- workspaces keep their mode in this backend instead.
function o.dynamic_workspace_layout(workspace_name)
  for _, workspace in ipairs(hl.get_workspaces()) do
    if workspace.name == workspace_name and not workspace.special
      and not (workspace.id and workspace.id >= 1) then
      return named_modes[workspace.name] or workspace.tiled_layout or ""
    end
  end
  return ""
end

local function has_tag(window, target)
  for _, tag in ipairs(window.tags or {}) do
    if tag == target then
      return true
    end
  end
  return false
end

local function place_floating(window)
  local monitor = window.monitor
  if not monitor or not monitor.width then
    return
  end

  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)
  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end

  local reserved = monitor.reserved or {}
  width = width - (reserved.left or 0) - (reserved.right or 0)
  height = height - (reserved.top or 0) - (reserved.bottom or 0)

  hl.dispatch(hl.dsp.window.resize({
    x = math.min(1100, math.floor(width * 0.64)),
    y = math.min(760, math.floor(height * 0.68)),
    relative = false,
    window = window,
  }))
  hl.dispatch(hl.dsp.window.center({ window = window }))

  named_cascade = (named_cascade + 1) % 5
  hl.dispatch(hl.dsp.window.move({ x = named_cascade * 24 - 48, y = named_cascade * 24 - 48, relative = true, window = window }))
end

local function float_named_windows(windows)
  local to_float = {}
  for _, window in ipairs(windows) do
    hl.dispatch(hl.dsp.window.tag({ tag = "+" .. WORKSPACE_TAG, window = window }))
    if not window.floating and (window.fullscreen or 0) == 0 then
      hl.dispatch(hl.dsp.window.tag({ tag = "+" .. FLOATED_TAG, window = window }))
      to_float[#to_float + 1] = window
    end
  end
  for _, window in ipairs(to_float) do
    hl.dispatch(hl.dsp.window.float({ action = "on", window = window }))
    place_floating(window)
  end
end

local function tile_named_windows(windows)
  for _, window in ipairs(windows) do
    hl.dispatch(hl.dsp.window.tag({ tag = "-" .. WORKSPACE_TAG, window = window }))
    if has_tag(window, FLOATED_TAG) and not window.pinned then
      hl.dispatch(hl.dsp.window.tag({ tag = "-" .. FLOATED_TAG, window = window }))
      hl.dispatch(hl.dsp.window.float({ action = "off", window = window }))
    end
  end
end

local function ensure_named_watch()
  if named_watching then
    return
  end
  named_watching = true

  hl.on("window.open", function(window)
    local ws = window.workspace
    if ws and not (ws.id and ws.id >= 1) and not ws.special and named_modes[ws.name] == "floating" then
      float_named_windows({ window })
    end
  end)

  hl.on("window.move_to_workspace", function(window, workspace)
    if not workspace or (workspace.id and workspace.id >= 1) or workspace.special then
      return
    end
    hl.timer(function()
      if named_modes[workspace.name] == "floating" then
        float_named_windows({ window })
      else
        tile_named_windows({ window })
      end
    end, { type = "oneshot", timeout = 1 })
  end)
end

local function next_named_mode(current, back)
  if back then
    if current == "dwindle" then
      return "floating"
    elseif current == "floating" then
      return "scrolling"
    end
    return "dwindle"
  end

  if current == "dwindle" then
    return "scrolling"
  elseif current == "scrolling" then
    return "floating"
  end
  return "dwindle"
end

function o.cycle_workspace_layout(back)
  local function cycle()
    local monitor = hl.get_active_monitor()
    local workspace = monitor and monitor.active_workspace
    if not workspace or workspace.special then
      return
    end

    if workspace.id and workspace.id >= 1 then
      hl.exec_cmd(back and "omarchy-hyprland-workspace-layout-toggle back" or "omarchy-hyprland-workspace-layout-toggle")
      return
    end

    -- Omarchy's layout helper only handles numbered workspaces. Cycle named
    -- workspaces directly here.
    ensure_named_watch()
    local current = named_modes[workspace.name] or workspace.tiled_layout or "dwindle"
    local next_mode = next_named_mode(current, back)
    named_modes[workspace.name] = next_mode
    save_named_modes()

    local windows = hl.get_workspace_windows("name:" .. workspace.name)
    local i18n_key
    if next_mode == "floating" then
      float_named_windows(windows)
      i18n_key = "layout.workspaceFloating"
    else
      if current == "floating" then
        tile_named_windows(windows)
      end
      hl.workspace_rule({ workspace = "name:" .. workspace.name, layout = next_mode })
      i18n_key = next_mode == "scrolling" and "layout.workspaceScrolling" or "layout.workspaceTiling"
    end

    hl.exec_cmd(string.format(
      [[state="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/workspace-layout-notification"; last=""; [ -r "$state" ] && read -r last <"$state"; id=$(omarchy-notification-send -p -r "${last:-0}" -g 󱂬 "$(omarchy-i18n %s)") && [ -n "$id" ] && mkdir -p "$(dirname "$state")" && printf '%%s\n' "$id" >"$state"; omarchy-shell -q omarchy.workspaces refresh; omarchy-shell -q omarchy.dock refresh]],
      i18n_key
    ))
  end
  o.bind_expressions[cycle] = string.format("o.cycle_workspace_layout(%s)", tostring(back == true))
  return cycle
end

if next(named_modes) then
  ensure_named_watch()
  -- Wait for Hyprland to finish loading its configuration before restoring
  -- the workspace rules and arranging windows that remain on those workspaces.
  hl.timer(function()
    for _, workspace in ipairs(hl.get_workspaces()) do
      local mode = named_modes[workspace.name]
      if mode and not workspace.special and not (workspace.id and workspace.id >= 1) then
        if mode == "floating" then
          float_named_windows(hl.get_workspace_windows("name:" .. workspace.name))
        else
          hl.workspace_rule({ workspace = "name:" .. workspace.name, layout = mode })
        end
      end
    end
    hl.exec_cmd("omarchy-shell -q omarchy.workspaces refresh; omarchy-shell -q omarchy.dock refresh")
  end, { type = "oneshot", timeout = 1 })
end
