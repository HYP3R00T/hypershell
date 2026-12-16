import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Carbon v1's date button at the right end of the bottom strip, and its
// calendar, which grows up out of the strip as part of the frame: the
// frame's fill, joined to the strip below and the right edge by concave
// curves, with no outline, as the notification corner is at the top. Left click opens the calendar, right click cycles the
// date format, middle click opens Omarchy's timezone menu.
Item {
  id: date

  required property var bar
  required property var screen

  readonly property color ink: Commons.Color.bar.text
  // The same surfaces as the notch and the corners: the frame's fill, darker
  // tiles, and the palette's lighter background as the hover.
  readonly property string glassPath: calendar.glassPath
  readonly property color fill: Commons.Color.bar.background
  readonly property color tile: bar.themeColor("dark_background", Qt.lighter(fill, 1.4))
  readonly property color hoverTile: bar.themeColor("background", Qt.lighter(fill, 1.8))
  readonly property real fontScale: Style.fontScale
  readonly property var formats: ["ddd d MMM", "d MMMM 'W'ww yyyy", "yyyy-MM-dd", "ddd HH:mm"]
  property int formatIndex: 0
  property bool open: false
  property date now: new Date()

  Timer {
    interval: 1000 * (60 - date.now.getSeconds())
    running: true
    repeat: true
    onTriggered: { date.now = new Date(); interval = 60000 }
  }

  // ISO 8601 week number.
  function isoWeek(d) {
    var t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
    var day = t.getUTCDay() || 7
    t.setUTCDate(t.getUTCDate() + 4 - day)
    var yearStart = new Date(Date.UTC(t.getUTCFullYear(), 0, 1))
    return Math.ceil(((t - yearStart) / 86400000 + 1) / 7)
  }
  function label(d, format) {
    var week = String(isoWeek(d)).padStart(2, "0")
    return Qt.formatDateTime(d, format.replace("ww", week))
  }

  IpcHandler {
    target: "hyperoot-calendar"
    function toggle(): string { date.open = !date.open; return date.open ? "open" : "closed" }
  }

  implicitWidth: text.implicitWidth + 16
  implicitHeight: 32

  Rectangle {
    anchors.fill: parent
    radius: 7
    color: date.open || mouse.pressed ? date.hoverTile : mouse.containsMouse ? date.tile : "transparent"
  }
  Text {
    id: text
    anchors.centerIn: parent
    text: date.label(date.now, date.formats[date.formatIndex])
    color: date.ink
    font.pixelSize: Math.round(12 * date.fontScale)
    renderType: Text.CurveRendering
  }
  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: function(event) {
      if (event.button === Qt.RightButton) date.formatIndex = (date.formatIndex + 1) % date.formats.length
      else if (event.button === Qt.MiddleButton) Quickshell.execDetached(["omarchy-menu-timezone"])
      else date.open = !date.open
    }
  }

  // ---------------------------------------------------------- calendar card
  PanelWindow {
    id: calendar
    screen: date.screen
    visible: progress > 0
    color: "transparent"
    surfaceFormat.opaque: false
    WlrLayershell.namespace: "hyperoot-strip-calendar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: date.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    property date month: new Date()
    onVisibleChanged: if (visible) { var d = new Date(); month = new Date(d.getFullYear(), d.getMonth(), 1); card.forceActiveFocus() }

    // Grows out of the strip as the notification corner grows out of the
    // top: 220 ms in, 150 ms out.
    property real progress: date.open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Style.duration(date.open ? 220 : 150); easing.type: Easing.OutCubic } }

    readonly property int shoulder: 8
    readonly property int cardRadius: 12
    readonly property int cardWidth: 300
    readonly property real fullHeight: content.implicitHeight + 24
    readonly property real stripTop: height - date.bar.stripThickness
    readonly property real edgeLeft: width - date.bar.frameThickness
    readonly property real cardLeft: edgeLeft - cardWidth
    readonly property real cardHeight: Math.round(fullHeight * progress)
    readonly property real cardTop: stripTop - cardHeight

    readonly property int firstDay: Qt.locale().firstDayOfWeek % 7

    // In glass mode the notch window paints this outline with the frame
    // ring as one surface; see NotchWindow.
    readonly property string glassPath: {
      if (!visible || cardHeight < 0.5) return ""
      var l = cardLeft, t = cardTop, b = stripTop, e = edgeLeft, w = width
      var s = Math.min(shoulder, cardHeight / 2)
      var r = Math.min(cardRadius, Math.max(0, cardHeight - s))
      return "M" + (l - s) + " " + b + " A" + s + " " + s + " 0 0 0 " + l + " " + (b - s)
        + " L" + l + " " + (t + r) + " A" + r + " " + r + " 0 0 1 " + (l + r) + " " + t
        + " L" + (e - s) + " " + t + " A" + s + " " + s + " 0 0 0 " + e + " " + (t - s)
        + " L" + w + " " + (t - s) + " L" + w + " " + b + " Z"
    }

    readonly property var cells: {
      var first = new Date(month.getFullYear(), month.getMonth(), 1)
      var offset = (first.getDay() - firstDay + 7) % 7
      var start = new Date(first.getFullYear(), first.getMonth(), 1 - offset)
      var out = []
      for (var i = 0; i < 42; i++) out.push(new Date(start.getFullYear(), start.getMonth(), start.getDate() + i))
      // Drop a last row wholly in the next month.
      if (out[35].getMonth() !== month.getMonth()) out = out.slice(0, 35)
      return out
    }

    MouseArea {
      anchors.fill: parent
      onClicked: date.open = false
    }

    // The silhouette, from the strip's top edge round to the right edge.
    Shape {
      id: silhouette
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      readonly property real l: calendar.cardLeft
      readonly property real t: calendar.cardTop
      readonly property real b: calendar.stripTop
      readonly property real e: calendar.edgeLeft
      readonly property real w: calendar.width
      readonly property real s: Math.min(calendar.shoulder, calendar.cardHeight / 2)
      readonly property real r: Math.min(calendar.cardRadius, Math.max(0, calendar.cardHeight - s))
      ShapePath {
        fillColor: date.bar.glassRing ? "transparent" : date.bar.surface(date.fill)
        strokeWidth: -1
        startX: silhouette.l - silhouette.s; startY: silhouette.b
        PathArc { x: silhouette.l; y: silhouette.b - silhouette.s; radiusX: silhouette.s; radiusY: silhouette.s; direction: PathArc.Counterclockwise }
        PathLine { x: silhouette.l; y: silhouette.t + silhouette.r }
        PathArc { x: silhouette.l + silhouette.r; y: silhouette.t; radiusX: silhouette.r; radiusY: silhouette.r }
        PathLine { x: silhouette.e - silhouette.s; y: silhouette.t }
        PathArc { x: silhouette.e; y: silhouette.t - silhouette.s; radiusX: silhouette.s; radiusY: silhouette.s; direction: PathArc.Counterclockwise }
        PathLine { x: silhouette.w; y: silhouette.t - silhouette.s }
        PathLine { x: silhouette.w; y: silhouette.b }
        PathLine { x: silhouette.l - silhouette.s; y: silhouette.b }
      }
    }

    Item {
      id: reveal
      x: calendar.cardLeft
      y: calendar.cardTop
      width: calendar.cardWidth
      height: calendar.cardHeight
      clip: true
      Item {
        id: card
        width: calendar.cardWidth
        height: calendar.fullHeight
        // The content rises with the top edge, out of the strip.
        y: calendar.cardHeight - calendar.fullHeight
        opacity: Math.min(1, calendar.progress * 1.6)
        focus: true
        Keys.onEscapePressed: date.open = false
        MouseArea { anchors.fill: parent }

        Column {
          id: content
          x: 12; y: 12
          width: parent.width - 24
          spacing: 8

          Item {
            width: parent.width
            height: 28
            component NavButton: Rectangle {
              id: nav
              property string glyph
              property int step
              width: 28; height: 28
              radius: 7
              color: navMouse.containsMouse ? date.tile : "transparent"
              Text { anchors.centerIn: parent; text: nav.glyph; color: date.ink; font.pixelSize: Math.round(15 * date.fontScale) }
              MouseArea {
                id: navMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: calendar.month = new Date(calendar.month.getFullYear(), calendar.month.getMonth() + nav.step, 1)
              }
            }
            NavButton { anchors.left: parent.left; glyph: "‹"; step: -1 }
            // The month's name; a click goes back to this month.
            Text {
              anchors.centerIn: parent
              text: Qt.formatDate(calendar.month, "MMMM yyyy")
              color: date.ink
              font.pixelSize: Math.round(13 * date.fontScale)
              font.weight: Font.Medium
              MouseArea {
                anchors.fill: parent
                onClicked: { var d = new Date(); calendar.month = new Date(d.getFullYear(), d.getMonth(), 1) }
              }
            }
            NavButton { anchors.right: parent.right; glyph: "›"; step: 1 }
          }

          Grid {
            id: grid
            width: parent.width
            columns: 8
            columnSpacing: 2
            rowSpacing: 4
            readonly property real cellWidth: (width - 7 * columnSpacing) / 8

            Repeater {
              model: 8
              Text {
                required property int index
                width: grid.cellWidth
                horizontalAlignment: Text.AlignHCenter
                text: index === 0 ? "Wk" : Qt.locale().dayName((calendar.firstDay + index - 1) % 7, Locale.ShortFormat)
                color: Qt.rgba(date.ink.r, date.ink.g, date.ink.b, 0.55)
                font.pixelSize: Math.round(11 * date.fontScale)
              }
            }
            Repeater {
              model: calendar.cells.length / 7 * 8
              Rectangle {
                required property int index
                readonly property bool weekCell: index % 8 === 0
                readonly property date day: calendar.cells[Math.floor(index / 8) * 7 + Math.max(0, index % 8 - 1)]
                readonly property bool today: !weekCell && day.toDateString() === date.now.toDateString()
                readonly property bool inMonth: day.getMonth() === calendar.month.getMonth()
                width: grid.cellWidth
                height: 26
                radius: 6
                color: today ? Commons.Color.accent : !weekCell && dayMouse.containsMouse ? date.tile : "transparent"
                MouseArea { id: dayMouse; anchors.fill: parent; hoverEnabled: !parent.weekCell }
                Text {
                  anchors.centerIn: parent
                  text: parent.weekCell ? String(date.isoWeek(calendar.cells[Math.floor(parent.index / 8) * 7 + (4 - calendar.firstDay + 7) % 7])) : String(parent.day.getDate())
                  color: parent.today ? Commons.Color.bar.background
                    : parent.weekCell || !parent.inMonth ? Qt.rgba(date.ink.r, date.ink.g, date.ink.b, 0.4) : date.ink
                  font.pixelSize: Math.round(12 * date.fontScale)
                }
              }
            }
          }
        }
      }
  }
  }
}
