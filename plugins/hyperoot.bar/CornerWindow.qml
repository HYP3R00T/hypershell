import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Carbon v1's notification corner: a drawer cut into the frame's top-right
// corner. A new notification slides out of the corner on its own and goes
// back after a while (longer while the pointer rests on it); a click on it
// pins the drawer with the recent list. Resting the pointer in the corner
// peeks the list; a click pins it (Esc or a click outside lets go).
//
// The data and Do Not Disturb come from NotifyHub (bar.notify), which keeps
// Omarchy's own toasts away. Cards removed or cleared here are only hidden
// from this drawer; Omarchy's history file is never written.
PanelWindow {
  id: corner

  required property var bar
  property bool hidden: false

  // v1's measures.
  readonly property int thickness: bar.frameThickness
  readonly property int drawerWidth: 365
  readonly property int shoulder: 8
  readonly property int hotSize: 22
  readonly property int headingHeight: 46
  readonly property int maxListHeight: Math.max(100, Math.min(188, (screen ? screen.height : 1080) - 80))
  readonly property real fontScale: Style.fontScale

  // Palette, as the notch's.
  readonly property color fill: Commons.Color.bar.background
  readonly property color ink: Commons.Color.bar.text
  readonly property color muted: bar.themeColor("light_foreground", Qt.rgba(ink.r, ink.g, ink.b, 0.6))
  readonly property color tile: bar.themeColor("dark_background", Qt.lighter(fill, 1.4))
  readonly property color hoverTile: bar.themeColor("background", Qt.lighter(fill, 1.8))
  readonly property color selected: {
    var tint = bar.themeColor("selection", hoverTile)
    return Qt.tint(tile, Qt.rgba(tint.r, tint.g, tint.b, 0.4))
  }

  // ---------------------------------------------------------------- state
  property bool peek: false
  property bool pinned: false
  readonly property bool open: peek || pinned || arriving
  property string expandedKey: ""

  Timer { id: reveal; interval: 150; onTriggered: corner.peek = true }
  Timer { id: leave; interval: 180; onTriggered: { corner.peek = false; corner.expandedKey = "" } }

  function pin() {
    reveal.stop(); leave.stop()
    pinned = true
    if (hub) hub.dismissAll()
    refreshData()
  }
  function dismiss() {
    pinned = false; peek = false; expandedKey = ""
  }

  IpcHandler {
    target: "hyperoot-notifications"
    function toggle(): string {
      if (corner.pinned || corner.peek) corner.dismiss(); else corner.pin()
      return corner.pinned ? "open" : "closed"
    }
  }

  // ------------------------------------------------------------------ data
  readonly property var hub: bar.notify
  readonly property var service: hub ? hub.service : null
  readonly property bool doNotDisturb: !!hub && hub.doNotDisturb
  readonly property var rows: hub ? hub.rows : []
  function plain(text) { return hub ? hub.plain(text) : "" }
  // Omarchy's own toasts come as app "omarchy-action".
  function appName(row) {
    var app = row ? String(row.app || "") : ""
    return app === "omarchy-action" ? "Omarchy" : plain(app)
  }
  function timeOf(ts) { return hub ? hub.timeOf(ts) : "" }
  function removeRow(key) { if (hub) hub.hide(key) }
  function clearAll() { if (hub) hub.clearAll() }
  function toggleDnd() { if (hub) hub.toggleDnd() }
  function refreshData() { if (hub) hub.refresh() }

  // ---------------------------------------------------------------- arrival
  // A new notification shows on its own in the drawer's place until its time
  // is up, then the hub moves on to the next one.
  readonly property var arrival: hub && hub.held ? hub.current : null
  readonly property bool arriving: !!arrival && !peek && !pinned && !hidden
  Timer {
    id: arrivalTimer
    interval: corner.hub ? corner.hub.durationOf(corner.arrival) : 6000
    running: corner.arriving && !hover.hovered
    onTriggered: corner.hub.dismissCurrent()
  }
  onArrivalChanged: arrivalTimer.restart()

  // ---------------------------------------------------------------- window
  visible: !hidden
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "hyperoot-notification-corner"
  WlrLayershell.layer: WlrLayer.Overlay
  // OnDemand whenever the drawer shows: a click on a layer without keyboard
  // interactivity makes Hyprland refocus the window under the pointer, which
  // in the scrolling layout scrolls to it (see ClipboardCorner.qml).
  WlrLayershell.keyboardFocus: progress > 0 ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; right: true }
  implicitWidth: drawerWidth + thickness + shoulder
  implicitHeight: thickness + headingHeight + maxListHeight + 12 + shoulder

  HyprlandFocusGrab {
    windows: [corner]
    active: corner.pinned
    onCleared: corner.dismiss()
  }

  // Open and close, as v1: 220 ms in, 150 ms out.
  property real progress: open ? 1 : 0
  Behavior on progress {
    NumberAnimation { duration: corner.open ? 220 : 150; easing.type: Easing.OutCubic }
  }

  readonly property real listHeight: Math.min(maxListHeight, Math.max(44, list.contentHeight))
  readonly property bool showingArrival: arriving && !peek && !pinned
  readonly property real fullHeight: showingArrival ? arrivalCard.implicitHeight + 16 : headingHeight + listHeight + 12
  readonly property real drawerW: Math.round(drawerWidth * progress)
  readonly property real drawerH: Math.round(fullHeight * progress)
  readonly property real drawerLeft: width - thickness - drawerW
  readonly property real drawerBottom: thickness + drawerH
  // In glass mode the notch window paints this outline (in screen
  // coordinates) with the frame ring as one surface; see NotchWindow.
  readonly property string glassPath: {
    if (hidden || !(progress > 0.001)) return ""
    var x0 = (screen ? screen.width : width) - width
    var l = drawerLeft, b = drawerBottom, t = thickness, w = width
    var s = Math.min(shoulder, drawerW / 2, drawerH / 2)
    function p(x, y) { return (x0 + x) + " " + y }
    return "M" + p(l - s, 0) + " L" + p(w, 0) + " L" + p(w, b + s) + " L" + p(w - t, b + s)
      + " A" + s + " " + s + " 0 0 0 " + p(w - t - s, b) + " L" + p(l + s, b)
      + " A" + s + " " + s + " 0 0 1 " + p(l, b - s) + " L" + p(l, t + s)
      + " A" + s + " " + s + " 0 0 0 " + p(l - s, t) + " Z"
  }

  mask: Region {
    Region { x: corner.width - corner.hotSize; y: 0; width: corner.hotSize; height: corner.hotSize }
    Region {
      x: corner.progress > 0 ? corner.drawerLeft - corner.shoulder : corner.width
      y: 0
      width: corner.progress > 0 ? corner.width - x : 0
      height: corner.progress > 0 ? corner.drawerBottom + corner.shoulder : 0
    }
  }

  HoverHandler {
    id: hover
    onHoveredChanged: {
      if (hovered) { leave.stop(); if (!corner.open) reveal.restart() }
      else { reveal.stop(); if (!corner.pinned) leave.restart() }
    }
  }
  TapHandler {
    onTapped: if (!corner.pinned) corner.pin()
  }

  // The silhouette: frame-coloured, joined to the frame's top edge at the left
  // and its right edge at the bottom by concave curves, convex at the corner.
  Shape {
    id: silhouette
    anchors.fill: parent
    visible: corner.progress > 0.001
    preferredRendererType: Shape.CurveRenderer
    readonly property real l: corner.drawerLeft
    readonly property real b: corner.drawerBottom
    readonly property real t: corner.thickness
    readonly property real w: corner.width
    readonly property real s: Math.min(corner.shoulder, corner.drawerW / 2, corner.drawerH / 2)
    ShapePath {
      fillColor: corner.bar.glassRing ? "transparent" : corner.bar.surface(corner.fill)
      strokeWidth: -1
      startX: silhouette.l - silhouette.s; startY: 0
      PathLine { x: silhouette.w; y: 0 }
      PathLine { x: silhouette.w; y: silhouette.b + silhouette.s }
      PathLine { x: silhouette.w - silhouette.t; y: silhouette.b + silhouette.s }
      PathArc { x: silhouette.w - silhouette.t - silhouette.s; y: silhouette.b; radiusX: silhouette.s; radiusY: silhouette.s; direction: PathArc.Counterclockwise }
      PathLine { x: silhouette.l + silhouette.s; y: silhouette.b }
      PathArc { x: silhouette.l; y: silhouette.b - silhouette.s; radiusX: silhouette.s; radiusY: silhouette.s }
      PathLine { x: silhouette.l; y: silhouette.t + silhouette.s }
      PathArc { x: silhouette.l - silhouette.s; y: silhouette.t; radiusX: silhouette.s; radiusY: silhouette.s; direction: PathArc.Counterclockwise }
      PathLine { x: silhouette.l - silhouette.s; y: 0 }
    }
  }

  component HeaderButton: Controls.Button {
    id: button
    property url iconSource
    property bool active: false
    width: 32
    height: 28
    padding: 0
    hoverEnabled: true
    opacity: enabled || active ? 1 : 0.45
    contentItem: Item {
      IconImage { id: glyph; anchors.centerIn: parent; implicitSize: 15; source: button.iconSource; visible: false }
      MultiEffect {
        anchors.fill: glyph
        source: glyph
        colorization: 1
        colorizationColor: button.active ? corner.fill : corner.ink
      }
    }
    background: Rectangle {
      radius: 6
      color: button.active ? Commons.Color.accent : button.hovered || button.visualFocus ? corner.hoverTile : corner.tile
    }
  }

  // The drawer's contents, clipped to the growing drawer.
  Item {
    id: pane
    x: corner.drawerLeft
    y: corner.thickness
    width: corner.drawerW
    height: corner.drawerH
    clip: true
    visible: corner.progress > 0.001
    focus: corner.pinned
    Keys.onEscapePressed: corner.dismiss()

    // The arriving notification on its own.
    Item {
      visible: corner.showingArrival
      width: corner.drawerWidth
      height: corner.fullHeight
      Item {
        id: arrivalCard
        x: 16
        y: 8
        width: parent.width - 32
        implicitHeight: arrivalCopy.implicitHeight + 8
        readonly property var row: corner.arrival
        readonly property string iconUrl: row && row.appIcon ? Quickshell.iconPath(String(row.appIcon), true) : ""
        IconImage {
          y: 4
          implicitSize: 28
          source: arrivalCard.iconUrl
          visible: arrivalCard.iconUrl !== ""
        }
        Column {
          id: arrivalCopy
          x: arrivalCard.iconUrl !== "" ? 40 : 0
          y: 4
          width: arrivalCard.width - x
          spacing: 3
          Item {
            width: parent.width
            height: 18
            Text {
              anchors.left: parent.left
              anchors.right: arrivalTime.left
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: arrivalCard.row ? corner.appName(arrivalCard.row) : ""
              color: corner.muted
              font.pixelSize: Math.round(11 * corner.fontScale)
              elide: Text.ElideRight
              textFormat: Text.PlainText
            }
            Text {
              id: arrivalTime
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: arrivalCard.row ? corner.timeOf(arrivalCard.row.ts) : ""
              color: corner.muted
              font.pixelSize: Math.round(11 * corner.fontScale)
              textFormat: Text.PlainText
            }
          }
          Text {
            width: parent.width
            text: arrivalCard.row ? corner.plain(arrivalCard.row.summary) : ""
            color: corner.ink
            font.pixelSize: Math.round(13 * corner.fontScale)
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }
          Text {
            width: parent.width
            visible: text !== ""
            text: arrivalCard.row ? corner.plain(arrivalCard.row.body) : ""
            color: corner.muted
            font.pixelSize: Math.round(12 * corner.fontScale)
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }
        }
      }
    }

    Item {
      visible: !corner.showingArrival
      width: corner.drawerWidth
      height: corner.fullHeight

      Item {
        id: heading
        width: parent.width
        height: corner.headingHeight
        Text {
          anchors.left: parent.left
          anchors.leftMargin: 14
          anchors.right: dndButton.left
          anchors.verticalCenter: parent.verticalCenter
          text: "Notifications"
          color: corner.ink
          font.pixelSize: Math.round(15 * corner.fontScale)
          font.weight: Font.DemiBold
          elide: Text.ElideRight
        }
        HeaderButton {
          id: dndButton
          anchors.right: clearButton.left
          anchors.rightMargin: 6
          anchors.verticalCenter: parent.verticalCenter
          iconSource: Quickshell.iconPath(corner.doNotDisturb
            ? "notifications-disabled-symbolic" : "preferences-system-notifications-symbolic", true)
          active: corner.doNotDisturb
          enabled: !!corner.service
          Accessible.name: "Do Not Disturb"
          onClicked: corner.toggleDnd()
        }
        HeaderButton {
          id: clearButton
          anchors.right: parent.right
          anchors.rightMargin: 20
          anchors.verticalCenter: parent.verticalCenter
          iconSource: Qt.resolvedUrl("icons/list-x.svg")
          enabled: corner.rows.length > 0
          Accessible.name: "Clear all"
          onClicked: corner.clearAll()
        }
      }

      Text {
        visible: corner.rows.length === 0
        x: 16
        y: corner.headingHeight + 12
        text: "No recent notifications"
        color: corner.muted
        font.pixelSize: Math.round(12 * corner.fontScale)
      }

      ListView {
        id: list
        x: 8
        y: corner.headingHeight
        width: parent.width - 16
        height: corner.listHeight
        spacing: 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: corner.rows
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        delegate: Controls.Button {
          id: card
          required property var modelData
          readonly property string key: String(modelData.key)
          readonly property bool expanded: corner.expandedKey === key
          readonly property string iconUrl: modelData.appIcon ? Quickshell.iconPath(String(modelData.appIcon), true) : ""
          width: list.width - 6
          height: copy.implicitHeight + 16
          padding: 0
          hoverEnabled: true
          // An Omarchy action (such as "Process crashed: Click to diagnose")
          // runs on a click, as on Omarchy's toast; others expand.
          readonly property bool actionable: !!corner.hub && corner.hub.actionOf(modelData) !== null
          onClicked: {
            if (actionable && corner.hub.runAction(modelData)) return
            corner.expandedKey = expanded ? "" : key
          }
          background: Rectangle {
            radius: 7
            color: card.expanded ? corner.selected : card.hovered || card.visualFocus ? corner.hoverTile : "transparent"
          }
          contentItem: Item {
            IconImage {
              x: 8; y: 8
              implicitSize: 24
              source: card.iconUrl
              visible: card.iconUrl !== ""
            }
            Column {
              id: copy
              x: card.iconUrl !== "" ? 40 : 8
              y: 8
              width: card.width - x - 8
              spacing: 4
              Item {
                width: parent.width
                height: 24
                Text {
                  anchors.left: parent.left
                  anchors.right: time.left
                  anchors.rightMargin: 8
                  anchors.verticalCenter: parent.verticalCenter
                  text: corner.appName(card.modelData)
                  color: corner.muted
                  font.pixelSize: Math.round(11 * corner.fontScale)
                  elide: Text.ElideRight
                }
                Text {
                  id: time
                  anchors.right: close.left
                  anchors.rightMargin: 4
                  anchors.verticalCenter: parent.verticalCenter
                  text: corner.timeOf(card.modelData.ts)
                  color: corner.muted
                  font.pixelSize: Math.round(11 * corner.fontScale)
                }
                Controls.Button {
                  id: close
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  width: 24; height: 24
                  padding: 0
                  hoverEnabled: true
                  Accessible.name: "Dismiss"
                  onClicked: corner.removeRow(card.key)
                  background: Rectangle { radius: 5; color: close.hovered ? corner.selected : "transparent" }
                  contentItem: Item {
                    Repeater {
                      model: [45, -45]
                      Rectangle {
                        required property int modelData
                        anchors.centerIn: parent
                        width: 8; height: 1
                        rotation: modelData
                        color: close.hovered ? corner.ink : corner.muted
                      }
                    }
                  }
                }
              }
              Text {
                width: parent.width
                text: corner.plain(card.modelData.summary)
                color: corner.ink
                font.pixelSize: Math.round(13 * corner.fontScale)
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
              }
              Text {
                width: parent.width
                visible: text !== ""
                text: corner.plain(card.modelData.body)
                color: card.actionable ? Commons.Color.accent : corner.muted
                font.pixelSize: Math.round(12 * corner.fontScale)
                wrapMode: Text.Wrap
                maximumLineCount: card.expanded ? 12 : 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
              }
            }
          }
        }
      }
    }
  }
}
