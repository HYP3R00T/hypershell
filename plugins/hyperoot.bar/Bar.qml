import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "ThemeConfig.js" as ThemeConfig

// HypeShell's replacement for Omarchy's bar. On a theme that ships a
// hypershell.toml with an enabled [notch] section, the bar is a notch hanging
// from the top edge of the screen frame: compact it shows workspaces, the
// time and a few status glyphs; hovered it adds the playing media; clicked it
// becomes a control centre with every widget from bar.layout in one row and
// that widget's own Omarchy panel hanging inside the notch. On any other
// theme it is a plain full-width bar with the same widgets.
//
// Everything here goes through the documented bar contract: the host injects
// the properties below, widgets come from the widget catalogue, and panels are
// the widgets' own. See docs/omarchy-dependencies.md, "Bar contract".
Item {
  id: root

  // Injected by omarchy-shell (configureBar).
  property string omarchyPath: ""
  property var shell: null
  property var manifest: null
  property var barWidgetRegistry: null
  property var pluginRegistry: null
  property var barConfig: ({})

  // ------------------------------------------------------------ theme opt-in
  SteadyFile {
    id: configFile
    path: Commons.Color.currentThemePath + "/hypershell.toml"
  }
  // The theme palette, for the v1 surface roles Commons.Color does not name
  // (dark_background for tiles, lighter_background for their edges).
  SteadyFile {
    id: colorsFile
    path: Commons.Color.currentThemePath + "/colors.toml"
  }
  Connections {
    target: Commons.Color
    function onBackgroundChanged() { configFile.reread(); colorsFile.reread() }
  }
  // Omarchy rewrites the whole theme folder on `theme set|refresh`, which a
  // file watcher can miss; it bumps theme.generation each time.
  WatchedFile {
    id: generationFile
    path: Commons.Color.stateHome + "/omarchy/current/theme.generation"
    onTextChanged: Qt.callLater(function() { configFile.reread(); colorsFile.reread() })
  }
  readonly property var themeColors: ThemeConfig.parse(colorsFile.text)
  function themeColor(key, fallback) {
    var value = themeColors[key]
    return typeof value === "string" && /^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$/.test(value) ? value : fallback
  }
  readonly property var themeConfig: ThemeConfig.parse(configFile.text)
  readonly property var frameConfig: ThemeConfig.section(themeConfig, "frame")
  readonly property var notchConfig: ThemeConfig.section(themeConfig, "notch")
  readonly property bool notchMode: ThemeConfig.enabled(notchConfig)
  readonly property int frameThickness: ThemeConfig.enabled(frameConfig)
    ? Math.round(ThemeConfig.number(frameConfig, "thickness", 8, 0, 64)) : 0
  // v1's extended dock bar along the bottom edge ([strip] in the theme).
  readonly property var stripConfig: ThemeConfig.section(themeConfig, "strip")
  readonly property int stripThickness: notchMode && ThemeConfig.enabled(stripConfig)
    ? Math.round(ThemeConfig.number(stripConfig, "thickness", 42, 24, 96)) : 0
  // v1's notification corner ([corner] in the theme): new notifications
  // slide out of the frame's top-right corner instead of Omarchy's toasts.
  readonly property bool cornerOn: notchMode && ThemeConfig.enabled(ThemeConfig.section(themeConfig, "corner"))
  readonly property var notify: notifyHub
  // The clipboard corner ([clipboard] in the theme), top-left.
  readonly property bool clipboardOn: notchMode && ThemeConfig.enabled(ThemeConfig.section(themeConfig, "clipboard"))
  // Glass mode: while HypeShell Settings' glass.sh has written "on" to this
  // file, every surface the bar draws takes the alpha on its second line
  // (the same for every HypeShell surface), and Cinder's hyprland.lua blurs
  // behind them. Only the surfaces' own backgrounds go through surface();
  // tiles, text and icons on them stay as they are. With the frame on, the
  // notch window draws the whole ring then (see NotchWindow's paint).
  property bool glassOn: false
  property real glassFileAlpha: 0.7
  // A dragged opacity shows on the bar's own surfaces at once.
  readonly property real glassAlpha: glassPending.opacity !== undefined
    ? Math.max(0.06, glassPending.opacity / 100) : glassFileAlpha
  readonly property bool glassRing: glassOn && frameThickness > 0
  function surface(base) { return glassOn ? Qt.rgba(base.r, base.g, base.b, glassAlpha) : base }
  readonly property string glassScript: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/omarchy/plugins/hyperoot.settings/bin/glass.sh"
  function toggleGlass() {
    glassOn = !glassOn
    Quickshell.execDetached([glassScript, glassOn ? "on" : "off"])
  }
  FileView {
    id: glassFlag
    path: Commons.Color.stateHome + "/hypershell/glass"
    printErrors: false
    watchChanges: true
    blockLoading: false
    onLoaded: {
      glassRetry.stop()
      var t = String(text())
      root.glassOn = t.indexOf("on") === 0
      var m = /alpha=([0-9.]+)/.exec(t)
      root.glassFileAlpha = m ? Math.max(0, Math.min(1, Number(m[1]))) : 0.7
    }
    onLoadFailed: { root.glassOn = false; glassRetry.start() }
    onFileChanged: reload()
  }
  Timer { id: glassRetry; interval: 3000; onTriggered: glassFlag.reload() }

  // The user's two glass levels, opacity and blur, 0-100, from settings.toml's [glass]
  // (glass.sh's defaults when unset). A slider sets the value here at once
  // and writes it through glass.sh once the drag settles.
  SteadyFile {
    id: hypershellSettings
    path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypershell/settings.toml"
  }
  readonly property var glassSettings: ThemeConfig.section(ThemeConfig.parse(hypershellSettings.text), "glass")
  property var glassPending: ({})
  function glassLevel(key) {
    if (glassPending[key] !== undefined) return glassPending[key]
    return Math.round(ThemeConfig.number(glassSettings, key, key === "opacity" ? 70 : 50, 0, 100))
  }
  function setGlassLevel(key, value) {
    var next = Object.assign({}, glassPending)
    next[key] = Math.round(value)
    glassPending = next
    glassWrite.restart()
  }
  Timer {
    id: glassWrite
    interval: 160
    onTriggered: {
      var pending = root.glassPending
      for (var key in pending) Quickshell.execDetached([root.glassScript, "set", key, String(pending[key])])
      glassSettle.restart()
    }
  }
  // Let the file catch up before the slider goes back to reading it.
  Timer { id: glassSettle; interval: 1200; onTriggered: { hypershellSettings.reread(); root.glassPending = ({}) } }

  NotifyHub {
    id: notifyHub
    shell: root.shell
    active: root.ready && root.cornerOn
  }
  readonly property var stripCentreIds: ["omarchy.menu", "hyperoot.dock"]
  readonly property var stripRightIds: ["omarchy.tray"]
  // The strip draws v1's own date button, so the clock widget stays out of
  // the notch rail as well.
  readonly property var stripIds: stripThickness > 0 ? stripCentreIds.concat(stripRightIds, ["omarchy.clock"]) : []
  readonly property var hiddenIds: String(notchConfig && notchConfig.hide ? notchConfig.hide : "")
    .split(",").map(function(s) { return s.trim() }).filter(function(s) { return s !== "" })

  // ------------------------------------------------------------ layout
  readonly property var layout: barConfig && barConfig.layout && typeof barConfig.layout === "object" ? barConfig.layout : ({})
  readonly property var sectionNames: ["left", "centerBegin", "center", "centerEnd", "right"]
  function sectionEntries(name) {
    var list = layout[name]
    return Array.isArray(list) ? list : []
  }
  function entryId(entry) { return entry && typeof entry === "object" ? String(entry.id || "") : String(entry || "") }
  function layoutEntry(id) {
    for (var i = 0; i < sectionNames.length; i++) {
      var list = sectionEntries(sectionNames[i])
      for (var j = 0; j < list.length; j++) if (entryId(list[j]) === id) return list[j]
    }
    return null
  }
  function layoutHas(id) { return layoutEntry(id) !== null }
  readonly property string configuredPosition: {
    var p = barConfig ? String(barConfig.position || "top") : "top"
    return p === "bottom" ? "bottom" : "top"
  }

  // ------------------------------------------------------------ what the host reads
  readonly property string position: notchMode ? "top" : configuredPosition
  // In notch mode the bar owns only the frame's top strip; the notch hangs
  // into the window gap below it.
  readonly property int barSize: notchMode ? Math.max(1, frameThickness) : Style.bar.sizeHorizontal
  readonly property bool barHidden: false
  readonly property string fontFamily: Style.font.family
  readonly property var screenBarSizes: ({})

  // The theme file is read as the bar loads; windows wait one turn so the
  // wrong kind of bar never maps for a frame.
  property bool ready: false
  Component.onCompleted: Qt.callLater(function() { root.ready = true })

  // ------------------------------------------------------------ screens
  property var hosts: []
  function addHost(h) { if (hosts.indexOf(h) === -1) hosts = hosts.concat([h]) }
  function removeHost(h) {
    var i = hosts.indexOf(h)
    if (i === -1) return
    var next = hosts.slice()
    next.splice(i, 1)
    hosts = next
  }
  function focusedHost() {
    var monitor = Hyprland.focusedMonitor
    var name = monitor ? String(monitor.name) : ""
    for (var i = 0; i < hosts.length; i++) if (hosts[i].screenName === name) return hosts[i]
    return hosts.length > 0 ? hosts[0] : null
  }

  function moduleWidgets(id) {
    var out = []
    for (var i = 0; i < hosts.length; i++) {
      var slots = hosts[i].slots
      for (var j = 0; j < slots.length; j++)
        if (slots[j] && slots[j].moduleName === id && slots[j].item) out.push(slots[j].item)
    }
    return out
  }

  // Omarchy calls these for `omarchy-shell shell summon|hide|toggle` and the
  // widget hotkeys before falling back to its own panel loaders.
  function summonBarWidget(pluginId) {
    var host = focusedHost()
    var slot = host ? host.slotFor(String(pluginId || "")) : null
    if (!slot || !slot.hasPanel) return false
    host.showPanel(slot)
    return true
  }
  function hideBarWidget(pluginId) {
    var host = focusedHost()
    var slot = host ? host.slotFor(String(pluginId || "")) : null
    if (!slot || !slot.hasPanel) return false
    host.hidePanel(slot)
    return true
  }
  function isBarWidgetOpen(pluginId) {
    var host = focusedHost()
    var slot = host ? host.slotFor(String(pluginId || "")) : null
    return !!slot && slot.panelOpen
  }
  // Super+Ctrl+1..9: the nth widget with a panel in a section.
  function panelWidgetIdAt(region, index) {
    var host = focusedHost()
    if (!host) return ""
    var ids = sectionEntries(String(region || "")).map(function(e) {
      return e && typeof e === "object" ? String(e.id || "") : String(e || "")
    })
    var withPanels = ids.filter(function(id) {
      var slot = host.slotFor(id)
      return !!slot && slot.hasPanel
    })
    return withPanels[Math.round(Number(index)) - 1] || ""
  }

  Variants {
    model: Quickshell.screens

    Scope {
      id: perScreen
      required property var modelData

      LazyLoader {
        active: root.ready && root.notchMode
        NotchWindow {
          bar: root
          screen: perScreen.modelData
        }
      }
      LazyLoader {
        active: root.ready && !root.notchMode
        PlainWindow {
          bar: root
          screen: perScreen.modelData
        }
      }
    }
  }
}
