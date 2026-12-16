import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons

// The `bar` object a hosted widget sees, with the members Omarchy's
// Ui/PluginBarApi.qml documents for third-party bars. Shared state (the open
// panel, click targets, the last card) lives on the screen's `host`, so every
// widget on one screen coordinates through one place.
QtObject {
  id: api

  required property var host
  required property string moduleName
  property var shell: null
  // "left" for a notch rail anchor, "bottom" for the bottom strip, "" for
  // the bar's own edge.
  property string edge: ""

  readonly property color foreground: Commons.Color.bar.text
  readonly property color barForeground: Commons.Color.bar.text
  readonly property color background: Commons.Color.bar.background
  readonly property color urgent: Commons.Color.bar.active
  readonly property string fontFamily: Style.font.family
  readonly property string position: edge !== "" ? edge : (host ? host.position : "top")
  readonly property bool vertical: false
  readonly property bool barHidden: false
  readonly property bool sessionLocked: shell ? shell.sessionLocked === true : false
  readonly property int barSize: host ? host.slotSize : Style.bar.sizeHorizontal
  readonly property bool transparent: false
  readonly property bool foregroundAnimationEnabled: true
  readonly property bool traySectionDragActive: false
  readonly property bool traySectionPopoutOpen: false
  readonly property var activePopout: host ? host.activePopout : null
  readonly property var clickTargets: host ? host.clickTargets : []
  readonly property var layoutConfig: host ? host.layoutConfig : ({})
  readonly property var foreignPopoutMarker: ({ foreign: true })

  // Where panels hang from: KeyboardPanel puts its card Style.gapsOut past
  // barSizeFor() from the bar's edge, and forwards presses inside that strip
  // to the click targets. On the rail the edge is "left" and the strip ends
  // at the rail, so the card sits right of the rail and rail presses switch
  // panels while one is open.
  function barSizeFor(screenName) { return host ? host.stripFor(String(screenName || ""), edge) : barSize }
  function showTooltip(target, text) {}
  function hideTooltip(target) {}
  function registerClickTarget(target) { if (host) host.registerClickTarget(target) }
  function unregisterClickTarget(target) { if (host) host.unregisterClickTarget(target) }
  function requestPopout(owner) { if (host) host.requestPopout(owner) }
  function releasePopout(owner) { if (host) host.releasePopout(owner) }
  function notePopoutCard(card) { if (host) host.notePopoutCard(card, moduleName) }
  function popoutCardFor(owner) { return host ? host.popoutCardFor(owner) : null }
  function switchPanelFrom(owner, direction) { return host ? host.switchPanelFrom(owner, direction) : false }
  function targetBelongsToWindow(target, window) {
    return !!target && !!window && !!target.QsWindow && target.QsWindow.window === window
  }
  function moduleWidgets(id) { return host ? host.moduleWidgets(String(id || "")) : [] }
  function run(command) {
    var text = String(command || "")
    if (text) Quickshell.execDetached(["bash", "-c", text])
  }
}
