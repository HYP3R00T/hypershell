import QtQuick

// The `bar.shell` one widget sees. Omarchy gives a replacement bar a
// per-widget facade (summon, hide, toggle, isPluginOpen and updateEntryInline
// for that widget alone, no services) and the bar itself a narrow set of
// first-party service proxies. This object joins the two, so a first-party
// widget hosted here can still reach the services Omarchy lends a bar. It
// widens nothing: both halves are scoped by the host.
QtObject {
  id: api

  property var entry: null
  property var barShell: null

  readonly property var bar: barShell ? barShell.bar : null
  readonly property var barConfig: entry ? entry.barConfig : ({})
  readonly property var appLibrary: null
  readonly property bool sessionLocked: barShell ? barShell.sessionLocked === true : false

  function serviceFor(id) { return null }
  function firstPartyServiceFor(id) {
    return barShell && typeof barShell.firstPartyServiceFor === "function"
      ? barShell.firstPartyServiceFor(String(id || "")) : null
  }
  function pluginShellForBarEntry(ownerId, moduleName) { return null }
  function summon(id, payloadJson) { return entry ? entry.summon(id, payloadJson) : false }
  function hide(id) { return entry ? entry.hide(id) : false }
  function toggle(id, payloadJson) { return entry ? entry.toggle(id, payloadJson) : false }
  function isPluginOpen(id) { return entry ? entry.isPluginOpen(id) : false }
  function updateEntryInline(id, settings) { return entry ? entry.updateEntryInline(id, settings) : false }
  function mutateShellConfig(mutator) { return false }
}
