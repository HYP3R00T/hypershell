local active_border_color = "#9a9ea6"
local inactive_border_color = "rgba(2a2c30ff)"

hl.config({
  general = {
    col = {
      active_border = active_border_color,
      inactive_border = inactive_border_color,
    },
  },

  group = {
    col = {
      border_active = active_border_color,
      border_inactive = inactive_border_color,
    },
  },

  decoration = {
    rounding = 6,
    rounding_power = 3,
  },
})

-- Enable Hyprland's frosted-glass blur (same settings as the glassy bar)
-- and apply a subtle opacity so windows blur what is behind them.
require("default.hypr.glass")()
o.window(".*", { opacity = "0.92 0.88" })

hl.layer_rule({
  match = { namespace = "^omarchy-bar$" },
  blur = true,
  ignore_alpha = 0.3,
})
