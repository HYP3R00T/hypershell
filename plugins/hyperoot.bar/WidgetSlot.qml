import QtQuick

// One bar.layout entry, rendered from the host's widget catalogue. The widget
// draws its own button and owns its own panel; this slot only hands it a bar
// facade, its id and its settings, as Omarchy's bar does.
Item {
  id: slot

  required property var entry
  required property var host
  property var registry: null
  property var barShell: null
  property string section: ""
  property bool rail: false
  // The edge this widget's panel hangs from: "" for the bar's own, "left"
  // beside the notch rail, "bottom" above the bottom strip.
  property string edge: rail ? "left" : ""
  // Settings this host puts over the layout entry's (the strip's date format).
  property var overrides: ({})
  // Position among slots that share an x (the notch's hidden rail anchors).
  property int order: 0

  readonly property string moduleName: entry && typeof entry === "object" ? String(entry.id || "")
    : String(entry || "")
  readonly property var settings: {
    var out = {}
    if (entry && typeof entry === "object")
      for (var key in entry) if (key !== "id") out[key] = entry[key]
    for (var k in overrides) out[k] = overrides[k]
    return out
  }
  readonly property var component: {
    var revision = registry ? registry.revision : 0
    var widgets = registry ? registry.widgets : null
    var record = widgets ? widgets[moduleName] : null
    return record ? record.component : null
  }
  readonly property Item item: loader.item
  // A widget with an Omarchy panel: it can be opened and reports it.
  readonly property bool hasPanel: !!item && typeof item.open === "function" && ("opened" in item)
  readonly property bool panelOpen: hasPanel && item.opened === true

  implicitWidth: item && item.visible ? item.implicitWidth : 0
  implicitHeight: item && item.visible ? item.implicitHeight : 0
  width: implicitWidth
  height: implicitHeight

  // The host builds the per-widget facade on request; asking from inside a
  // binding would re-enter it, so it is fetched once the slot exists.
  property EntryShell entryShell: EntryShell { barShell: slot.barShell }
  function fetchEntryShell() {
    entryShell.entry = barShell && typeof barShell.pluginShellForBarEntry === "function" && moduleName
      ? barShell.pluginShellForBarEntry(moduleName, moduleName) : null
  }
  onModuleNameChanged: Qt.callLater(fetchEntryShell)

  property BarFacade facade: BarFacade {
    host: slot.host
    moduleName: slot.moduleName
    shell: slot.entryShell
    edge: slot.edge
  }

  function inject() {
    var target = loader.item
    if (!target) return
    if ("fixedEdge" in target) target.fixedEdge = "center"
    if ("bar" in target) target.bar = slot.facade
    if ("moduleName" in target) target.moduleName = slot.moduleName
    if ("settings" in target) target.settings = slot.settings
  }

  onSettingsChanged: inject()
  Component.onCompleted: {
    fetchEntryShell()
    if (host) host.addSlot(slot)
  }
  Component.onDestruction: if (host) host.removeSlot(slot)

  Loader {
    id: loader
    sourceComponent: slot.component
    width: slot.width
    height: slot.height
    onLoaded: {
      slot.inject()
      Qt.callLater(slot.inject)
    }
  }
}
