import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Carbon v1's extended dock bar: a strip along the bottom edge of the frame,
// the frame's colour, with the Omarchy menu button and the dock in the
// centre and the tray and the date on the right. Every item is Omarchy's own
// widget (or HypeShell's Bar Dock), hosted like the notch's, and their
// panels hang above the strip. The Screen Frame plugin reserves the space
// and rounds the window hole's corners above it ([strip] in hypershell.toml).
//
// It sits on the overlay layer so the frame, mapped later on the top layer,
// can never cover it (the bug that left v1's strip empty).
PanelWindow {
  id: strip

  required property var bar
  required property var host
  property bool hidden: false

  readonly property int thickness: bar.stripThickness
  readonly property color fillColor: Commons.Color.bar.background

  visible: !hidden && thickness > 0
  // In glass mode the notch window paints this band with the rest of the
  // ring, so the strip and the frame are one surface with one blur.
  color: bar.glassRing ? "transparent" : bar.surface(fillColor)
  // The open calendar's outline, for the notch window's glass ring.
  readonly property string calendarPath: stripDate.glassPath
  WlrLayershell.namespace: "hyperoot-strip"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Ignore
  anchors { bottom: true; left: true; right: true }
  implicitHeight: thickness

  component Group: Row {
    id: group
    property var ids: []
    property var overrides: ({})
    // Glyph widgets drawn larger than the bar's 12 px icons (v1's 19 px menu mark).
    property var scales: ({})
    height: strip.thickness
    spacing: Style.space(2)
    Repeater {
      model: group.ids.filter(function(id) { return strip.bar.layoutHas(id) })
      WidgetSlot {
        id: hosted
        required property var modelData
        required property int index
        entry: strip.bar.layoutEntry(modelData)
        section: "strip"
        order: 200 + index
        edge: "bottom"
        overrides: group.overrides[modelData] || ({})
        scale: group.scales[modelData] || 1
        host: strip.host
        registry: strip.bar.barWidgetRegistry
        barShell: strip.bar.shell
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        // The tray opens on a click here, not on hover.
        readonly property StripTrayClick trayClick: StripTrayClick { slot: hosted.modelData === "omarchy.tray" ? hosted : null }
      }
    }
  }

  Group {
    anchors.centerIn: parent
    ids: strip.bar.stripCentreIds
    spacing: 0
    // v1's dock: 24 px icons on a 36 px pitch, grown on hover; dots under
    // open apps, a wider one under the focused app.
    overrides: ({ "hyperoot.dock": { iconSize: 24, slotSize: 36, hoverScale: 1.15, indicators: true, dimIdle: false } })
    scales: ({ "omarchy.menu": 1.5 })
  }
  Row {
    anchors.right: parent.right
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    spacing: 4
    Group {
      anchors.verticalCenter: parent.verticalCenter
      ids: strip.bar.stripRightIds
    }
    StripDate {
      id: stripDate
      anchors.verticalCenter: parent.verticalCenter
      bar: strip.bar
      screen: strip.screen
    }
  }
}
