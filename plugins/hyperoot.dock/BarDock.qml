import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "DockModel.js" as DockModel

// Omarchy's dock, drawn inside the bar: pinned apps, then running ones. It
// keeps no list of its own. Pins come from `omarchy dock pinned` and change
// through `omarchy dock pin|unpin`, so the stock dock and this widget always
// agree, whichever one is showing. Windows are grouped into apps by the same
// rules the stock dock uses (DockModel.js).
BarWidget {
  id: root
  moduleName: "hyperoot.dock"

  readonly property bool showAppsButton: root.setting("appsButton", true) !== false
  // Optional look settings, for hosts that draw the dock larger (the notch
  // bar's bottom strip uses Carbon v1's 24 px icons on a 36 px pitch).
  function sizeSetting(key, fallback) {
    var value = Number(root.setting(key, 0))
    return isFinite(value) && value >= 8 && value <= 96 ? Math.round(value) : fallback
  }
  readonly property bool showIndicators: root.setting("indicators", true) !== false
  readonly property bool dimIdle: root.setting("dimIdle", true) !== false
  readonly property real hoverScale: Math.max(1, Math.min(1.5, Number(root.setting("hoverScale", 1)) || 1))

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---- Pins -------------------------------------------------------------

  property var pins: []
  readonly property var installedPins: {
    var revision = DesktopEntries.applications.values.length
    return root.pins.filter(function(id) { return !!DesktopEntries.byId(id) })
  }

  function safeId(id) {
    return /^[A-Za-z0-9][A-Za-z0-9._+-]*$/.test(String(id || ""))
  }

  Process {
    id: pinsProc
    command: ["omarchy-dock", "pinned"]
    stdout: StdioCollector {
      onStreamFinished: {
        var ids = text.split("\n").map(function(line) { return DockModel.normalizeId(line) })
          .filter(function(id, index, all) { return root.safeId(id) && all.indexOf(id) === index })
        if (JSON.stringify(ids) !== JSON.stringify(root.pins)) root.pins = ids
      }
    }
  }

  // shell.json holds the pins; read them again whenever it is written.
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    onFileChanged: pinsProc.running = true
  }

  Component.onCompleted: pinsProc.running = true

  // Moves a pinned app to another place among the pins and saves the order
  // through `omarchy dock pinned`, Omarchy's own list.
  function movePin(key, to) {
    var order = root.installedPins.slice()
    var from = order.indexOf(key)
    if (from < 0) return
    to = Math.max(0, Math.min(order.length - 1, to))
    if (to === from) return
    order.splice(from, 1)
    order.splice(to, 0, key)
    // Keep pins whose app isn't installed, at the end, so nothing is lost.
    var rest = root.pins.filter(function(id) { return order.indexOf(id) < 0 })
    var all = order.concat(rest)
    root.pins = all
    Util.execArgv(["omarchy-dock", "pinned"].concat(all))
  }

  function setPinned(key, pinned) {
    if (!root.safeId(key)) return
    Util.execArgv(["omarchy-dock", pinned ? "pin" : "unpin", key])
  }

  // ---- Windows grouped into apps -----------------------------------------

  readonly property var terminalEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (entry.runInTerminal || String(entry.execString || "").indexOf("--app-id=") >= 0)
        out.push({ id: entry.id, execString: entry.execString, command: entry.command, runInTerminal: entry.runInTerminal })
    }
    return out
  }

  readonly property var webAppEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      if (String(values[i].startupClass || "").indexOf("chrome-") === 0)
        out.push({ id: values[i].id, startupClass: values[i].startupClass })
    }
    return out
  }

  // Entries with an absolute program in Exec, for windows no class claims.
  readonly property var exeEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      if (/(^|\s)["']?\//.test(String(values[i].execString || "")))
        out.push({ id: values[i].id, execString: values[i].execString })
    }
    return out
  }

  // The program each unclaimed window runs, by process id, read from
  // /proc/<pid>/exe when such a window appears.
  property var exeByPid: ({})
  property var pendingPids: []
  Process {
    id: exeProc
    stdout: StdioCollector {
      onStreamFinished: {
        var next = Object.assign({}, root.exeByPid)
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
          var at = lines[i].indexOf(" ")
          if (at > 0) next[lines[i].slice(0, at)] = lines[i].slice(at + 1)
        }
        for (var j = 0; j < root.pendingPids.length; j++)
          if (next[root.pendingPids[j]] === undefined) next[root.pendingPids[j]] = ""
        root.exeByPid = next
      }
    }
  }
  function lookUpExes(pids) {
    var wanted = pids.filter(function(pid) { return /^[0-9]+$/.test(pid) && root.exeByPid[pid] === undefined })
    if (wanted.length === 0 || exeProc.running) return
    root.pendingPids = wanted
    exeProc.command = ["sh", "-c", "for p; do printf '%s %s\\n' \"$p\" \"$(readlink \"/proc/$p/exe\")\"; done", "sh"].concat(wanted)
    exeProc.running = true
  }

  function entryForAppId(appId, pid) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = DockModel.claimingEntryId(appId, root.terminalEntries) || DockModel.webAppEntryId(appId, root.webAppEntries)
      || DockModel.exeEntryId(root.exeByPid[pid], root.exeEntries)
    return id ? DesktopEntries.byId(id) : null
  }

  // Window titles of apps no entry claims, for their name in the dock.
  property var unclaimedTitles: ({})

  readonly property var items: {
    var pinned = root.installedPins
    var windows = []
    var toplevels = Hyprland.toplevels.values
    var unknownPids = []
    var titles = {}
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i].wayland
      if (!toplevel || !toplevel.appId) continue
      var workspace = toplevels[i].workspace
      var minimized = !!workspace && DockModel.isMinimizedWorkspace(workspace.name)
      if (toplevel.parent && !minimized) continue
      var ipc = toplevels[i].lastIpcObject || {}
      var pid = ipc.pid !== undefined ? String(ipc.pid) : ""
      var entry = root.entryForAppId(toplevel.appId, pid)
      if (!entry) {
        if (pid) unknownPids.push(pid)
        if (!titles[toplevel.appId]) titles[toplevel.appId] = String(toplevel.title || "")
      }
      windows.push({
        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
        hidden: !!entry && entry.noDisplay,
        workspaceId: workspace ? workspace.id : -1,
        minimized: minimized,
        address: toplevels[i].address,
        toplevel: toplevel
      })
    }
    Qt.callLater(function() {
      root.lookUpExes(unknownPids)
      if (JSON.stringify(titles) !== JSON.stringify(root.unclaimedTitles)) root.unclaimedTitles = titles
    })
    return DockModel.buildItems(pinned, windows)
  }

  readonly property var itemsByKey: {
    var byKey = {}
    for (var i = 0; i < root.items.length; i++) byKey[root.items[i].key] = root.items[i]
    return byKey
  }

  // Slots follow this model of keys rather than the items list, so a slot
  // survives a window opening or closing instead of being rebuilt under the
  // pointer.
  ListModel { id: slotModel }

  onItemsChanged: {
    var keys = root.items.map(function(item) { return item.key })
    for (var i = 0; i < keys.length; i++) {
      if (i < slotModel.count && slotModel.get(i).key === keys[i]) continue
      var found = -1
      for (var j = i + 1; j < slotModel.count; j++) {
        if (slotModel.get(j).key === keys[i]) { found = j; break }
      }
      if (found >= 0) slotModel.move(found, i, 1)
      else slotModel.insert(i, { key: keys[i] })
    }
    if (slotModel.count > keys.length) slotModel.remove(keys.length, slotModel.count - keys.length)
    root.settleLaunches()
  }

  // ---- Actions ----------------------------------------------------------

  function entryFor(key) {
    return key ? DesktopEntries.byId(key) : null
  }

  function nameFor(key) {
    var entry = root.entryFor(key)
    if (entry && entry.name) return entry.name
    return root.unclaimedTitles[key] || String(key || "")
  }

  function iconFor(key) {
    var entry = root.entryFor(key)
    var candidates = DockModel.iconCandidates(entry ? entry.icon : "", key)
    for (var i = 0; i < candidates.length; i++) {
      var themed = Quickshell.iconPath(candidates[i], true)
      if (themed.length > 0) return themed
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  // An app launched from here pulses until a new window of it shows up, or
  // ten seconds pass.
  property var launches: ({})

  function settleLaunches() {
    var next = {}
    var changed = false
    for (var key in root.launches) {
      var item = root.itemsByKey[key]
      var windows = item ? item.windows.length : 0
      if (windows > root.launches[key].windows || Date.now() - root.launches[key].at > 10000) changed = true
      else next[key] = root.launches[key]
    }
    if (changed) root.launches = next
  }

  Timer {
    interval: 1000
    repeat: true
    running: Object.keys(root.launches).length > 0
    onTriggered: root.settleLaunches()
  }

  // Launched the way Omarchy's app launcher and dock do it.
  function launch(key) {
    var entry = root.entryFor(key)
    if (!entry) return
    var next = Object.assign({}, root.launches)
    var item = root.itemsByKey[key]
    next[key] = { at: Date.now(), windows: item ? item.windows.length : 0 }
    root.launches = next
    if (entry.runInTerminal) {
      var command = (entry.command || []).filter(function(word) { return !/^%[a-zA-Z]$/.test(String(word)) })
      if (command.length > 0) Util.execArgv(["omarchy-launch-tui"].concat(command))
      return
    }
    Util.execArgv(["uwsm-app", "--", "gtk-launch", "--", entry.id + ".desktop"])
  }

  // Brings the app's window forward (cycling on repeat clicks), or launches
  // it when it has none.
  function activate(key) {
    var item = root.itemsByKey[key]
    if (!item || item.windows.length === 0) { root.launch(key); return }
    var monitor = Hyprland.focusedMonitor
    var workspaceId = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    var index = DockModel.pickWindow(item.windows.map(function(window) {
      return { workspaceId: window.workspaceId, minimized: window.minimized, activated: window.toplevel.activated }
    }), workspaceId)
    if (index >= 0) root.bringForward(item.windows[index])
  }

  function bringForward(window) {
    var address = String(window.address || "").trim()
    if (address && address.indexOf("0x") !== 0) address = "0x" + address
    if (!/^0x[0-9a-f]+$/i.test(address)) { window.toplevel.activate(); return }
    var target = "window = \"address:" + address + "\""
    if (window.minimized) {
      var monitor = Hyprland.focusedMonitor
      var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
      if (!(workspace >= 1)) return
      Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspace + "\", " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
  }

  function quit(key) {
    var item = root.itemsByKey[key]
    var windows = item ? item.windows.slice() : []
    for (var i = 0; i < windows.length; i++) windows[i].toplevel.close()
  }

  // The bar's tooltip renders rich text, and app names come from desktop
  // entries anyone can install, so markup in them is shown as written.
  function plain(value) {
    return String(value || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
  }

  // ---- Right-click menu --------------------------------------------------

  property string menuKey: ""
  property Item menuAnchor: null
  readonly property var menuItem: root.menuKey ? (root.itemsByKey[root.menuKey] || null) : null
  readonly property bool menuRunning: !!root.menuItem && root.menuItem.windows.length > 0
  readonly property bool menuPinned: root.menuKey !== "" && root.pins.indexOf(root.menuKey) >= 0

  function close() {
    root.menuKey = ""
  }

  function openMenu(key, anchor) {
    if (root.menuKey === key) { root.close(); return }
    root.menuAnchor = anchor
    root.menuKey = key
  }

  // ---- Layout -----------------------------------------------------------

  readonly property int slotSize: root.vertical ? root.barSize : root.sizeSetting("slotSize", Style.bar.iconSlot)
  readonly property int slotLength: root.vertical ? root.sizeSetting("slotSize", Style.bar.iconSlot) : root.barSize
  readonly property int iconSize: root.sizeSetting("iconSize", Style.bar.iconCanvas)

  implicitWidth: row.implicitWidth
  implicitHeight: row.implicitHeight

  Grid {
    id: row
    anchors.centerIn: parent
    columns: root.vertical ? 1 : slotModel.count + 1
    rows: root.vertical ? slotModel.count + 1 : 1
    spacing: 0

    WidgetButton {
      bar: root.bar
      visible: root.showAppsButton
      text: "\u{F003B}"
      centerFigures: false
      // The grid glyph is drawn at the bar's icon size; grow it with larger icons.
      scale: root.iconSize > Style.bar.iconCanvas ? root.iconSize * 0.66 / Style.bar.iconSize : 1
      fixedWidth: root.slotSize
      fixedHeight: root.slotLength
      tooltipText: strings.t("apps")
      // HypeShell's launcher on its full grid when it is installed, the same
      // one Super+Space and the notch open; Omarchy's app grid otherwise.
      onPressed: function(mouseButton) {
        Util.execArgv(["bash", "-c", "[[ -d ${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/hyperoot.launcher ]] "
          + "&& exec omarchy-shell shell summon hyperoot.launcher '{\"all\":true}'; exec omarchy-shell omarchy.dock apps"])
      }
    }

    Repeater {
      model: slotModel

      WidgetButton {
        id: slot
        required property string key
        required property int index
        readonly property bool pinned: root.installedPins.indexOf(key) >= 0
        // The first open app that isn't pinned gets a thin divider before it.
        readonly property bool firstLoose: !pinned && index > 0 && root.installedPins.indexOf(slotModel.get(index - 1).key) >= 0
        property bool dragging: drag.active
        z: dragging ? 2 : 0

        readonly property var item: root.itemsByKey[key] || null
        readonly property bool running: !!item && item.windows.length > 0
        readonly property bool focused: {
          var windows = item ? item.windows : []
          for (var i = 0; i < windows.length; i++) if (windows[i].toplevel && windows[i].toplevel.activated) return true
          return false
        }
        readonly property bool launching: root.launches[key] !== undefined
        property real pulse: 1

        bar: root.bar
        text: ""
        hasVisualContent: true
        labelVisible: false
        fixedWidth: root.slotSize
        fixedHeight: root.slotLength
        tooltipText: root.plain(root.nameFor(key))
        onPressed: function(mouseButton) {
          if (mouseButton === Qt.RightButton) root.openMenu(slot.key, slot)
          else if (mouseButton === Qt.MiddleButton) root.launch(slot.key)
          else root.activate(slot.key)
        }

        // Pinned icons drag sideways to reorder; the order is saved on release.
        DragHandler {
          id: drag
          target: null
          enabled: slot.pinned && !root.vertical
          xAxis.enabled: true
          yAxis.enabled: false
          dragThreshold: 6
          onActiveChanged: {
            if (active) { root.close(); return }
            var step = Math.round(translation.x / root.slotSize)
            if (step !== 0) root.movePin(slot.key, root.installedPins.indexOf(slot.key) + step)
          }
        }

        Rectangle {
          visible: slot.firstLoose
          width: 1
          height: Math.round(root.iconSize * 0.7)
          x: 0
          anchors.verticalCenter: icon.verticalCenter
          color: root.bar ? root.bar.barForeground : Commons.Color.foreground
          opacity: 0.25
        }

        Rectangle {
          visible: root.hoverScale <= 1
          anchors.centerIn: icon
          width: root.iconSize + Style.space(6)
          height: width
          radius: Math.min(Style.cornerRadius, width / 2)
          color: slot.tooltipHovered || root.menuKey === slot.key
            ? Style.hoverFillFor(root.bar ? root.bar.barForeground : Commons.Color.foreground, Commons.Color.accent)
            : "transparent"
          Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        }

        Image {
          id: icon
          anchors.centerIn: parent
          anchors.verticalCenterOffset: root.vertical ? 0 : -Style.space(1)
          anchors.horizontalCenterOffset: root.vertical ? -Style.space(1) : slot.dragging ? drag.translation.x : 0
          width: root.iconSize
          height: root.iconSize
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          smooth: true
          mipmap: true
          sourceSize.width: Math.round(width * Screen.devicePixelRatio)
          sourceSize.height: Math.round(height * Screen.devicePixelRatio)
          source: root.iconFor(slot.key)
          transformOrigin: root.vertical ? Item.Center : Item.Bottom
          scale: slot.dragging ? root.hoverScale : slot.pressScale * (slot.tooltipHovered ? root.hoverScale : 1)
          Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
          // Pinned apps that aren't open sit back a little.
          opacity: (slot.running || slot.launching || !root.dimIdle ? 1 : 0.55) * slot.pulse
          Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        }

        SequentialAnimation on pulse {
          running: slot.launching && !Style.reduceMotion
          loops: Animation.Infinite
          NumberAnimation { to: 0.5; duration: 450; easing.type: Easing.InOutSine }
          NumberAnimation { to: 1; duration: 450; easing.type: Easing.InOutSine }
          onRunningChanged: if (!running) slot.pulse = 1
        }

        // A dot under an open app, stretched into a bar for the focused one.
        Rectangle {
          visible: slot.running && root.showIndicators
          readonly property int along: slot.focused ? Style.space(8) : Style.space(3)
          width: root.vertical ? Style.space(2) : along
          height: root.vertical ? along : Style.space(2)
          radius: Math.min(width, height) / 2
          x: root.vertical ? icon.x + icon.width + Style.space(2) : (parent.width - width) / 2
          y: root.vertical ? (parent.height - height) / 2 : icon.y + icon.height + Style.space(2)
          color: root.bar ? root.bar.barForeground : Commons.Color.foreground
          opacity: slot.focused ? 1 : 0.5
          Behavior on width { enabled: !root.vertical; NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
          Behavior on height { enabled: root.vertical; NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        }
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root.menuAnchor || root
    bar: root.bar
    owner: root
    open: root.menuKey !== ""
    contentWidth: popup.fittedContentWidth(Math.max(Style.space(160), menuColumn.widest))
    contentHeight: popup.fittedContentHeight(menuColumn.implicitHeight)

    Column {
      id: menuColumn
      width: parent.width
      spacing: 0
      readonly property real widest: Math.max(titleText.implicitWidth, openRow.contentWidth, pinRow.contentWidth, quitRow.contentWidth)

      Text {
        id: titleText
        textFormat: Text.PlainText
        text: root.nameFor(root.menuKey)
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
        leftPadding: Style.spacing.controlPaddingX
        rightPadding: Style.spacing.controlPaddingX
        bottomPadding: Style.space(4)
        elide: Text.ElideRight
        width: parent.width
      }

      PopupMenuRow {
        id: openRow
        visible: !!root.entryFor(root.menuKey)
        text: root.menuRunning ? strings.t("newWindow") : strings.t("open")
        onTriggered: { var key = root.menuKey; root.close(); root.launch(key) }
      }

      PopupMenuRow {
        id: pinRow
        visible: !!root.entryFor(root.menuKey)
        text: root.menuPinned ? strings.t("unpin") : strings.t("pin")
        onTriggered: { var key = root.menuKey; var pinned = root.menuPinned; root.close(); root.setPinned(key, !pinned) }
      }

      PopupMenuRow {
        id: quitRow
        visible: root.menuRunning
        text: strings.t("quit")
        onTriggered: { var key = root.menuKey; root.close(); root.quit(key) }
      }
    }
  }
}
