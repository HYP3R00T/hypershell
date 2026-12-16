import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "FrameModel.js" as FrameModel
import "ThemeConfig.js" as ThemeConfig

// A solid frame around the desktop, drawn as one ring whose hole has rounded
// corners, with Omarchy's bar as the edge it sits on. Thin invisible strips
// on the other edges reserve the frame's width, so Hyprland tiles windows
// inside it. Everything is off unless the active theme ships a
// hypershell.toml with an enabled [frame] section.
Item {
  id: root

  // Injected by omarchy-shell: a scoped API whose `bar` reports the active
  // bar's edge and size without handing out the bar itself.
  property var shell: null
  property var manifest: null

  readonly property string themePath: Commons.Color.currentThemePath
  readonly property string stateHome: {
    var xdg = Quickshell.env("XDG_STATE_HOME")
    return xdg ? xdg : Quickshell.env("HOME") + "/.local/state"
  }

  SteadyFile {
    id: configFile
    path: root.themePath + "/hypershell.toml"
  }

  // A theme switch restages the theme folder; the palette changes with it,
  // so read the file again then too.
  Connections {
    target: Commons.Color
    function onBackgroundChanged() { configFile.reread(); glassFlag.reload() }
  }

  readonly property var config: ThemeConfig.parse(configFile.text)
  readonly property var frameConfig: ThemeConfig.section(config, "frame")
  readonly property bool frameOn: ThemeConfig.enabled(frameConfig)
  readonly property int thickness: Math.round(ThemeConfig.number(frameConfig, "thickness", 8, 0, 64))
  // The notch bar's bottom strip ([strip], with [notch] on): the frame's
  // bottom edge becomes that thick, and its reserve leaves one window gap
  // below the windows, as the notch does at the top.
  readonly property int stripThickness: ThemeConfig.enabled(ThemeConfig.section(config, "notch"))
    && ThemeConfig.enabled(ThemeConfig.section(config, "strip"))
    ? Math.round(ThemeConfig.number(ThemeConfig.section(config, "strip"), "thickness", 42, 24, 96)) : 0
  // With the notch bar on, glass mode hands the whole ring to the notch's
  // window, so the top band, the sides and the bottom strip are one
  // see-through surface with one blur and no seams between them.
  readonly property bool notchOn: ThemeConfig.enabled(ThemeConfig.section(config, "notch"))

  // Glass mode is on while this file says "on" (HypeShell Settings'
  // glass.sh rewrites it in place). Until it exists, look again now and then.
  property bool glassOn: false
  property real glassAlpha: 0.7
  FileView {
    id: glassFlag
    path: root.stateHome + "/hypershell/glass"
    printErrors: false
    watchChanges: true
    blockLoading: false
    onLoaded: {
      glassRetry.stop()
      var t = String(text())
      root.glassOn = t.indexOf("on") === 0
      var m = /alpha=([0-9.]+)/.exec(t)
      root.glassAlpha = m ? Math.max(0, Math.min(1, Number(m[1]))) : 0.7
    }
    onLoadFailed: { root.glassOn = false; glassRetry.start() }
    onFileChanged: reload()
  }
  Timer { id: glassRetry; interval: 3000; onTriggered: glassFlag.reload() }

  // The one place a frame colour is made: solid, or the glass alpha of the
  // same colour while glass mode is on.
  function fill(base) {
    if (root.glassOn && root.notchOn) return "transparent"
    return root.glassOn ? Util.alpha(base, root.glassAlpha) : base
  }
  readonly property color frameColor: fill(Commons.Color.bar.background)

  readonly property var barState: root.shell ? root.shell.bar : null
  readonly property string barPosition: barState ? String(barState.position || "top") : "top"
  readonly property bool barHidden: barState ? barState.barHidden === true : false

  // Hyprland reports a window's fullscreen mode only through IPC objects,
  // which are refreshed on demand.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? event.name : ""
      if (name === "fullscreen" || name === "activewindowv2" || name === "workspacev2" || name === "closewindow")
        Hyprland.refreshToplevels()
    }
  }

  Variants {
    model: Quickshell.screens

    Scope {
      id: perScreen
      required property var modelData

      readonly property var screen: modelData
      readonly property int barSize: root.barState ? root.barState.barSizeFor(screen.name) : 0
      readonly property var edges: FrameModel.frameEdges(root.barPosition, root.barHidden)
      readonly property var insets: FrameModel.withStrip(
        FrameModel.insets(root.barPosition, root.barHidden, barSize, root.thickness), root.barPosition, root.stripThickness)

      readonly property var monitor: Hyprland.monitorFor(screen)
      readonly property bool underFullscreen: {
        var workspace = monitor ? monitor.activeWorkspace : null
        var ipc = monitor ? monitor.lastIpcObject : null
        if (!workspace || !ipc) return false
        return FrameModel.fullscreenOn(Hyprland.toplevels.values, workspace.id, workspace.hasFullscreen,
          { x: ipc.x, y: ipc.y, width: screen.width, height: screen.height })
      }

      // Space reservations, one per frame edge. Hyprland hands out exclusive
      // zones layer by layer, so these sit on the overlay layer: the bar, on
      // the top layer, claims its edge first and keeps the full screen width.
      component Reserve: PanelWindow {
        required property string edge
        screen: perScreen.screen
        visible: root.frameOn && root.thickness > 0 && perScreen.edges.indexOf(edge) !== -1
        color: "transparent"
        surfaceFormat.opaque: false
        WlrLayershell.namespace: "hyperoot-frame-reserve"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Normal
        readonly property int size: edge === "bottom" && root.stripThickness > 0
          ? Math.max(root.thickness, root.stripThickness - Style.gapsOut) : root.thickness
        exclusiveZone: size
        implicitWidth: size
        implicitHeight: size
        anchors {
          top: edge !== "bottom"
          bottom: edge !== "top"
          left: edge !== "right"
          right: edge !== "left"
        }
        mask: Region {}
      }

      Reserve { edge: "top" }
      Reserve { edge: "right" }
      Reserve { edge: "bottom" }
      Reserve { edge: "left" }

      // The visible ring. Click-through and never focused.
      PanelWindow {
        id: overlay
        screen: perScreen.screen
        visible: root.frameOn && !perScreen.underFullscreen
        color: "transparent"
        surfaceFormat.opaque: false
        WlrLayershell.namespace: "hyperoot-frame"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region {}

        Canvas {
          id: ring
          anchors.fill: parent
          renderStrategy: Canvas.Cooperative

          readonly property var insets: perScreen.insets
          readonly property real radius: Style.cornerRadius
          readonly property color color: root.frameColor
          readonly property string barEdge: root.barHidden ? "" : root.barPosition

          onInsetsChanged: requestPaint()
          onRadiusChanged: requestPaint()
          onColorChanged: requestPaint()
          onBarEdgeChanged: requestPaint()
          onWidthChanged: requestPaint()
          onHeightChanged: requestPaint()

          onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height
            var i = insets
            // The ring stops where the bar starts, so the bar stays the only
            // owner of its own strip; the hole reaches the bar's inner edge,
            // which leaves the concave corners where it meets the bar.
            var ox = barEdge === "left" ? i.left : 0
            var oy = barEdge === "top" ? i.top : 0
            var ow = w - ox - (barEdge === "right" ? i.right : 0)
            var oh = h - oy - (barEdge === "bottom" ? i.bottom : 0)
            var hx = i.left, hy = i.top
            var hw = Math.max(0, w - i.left - i.right)
            var hh = Math.max(0, h - i.top - i.bottom)
            var r = Math.max(0, Math.min(radius, hw / 2, hh / 2))

            ctx.fillStyle = color
            ctx.beginPath()
            ctx.rect(ox, oy, ow, oh)
            ctx.moveTo(hx + r, hy)
            ctx.arcTo(hx, hy, hx, hy + r, r)
            ctx.lineTo(hx, hy + hh - r)
            ctx.arcTo(hx, hy + hh, hx + r, hy + hh, r)
            ctx.lineTo(hx + hw - r, hy + hh)
            ctx.arcTo(hx + hw, hy + hh, hx + hw, hy + hh - r, r)
            ctx.lineTo(hx + hw, hy + r)
            ctx.arcTo(hx + hw, hy, hx + hw - r, hy, r)
            ctx.closePath()
            ctx.fillRule = Qt.OddEvenFill
            ctx.fill()
          }
        }
      }
    }
  }
}
