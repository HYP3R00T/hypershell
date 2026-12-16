import QtQuick
import Quickshell.Io

// Makes Omarchy's tray in the bottom strip open on a click instead of on
// hover. Omarchy's tray widget expands while the pointer is over its chevron
// and opens its Pin/Hide card on a click; it has no setting for that, and
// its files are never patched. So once the strip has created it, this turns
// off the widget's own hover handler and lays a click area over the chevron:
// a left click toggles the drawer and flips the arrow, a right click opens
// the Pin/Hide card as before. If a later Omarchy changes the widget so the
// chevron can't be found, the tray simply keeps Omarchy's hover behaviour.
QtObject {
  id: control

  property var slot: null
  property var tray: slot ? slot.item : null
  property var chevron: null
  property int tries: 0

  readonly property Component clickArea: Component {
    MouseArea {
      required property var tray
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onPressed: function(event) {
        if (event.button === Qt.RightButton) tray.managePopupOpen = !tray.managePopupOpen
        else tray.expanded = !tray.expanded
      }
    }
  }

  // The chevron is the tray's BarIconButton whose glyph is a chevron.
  function findChevron(item) {
    if (!item) return null
    if (("textRotation" in item) && (item.text === "" || item.text === "")) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findChevron(kids[i])
      if (found) return found
    }
    return null
  }

  function attach() {
    if (!tray || !("expanded" in tray)) return
    var found = findChevron(tray)
    if (!found) {
      if (tries++ < 20) retry.restart()
      return
    }
    if (found === chevron) return
    chevron = found
    var data = found.parent ? found.parent.data : []
    for (var i = 0; i < data.length; i++)
      if (String(data[i]).indexOf("HoverHandler") !== -1) data[i].enabled = false
    tray.expanded = false
    found.textRotation = Qt.binding(function() { return control.tray && control.tray.expanded ? 180 : 0 })
    clickArea.createObject(found, { tray: tray })
  }

  // `omarchy-shell hyperoot-tray toggle` does what a click on the arrow does.
  property IpcHandler ipc: IpcHandler {
    target: "hyperoot-tray"
    enabled: control.slot !== null
    function toggle(): string {
      if (!control.tray || !("expanded" in control.tray)) return "no tray"
      control.tray.expanded = !control.tray.expanded
      return control.tray.expanded ? "expanded" : "collapsed"
    }
    function state(): string {
      return JSON.stringify({ attached: control.chevron !== null, expanded: !!control.tray && control.tray.expanded === true })
    }
  }

  property Timer retry: Timer { interval: 250; onTriggered: control.attach() }
  onTrayChanged: { tries = 0; chevron = null; Qt.callLater(attach) }
}
