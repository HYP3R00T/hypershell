-- Cinder: window geometry and borders for the frame look.
--
-- Omarchy loads this file after its own defaults and before ~/.config/hypr/*.lua
-- and its toggles, so personal files and toggles still win over these values.
-- The shell copies decoration.rounding into Style.cornerRadius and half of
-- general.gaps_out into Style.gapsOut, so the frame's inner corners and the
-- shell's popups follow these numbers. See docs/designs/cinder-theme.md.

local home = os.getenv("HOME") or ""
local state_home = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")

-- Border colours come from the theme's colors.toml, the single palette source.
local active_border = "rgb(5a524c)"
local inactive_border = "rgb(24211f)"
local colors = io.open(state_home .. "/omarchy/current/theme/colors.toml", "r")
if colors then
  for line in colors:lines() do
    local key, hex = line:match('^%s*(hyprland_%a+_border)%s*=%s*"#(%x%x%x%x%x%x)"')
    if key == "hyprland_active_border" then
      active_border = "rgb(" .. hex .. ")"
    elseif key == "hyprland_inactive_border" then
      inactive_border = "rgb(" .. hex .. ")"
    end
  end
  colors:close()
end

hl.config({
  general = {
    -- Even on every side: the frame (Phase 2) reserves its own 8 px strip,
    -- and toasts place themselves from gaps_out / 2, so 16 keeps them clear.
    gaps_in = 6,
    gaps_out = 16,
    border_size = 1,
    col = {
      active_border = active_border,
      inactive_border = inactive_border,
    },
  },

  decoration = {
    -- Matches the frame's inner corner radius.
    rounding = 12,
    rounding_power = 2,
  },

  group = {
    col = {
      border_active = active_border,
      border_inactive = inactive_border,
    },
  },
})

-- Glass recording mode groundwork. HypeShell surfaces use fixed hyperoot-*
-- layer namespaces; while `hypershell glass on` has written its flag, blur
-- them the same way Omarchy's Glassy toggle blurs omarchy-bar. Omarchy's own
-- toggles turn blur on and fade windows, so nothing here does that.
local glass_flag = io.open(state_home .. "/hypershell/glass", "r")
if glass_flag then
  glass_flag:close()
  hl.layer_rule({
    match = { namespace = "^hyperoot-.+$" },
    blur = true,
    ignore_alpha = 0.3,
  })
end
