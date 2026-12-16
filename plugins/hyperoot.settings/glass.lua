-- HypeShell glass mode, the Hyprland half: loaded from ~/.config/hypr/hyprland.lua
-- after Omarchy's toggles, so it has the last word over Omarchy's Glassy
-- window opacity and blur. It does nothing unless glass.sh has written "on".
--
--   pcall(dofile, os.getenv("HOME") .. "/.config/omarchy/plugins/hyperoot.settings/glass.lua")
--
-- The two levels are the user's, in [glass] of ~/.config/hypershell/settings.toml
-- (glass.sh documents them): opacity sets every window's opacity, and blur the
-- blur's size and passes. A change reloads Hyprland, which runs this again.

local home = os.getenv("HOME") or ""
local state_home = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local config_home = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")

local flag = io.open(state_home .. "/hypershell/glass", "r")
if not flag then
  return
end
local on = (flag:read("l") or ""):match("^on")
flag:close()
if not on then
  return
end

local levels = { opacity = 70, blur = 50 }
local settings = io.open(config_home .. "/hypershell/settings.toml", "r")
if settings then
  local in_glass = false
  for line in settings:lines() do
    local section = line:match("^%s*%[([^%]]+)%]%s*$")
    if section then
      in_glass = section == "glass"
    elseif in_glass then
      local key, value = line:match("^%s*(%a+)%s*=%s*(%d+)")
      if key and levels[key] then
        levels[key] = math.min(100, tonumber(value))
      end
    end
  end
  settings:close()
end

-- Windows: 0.5 see-through at 0, Omarchy's Glassy 0.75 at 50, solid at 100.
local window = 0.5 + 0.5 * levels.opacity / 100
o.window(".*", { opacity = string.format("%.3f %.3f", window, window) })

-- Blur: none at 0, Omarchy's Glassy look (size 4, 2 passes) near 50.
if levels.blur == 0 then
  hl.config({ decoration = { blur = { enabled = false } } })
else
  local passes = levels.blur < 34 and 1 or levels.blur < 67 and 2 or 3
  hl.config({ decoration = { blur = { enabled = true, size = math.max(1, math.floor(levels.blur * 8 / 100 + 0.5)), passes = passes } } })
end

-- Omarchy's panels inside the notch bar's control centre take the glass
-- alpha too; blur behind them even when it is below Glassy's own 0.3 cut.
hl.layer_rule({
  match = { namespace = "^omarchy-keyboard-panel$" },
  blur = true,
  ignore_alpha = 0.05,
})
