-- Match the window corners to the Carbon frame.
local active_border = "#666666"
local inactive_border = "#393939"
local colors = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme/colors.toml", "r")
if colors then
  for line in colors:lines() do
    local key, color = line:match('^%s*(hyprland_%a+_border)%s*=%s*"(#%x%x%x%x%x%x)"')
    if key == "hyprland_active_border" then
      active_border = color
    elseif key == "hyprland_inactive_border" then
      inactive_border = color
    end
  end
  colors:close()
end

hl.config({
  general = {
    gaps_in = 6,
    -- Sides include the 5 px bezel; keep 7 px visual gap around all four edges.
    gaps_out = { top = 7, right = 6, bottom = 7, left = 6 },
    col = {
      active_border = active_border,
      inactive_border = inactive_border,
    },
  },
  decoration = { rounding = 8 },
  group = {
    col = {
      border_active = active_border,
      border_inactive = inactive_border,
    },
  },
})

-- Keep the 5 px side bezels clear even after looknfeel.lua reloads.
hl.on("config.reloaded", function()
  local no_gaps = io.open(os.getenv("HOME") .. "/.local/state/omarchy/toggles/hypr/window-no-gaps.lua", "r")
  if no_gaps then
    no_gaps:close()
    hl.config({
      general = {
        gaps_out = { top = 0, right = 5, bottom = 0, left = 5 },
      },
    })
    return
  end

  hl.config({
    general = {
      gaps_in = 6,
      gaps_out = { top = 7, right = 6, bottom = 7, left = 6 },
    },
  })
end)

-- Frosted-glass blur behind Carbon's frame, notch, dock, corners, and settings.
local blur_enabled = true
local carbon_cfg = io.open(os.getenv("HOME") .. "/.config/omarchy/hypershell-carbon.json", "r")
if carbon_cfg then
  local raw = carbon_cfg:read("*a")
  carbon_cfg:close()
  if raw:match('"blur"%s*:%s*false') then
    blur_enabled = false
  end
end

if blur_enabled then
  for _, ns in ipairs({
    "^omarchy%-dock$",
    "^omarchy%-top%-preview$",
    "^omarchy%-top%-preview%-frame$",
    "^linear%-carbon%-notification%-corner$",
    "^hypershell%-carbon%-settings$",
    "^hypershell%-dock%-calendar$",
  }) do
    hl.layer_rule({
      match = { namespace = ns },
      blur = true,
      ignore_alpha = 0.2,
    })
  end
end

-- Remove the backdrop dim only while the Quake console is open.
local console = "special:qconsole"
local standard_dim = hl.get_config("decoration.dim_special")
local console_visible = false
local styled_agents = {}

local function update_console()
  local workspace = hl.get_workspace(console)
  local visible = workspace ~= nil and workspace.visible == true
  if visible ~= console_visible then
    hl.config({ decoration = { dim_special = visible and 0 or standard_dim } })
    console_visible = visible
  end

  local agents = {}
  if visible then
    for _, window in ipairs(hl.get_workspace_windows(console)) do
      if window.class == "org.omarchy.agent" and window.pid and window.pid > 0 then
        agents[window.pid] = true
      end
    end
  end

  local command = 'data="$HOME/.config/omarchy/themes/carbon/shell/hypershell/notch-data.py"; '
    .. '[ -f "$data" ] || data="$HOME/.config/omarchy/themes/linear-carbon/shell/notch-data.py"; '
    .. 'python3 "$data" quake-color'
  local changed = false
  for pid in pairs(styled_agents) do
    if not agents[pid] then
      command = command .. " " .. pid
      changed = true
    end
  end
  for pid in pairs(agents) do
    if not styled_agents[pid] then
      command = command .. " " .. pid
      changed = true
    end
  end
  styled_agents = agents
  if changed then hl.exec_cmd(command) end
end

hl.on("workspace.special_active", update_console)
hl.on("window.open", update_console)
hl.on("window.move_to_workspace", update_console)
update_console()
