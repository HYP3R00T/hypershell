.pragma library

var EDGES = ["top", "right", "bottom", "left"]

// The edges the frame reserves: every edge but the one the bar sits on, or
// all four while the bar is hidden.
function frameEdges(barPosition, barHidden) {
  var bar = EDGES.indexOf(String(barPosition)) === -1 ? "top" : String(barPosition)
  return EDGES.filter(function(edge) { return barHidden || edge !== bar })
}

// How much of each edge belongs to the frame or the bar. The frame's hole is
// the screen less these insets.
function insets(barPosition, barHidden, barSize, thickness) {
  var out = { top: 0, right: 0, bottom: 0, left: 0 }
  var edges = frameEdges(barPosition, barHidden)
  for (var i = 0; i < EDGES.length; i++) {
    var edge = EDGES[i]
    if (edges.indexOf(edge) !== -1) out[edge] = thickness
    else out[edge] = Math.max(0, barSize)
  }
  return out
}

// The bottom edge widened to the notch bar's strip, unless the bar itself
// sits there.
function withStrip(insets, barPosition, stripThickness) {
  if (!(stripThickness > 0) || String(barPosition) === "bottom") return insets
  var out = { top: insets.top, right: insets.right, bottom: Math.max(insets.bottom, stripThickness), left: insets.left }
  return out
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
  module.exports = { frameEdges: frameEdges, insets: insets, withStrip: withStrip, fullscreenOn: fullscreenOn }
}
