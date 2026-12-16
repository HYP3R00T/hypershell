.pragma library

// Nerd Font (Material Design) glyphs, as code points so the source stays
// readable. The bar uses the same set.
var GLYPH = {
  wifi: ["\u{F092F}", "\u{F091F}", "\u{F0922}", "\u{F0925}", "\u{F0928}"],
  wifiOff: "\u{F092E}",
  ethernet: "\u{F0200}",
  volumeOff: "\u{F0581}",
  volumeLow: "\u{F057F}",
  volumeMedium: "\u{F0580}",
  volumeHigh: "\u{F057E}",
  bluetoothOff: "\u{F00B2}",
  bluetoothOn: "\u{F00AF}",
  bluetoothConnected: "\u{F00B1}",
  battery: ["\u{F007A}", "\u{F007B}", "\u{F007C}", "\u{F007D}", "\u{F007E}",
    "\u{F007F}", "\u{F0080}", "\u{F0081}", "\u{F0082}", "\u{F0079}"],
  batteryCharging: "\u{F0084}",
  music: "\u{F075A}",
  play: "\u{F040A}",
  pause: "\u{F03E4}",
  previous: "\u{F04AE}",
  next: "\u{F04AD}",
  bell: "\u{F009A}"
}

function wifiGlyph(strength) {
  var s = Math.max(0, Math.min(100, Number(strength) || 0))
  return GLYPH.wifi[Math.min(4, Math.floor(s / 20))]
}

function networkGlyph(kind, strength) {
  if (kind === "ethernet") return GLYPH.ethernet
  if (kind === "wifi") return wifiGlyph(strength)
  return GLYPH.wifiOff
}

function volumeGlyph(volume, muted) {
  if (muted || !(volume > 0)) return GLYPH.volumeOff
  if (volume < 0.34) return GLYPH.volumeLow
  if (volume < 0.67) return GLYPH.volumeMedium
  return GLYPH.volumeHigh
}

function bluetoothGlyph(enabled, connected) {
  if (!enabled) return GLYPH.bluetoothOff
  return connected > 0 ? GLYPH.bluetoothConnected : GLYPH.bluetoothOn
}

function batteryGlyph(fraction, charging) {
  if (charging) return GLYPH.batteryCharging
  var level = Math.max(0, Math.min(1, Number(fraction) || 0))
  return GLYPH.battery[Math.min(9, Math.floor(level * 10))]
}

function clip(value, max) {
  var s = String(value === undefined || value === null ? "" : value).replace(/\s+/g, " ").trim()
  return s.length > max ? s.slice(0, max) : s
}

// The newest few entries of Omarchy's notification history, read-only and
// bounded: the file is parsed at most once per change, only a capped number
// of entries is looked at, and every field is trimmed to a short plain string.
function recentNotifications(text, limit) {
  var raw = String(text || "")
  if (raw === "" || raw.length > 4 * 1024 * 1024) return []
  var list
  try {
    list = JSON.parse(raw)
  } catch (e) {
    return []
  }
  if (!Array.isArray(list)) return []
  var tail = list.slice(-200)
  var out = []
  for (var i = 0; i < tail.length; i++) {
    var n = tail[i]
    if (!n || typeof n !== "object") continue
    var summary = clip(n.summary, 120)
    var body = clip(n.body, 200)
    if (summary === "" && body === "") continue
    out.push({
      key: clip(n.key, 64) || String(i),
      app: clip(n.app, 48),
      summary: summary,
      body: body,
      ts: Number(n.ts) || 0
    })
  }
  out.sort(function(a, b) { return b.ts - a.ts })
  return out.slice(0, Math.max(0, limit))
}

// A Hyprland fullscreen window (mode 2 or 3, not a maximized one) that covers
// this screen. Mirrors how Omarchy's bar decides it is under fullscreen.
function fullscreenOn(toplevels, workspaceId, hasFullscreen, screen) {
  if (!hasFullscreen) return false
  var list = toplevels || []
  for (var i = 0; i < list.length; i++) {
    var toplevel = list[i]
    if (!toplevel || !toplevel.workspace || toplevel.workspace.id !== workspaceId) continue
    var ipc = toplevel.lastIpcObject
    if (!ipc || (Number(ipc.fullscreen) & 2) === 0 || !ipc.at || !ipc.size) continue
    if (ipc.at[0] <= screen.x + 1 && ipc.at[1] <= screen.y + 1
        && ipc.at[0] + ipc.size[0] >= screen.x + screen.width - 1
        && ipc.at[1] + ipc.size[1] >= screen.y + screen.height - 1) return true
  }
  return false
}

if (typeof module !== "undefined") {
  module.exports = {
    GLYPH: GLYPH,
    networkGlyph: networkGlyph,
    volumeGlyph: volumeGlyph,
    bluetoothGlyph: bluetoothGlyph,
    batteryGlyph: batteryGlyph,
    recentNotifications: recentNotifications,
    fullscreenOn: fullscreenOn
  }
}
