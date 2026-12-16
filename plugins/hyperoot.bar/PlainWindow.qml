import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// The plain bar for themes without a HypeShell notch: one full-width strip on
// the configured edge (top or bottom) with bar.layout's sections, each widget
// opening its own panel next to it.
PanelWindow {
  id: window

  required property var bar

  readonly property int thickness: Style.bar.sizeHorizontal

  ScreenHost {
    id: screenHost
    root: window.bar
    screenName: window.screen ? String(window.screen.name) : ""
    position: window.bar.configuredPosition
    slotSize: window.thickness
    strip: window.thickness
    layoutConfig: window.bar.layout
    onPanelRequested: function(slot) { slot.item.open() }
    onHideRequested: function(slot) { slot.item.close() }
  }
  Component.onCompleted: bar.addHost(screenHost)
  Component.onDestruction: bar.removeHost(screenHost)

  color: bar.surface(Commons.Color.bar.background)
  WlrLayershell.namespace: "hyperoot-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  anchors {
    left: true
    right: true
    top: screenHost.position === "top"
    bottom: screenHost.position === "bottom"
  }
  implicitHeight: thickness
  exclusiveZone: thickness

  component Section: Row {
    id: sectionRow
    property string name: ""
    height: window.thickness
    Repeater {
      model: window.bar.sectionEntries(sectionRow.name)
      WidgetSlot {
        required property var modelData
        entry: modelData
        host: screenHost
        registry: window.bar.barWidgetRegistry
        barShell: window.bar.shell
        section: sectionRow.name
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
      }
    }
  }

  Section {
    name: "left"
    anchors.left: parent.left
    anchors.leftMargin: Style.space(6)
  }
  Row {
    anchors.centerIn: parent
    Section { name: "centerBegin" }
    Section { name: "center" }
    Section { name: "centerEnd" }
  }
  Section {
    name: "right"
    anchors.right: parent.right
    anchors.rightMargin: Style.space(6)
  }
}
