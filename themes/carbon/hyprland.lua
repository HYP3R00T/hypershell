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

-- Frosted-glass blur and global translucency across Carbon & Omarchy surfaces.
local function read_carbon_blur()
  local enabled = true
  local size = 8
  local passes = 3
  local alpha = 1.0
  local apps = { "com.mitchellh.ghostty", "Alacritty", "kitty", "foot", "org.omarchy.agent", "dev.zed.Zed", "code", "neovide" }
  local carbon_cfg = io.open(os.getenv("HOME") .. "/.config/omarchy/hypershell-carbon.json", "r")
  if carbon_cfg then
    local raw = carbon_cfg:read("*a")
    carbon_cfg:close()
    if raw:match('"blur"%s*:%s*false') then
      enabled = false
    end
    local s = tonumber(raw:match('"blurSize"%s*:%s*(%d+)'))
    local p = tonumber(raw:match('"blurPasses"%s*:%s*(%d+)'))
    local a = tonumber(raw:match('"frameAlpha"%s*:%s*([%d%.]+)'))
    if s then size = s end
    if p then passes = p end
    if a then alpha = math.max(0.0, math.min(1.0, a)) end
    local arr = raw:match('"transparentApps"%s*:%s*(%b[])')
    if arr then
      local parsed = {}
      for item in arr:gmatch('"([^"]+)"') do
        parsed[#parsed + 1] = item
      end
      apps = parsed
    end
  end
  return enabled, size, passes, alpha, apps
end

local function apply_carbon_blur()
  local blur_enabled, blur_size, blur_passes, frame_alpha, transparent_apps = read_carbon_blur()
  hl.config({
    decoration = {
      blur = {
        enabled = blur_enabled,
        size = blur_size,
        passes = blur_passes,
        new_optimizations = true,
        xray = false,
        contrast = 1.0,
        brightness = 0.85,
        noise = 0.015,
        vibrancy = 0.25,
        vibrancy_darkness = 0.25,
        popups = true,
      },
    },
  })

  if frame_alpha < 0.98 and #transparent_apps > 0 then
    local escaped = {}
    for _, cls in ipairs(transparent_apps) do
      escaped[#escaped + 1] = cls:gsub("([%.%+%-%*%?%[%]%^%$%(%)])", "\\%1")
    end
    local win_alpha = math.max(0.65, math.min(0.95, frame_alpha + 0.25))
    o.window("^(" .. table.concat(escaped, "|") .. ")$", { opacity = string.format("%.2f %.2f", win_alpha, win_alpha) })
  end
end

apply_carbon_blur()
hl.on("config.reloaded", apply_carbon_blur)

do
  local blur_enabled = read_carbon_blur()
  if blur_enabled then
    -- Surfaces that touch the frame or dock blur the same backdrop, the
    -- wallpaper, so a popup and the edge it grows from never blur each other
    -- and leave a seam where they meet.
    for _, ns in ipairs({
      "^omarchy-(bar|dock|dock-apps|dock-preview|notifications|osd|top-preview|top-preview-frame)$",
      "^linear-carbon-(notification-corner|corner-.*)$",
      "^hypershell-(dock-calendar|dock-tray-manage)$",
    }) do
      hl.layer_rule({
        match = { namespace = ns },
        blur = true,
        ignore_alpha = 0.05,
        xray = true,
      })
    end
    -- Centered dialogs blur only their card, never the dim layer that covers
    -- the rest of the screen: carbon-surfaces.py keeps those scrims at 0.20,
    -- below this threshold.
    for _, ns in ipairs({
      "^omarchy-(menu|polkit|reminders|clipboard|emojis|image-selector|keyboard-panel|network-qr)$",
      "^hypershell-carbon-settings$",
    }) do
      hl.layer_rule({
        match = { namespace = ns },
        blur = true,
        ignore_alpha = 0.25,
      })
    end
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
