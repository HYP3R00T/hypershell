import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// The clipboard corner, cut into the frame's top-left corner like the
// notification corner. Resting the pointer there shows only a small pill
// with a clipboard icon, never the contents, so a screen recording cannot
// catch them by accident. A click opens the history (ClipboardList.qml) and
// gives it the keyboard; Escape or a click outside closes it.
PanelWindow {
  id: corner

  required property var bar
  property bool hidden: false

  readonly property int thickness: Math.max(2, bar.frameThickness)
  readonly property int shoulder: 8
  readonly property int radius: 12
  readonly property int pillSize: 34
  readonly property int fullWidth: 320
  readonly property int fullHeight: 460
  readonly property int hotSize: 22

  // Palette, as the notch's.
  readonly property color fill: Commons.Color.bar.background
  readonly property color ink: Commons.Color.bar.text
  readonly property color muted: bar.themeColor("light_foreground", Qt.rgba(ink.r, ink.g, ink.b, 0.6))
  readonly property color tile: bar.themeColor("dark_background", Qt.lighter(fill, 1.4))
  readonly property color hoverTile: bar.themeColor("background", Qt.lighter(fill, 1.8))
  readonly property color accent: Commons.Color.accent
  readonly property string iconFont: Style.font.family
  function px(n) { return Math.round(n * Style.fontScale) }

  // ---------------------------------------------------------------- state
  property bool peek: false
  property bool pinned: false
  // Only the pinned drawer shows the history.
  readonly property bool open: pinned && !hidden

  Timer { id: reveal; interval: 150; onTriggered: corner.peek = true }
  Timer { id: leave; interval: 220; onTriggered: corner.peek = false }

  function pin() { reveal.stop(); leave.stop(); pinned = true }
  function dismiss() { pinned = false; peek = false }

  IpcHandler {
    target: "hyperoot-clipboard"
    function toggle(): string {
      if (corner.pinned) corner.dismiss(); else corner.pin()
      return corner.pinned ? "open" : "closed"
    }
  }

  // ---------------------------------------------------------------- window
  visible: !hidden
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "hyperoot-clipboard-corner"
  WlrLayershell.layer: WlrLayer.Overlay
  // OnDemand whenever anything shows, not only once pinned: a click on a
  // layer without keyboard interactivity makes Hyprland refocus the window
  // under the pointer, which in the scrolling layout scrolls to it.
  // OnDemand takes the keyboard on a click only, never on hover.
  WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; left: true }
  implicitWidth: thickness + fullWidth + shoulder
  implicitHeight: thickness + fullHeight + shoulder

  HyprlandFocusGrab {
    windows: [corner]
    active: corner.pinned
    onCleared: corner.dismiss()
  }
  onHiddenChanged: if (hidden) dismiss()

  // The drawer's size: nothing, the pill, or the history.
  readonly property real targetW: hidden ? 0 : pinned ? fullWidth : peek ? pillSize : 0
  readonly property real targetH: hidden ? 0 : pinned ? fullHeight : peek ? pillSize : 0
  property real dW: targetW
  property real dH: targetH
  Behavior on dW { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
  Behavior on dH { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
  readonly property bool shown: dW > 0.5 && dH > 0.5
  // In glass mode the notch window paints this outline with the frame ring
  // as one surface; see NotchWindow.
  readonly property string glassPath: {
    if (hidden || !shown) return ""
    var t = thickness, w = dW, h = dH
    var s = Math.min(shoulder, w / 2, h / 2)
    var r = Math.min(radius, w / 2, h / 2)
    return "M0 0 L" + (t + w + s) + " 0 L" + (t + w + s) + " " + t
      + " A" + s + " " + s + " 0 0 0 " + (t + w) + " " + (t + s)
      + " L" + (t + w) + " " + (t + h - r)
      + " A" + r + " " + r + " 0 0 1 " + (t + w - r) + " " + (t + h)
      + " L" + (t + s) + " " + (t + h)
      + " A" + s + " " + s + " 0 0 0 " + t + " " + (t + h + s)
      + " L0 " + (t + h + s) + " Z"
  }

  mask: Region {
    Region { x: 0; y: 0; width: corner.hotSize; height: corner.hotSize }
    Region {
      x: 0; y: 0
      width: corner.shown ? corner.thickness + corner.dW + corner.shoulder : 0
      height: corner.shown ? corner.thickness + corner.dH + corner.shoulder : 0
    }
  }

  HoverHandler {
    onHoveredChanged: {
      if (hovered) { leave.stop(); if (!corner.peek) reveal.restart() }
      else { reveal.stop(); leave.restart() }
    }
  }

  // The silhouette: shoulders on the top band and the left band.
  Shape {
    id: shape
    anchors.fill: parent
    visible: corner.shown
    preferredRendererType: Shape.CurveRenderer
    readonly property real t: corner.thickness
    readonly property real w: corner.dW
    readonly property real h: corner.dH
    readonly property real s: Math.min(corner.shoulder, w / 2, h / 2)
    readonly property real r: Math.min(corner.radius, w / 2, h / 2)
    ShapePath {
      fillColor: corner.bar.glassRing ? "transparent" : corner.bar.surface(corner.fill)
      strokeWidth: -1
      startX: 0; startY: 0
      PathLine { x: shape.t + shape.w + shape.s; y: 0 }
      PathLine { x: shape.t + shape.w + shape.s; y: shape.t }
      PathArc { x: shape.t + shape.w; y: shape.t + shape.s; radiusX: shape.s; radiusY: shape.s; direction: PathArc.Counterclockwise }
      PathLine { x: shape.t + shape.w; y: shape.t + shape.h - shape.r }
      PathArc { x: shape.t + shape.w - shape.r; y: shape.t + shape.h; radiusX: shape.r; radiusY: shape.r; direction: PathArc.Clockwise }
      PathLine { x: shape.t + shape.s; y: shape.t + shape.h }
      PathArc { x: shape.t; y: shape.t + shape.h + shape.s; radiusX: shape.s; radiusY: shape.s; direction: PathArc.Counterclockwise }
      PathLine { x: 0; y: shape.t + shape.h + shape.s }
    }
  }

  Item {
    id: pane
    x: corner.thickness
    y: corner.thickness
    width: corner.dW
    height: corner.dH
    clip: true
    visible: corner.shown
    focus: corner.pinned
    Keys.onEscapePressed: corner.dismiss()

    // The pill: only an icon; a click opens the history.
    Text {
      visible: !corner.pinned
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: "\u{F014D}"
      color: pillArea.containsMouse ? corner.ink : corner.muted
      font.family: corner.iconFont
      font.pixelSize: corner.px(16)
    }
    MouseArea {
      id: pillArea
      anchors.fill: parent
      visible: !corner.pinned
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: corner.pin()
    }

    Item {
      visible: corner.pinned
      width: corner.fullWidth
      height: corner.fullHeight
      ClipboardList { drawer: corner }
    }
  }
}
