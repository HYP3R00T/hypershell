pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "NotchModel.js" as NotchModel
import "GlassBridge.js" as GlassBridge
import "ThemeConfig.js" as ThemeConfig

// The bar as a notch, after Carbon v1's top panel. One window per screen
// paints the frame's top strip and the notch hanging from it as one shape.
// Three stages, each growing out of the last:
//
// - compact: workspace marks, the clock, the layout glyph and the battery;
// - hovered: a strip with the playing track and its transport buttons;
// - control centre (click, or a widget hotkey): a vertical tab rail with a
//   page beside it, one of HypeShell's own (NotchHome, NotchAppearance,
//   NotchApps, the power card, NotchSettings) or a widget's Omarchy panel.
//
// The rail works through the bar contract alone. Panel widgets are hosted
// out of sight with a facade whose edge is "left" and whose strip ends at
// the rail, so KeyboardPanel places the card right of the rail, and while
// a panel is open its overlay forwards presses on the rail (inside that
// strip) to the tabs, which are registered click targets. Each hidden
// anchor sits where its card's centre must be for the card's top to land
// level with the rail's. See docs/architecture.md, "How rail panels are placed".
PanelWindow {
  id: window

  required property var bar

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------ settings
  readonly property var notchConfig: bar.notchConfig
  readonly property int thickness: bar.frameThickness
  readonly property int headerHeight: Math.round(ThemeConfig.number(notchConfig, "height", 30, 20, 48))
  readonly property int baseWidth: Math.round(ThemeConfig.number(notchConfig, "width", 210, 120, 600))
  readonly property int controlWidth: Math.round(ThemeConfig.number(notchConfig, "control-width", 576, 320, 1200))
  readonly property int radius: Math.round(ThemeConfig.number(notchConfig, "radius", 8, 0, 24))
  readonly property bool motion: true

  // v1 measures.
  // The hover island: the date, the playing track when there is one, and
  // the quick controls (toggles, volume, brightness; IslandQuick). The
  // Wi-Fi, Bluetooth and power cards open from omarchy-shell hyperoot-island.
  readonly property int islandWidth: 420
  readonly property int islandTopRow: 30
  readonly property int islandMediaRow: 62
  readonly property real islandQuickRow: quickControls.implicitHeight + 12
  readonly property bool islandHasMedia: !!player && trackTitle !== ""
  readonly property bool switcherOpen: islandCard === "palette" || islandCard === "wallpaper"
  readonly property real islandTarget: cardOpen ? (islandCard === "power" ? powerCard.targetHeight
      : switcherOpen ? switcher.targetHeight : radioCard.targetHeight) + 6
    : islandTopRow + (islandHasMedia ? islandMediaRow : 0) + islandQuickRow
  property real islandHeight: islandTarget
  Behavior on islandHeight { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
  // One spacing for the control centre: notch edge to rail, rail to page,
  // page to the right edge, header to body and body to the bottom.
  readonly property int pad: 10
  readonly property int controlsTop: pad
  readonly property int controlsBottom: pad
  readonly property int sideInset: pad
  readonly property int togglesHeight: 0
  readonly property int togglesGap: 0
  readonly property int railWidth: 50
  readonly property int railGap: pad
  readonly property int tabHeight: 32
  readonly property int tabSpacing: 3
  readonly property int headerInset: 18
  // Workspace pills: a dot per workspace, the active one a wider pill.
  readonly property int pillSize: 6
  readonly property int pillActiveWidth: 16
  readonly property int pillGap: 4
  readonly property int markPitch: pillSize + pillGap
  readonly property int reservedMarks: 5
  readonly property int statusHeight: 10

  // ------------------------------------------------------------ palette
  // v1's palette roles, from the theme's own colours: the notch is the frame
  // colour (the bar background), tiles are dark_background with
  // lighter_background edges, the chosen tab is tile tinted by selection.
  readonly property color fillColor: Commons.Color.bar.background
  readonly property color ink: Commons.Color.bar.text
  readonly property color muted: bar.themeColor("light_foreground", Util.alpha(Commons.Color.bar.text, 0.7))
  readonly property color accent: Commons.Color.accent
  // In glass mode the cards and tiles on the notch are glass too, at the
  // surfaces' alpha, over the notch's own glass.
  readonly property color tileBase: bar.themeColor("dark_background", Commons.Color.popups.background)
  readonly property color tile: bar.glassOn ? Util.alpha(tileBase, bar.glassAlpha) : tileBase
  readonly property color track: bar.themeColor("lighter_background", Commons.Color.popups.border)
  readonly property color hoverTileBase: bar.themeColor("background", Commons.Color.background)
  readonly property color hoverTile: bar.glassOn ? Util.alpha(hoverTileBase, Math.min(1, bar.glassAlpha + 0.2)) : hoverTileBase
  readonly property color selectionTint: bar.themeColor("selection", Util.alpha(Commons.Color.bar.text, 0.2))
  readonly property color wash: hoverTile
  readonly property color selection: Qt.tint(tile, Qt.rgba(selectionTint.r, selectionTint.g, selectionTint.b, 0.4))
  readonly property string iconFont: Style.font.family
  function px(n) { return Math.round(n * Style.fontScale) }

  // ------------------------------------------------------------ stages
  property bool hovered: false
  property bool expanded: false
  readonly property bool hoverActive: hovered && !expanded

  // The island's Wi-Fi or Bluetooth list ("wifi", "bluetooth" or "").
  property string islandCard: ""
  readonly property bool cardOpen: islandCard !== "" && !expanded
  function closeCard() { islandCard = ""; hovered = false }
  function confirmCard() {
    if (!cardOpen) return
    if (islandCard === "power") powerCard.confirm()
    else if (switcherOpen) switcher.apply()
  }
  function openSwitcher(kind, step) {
    if (islandCard === kind) { switcher.move(step); return kind }
    if (expanded) collapse()
    islandCard = kind
    switcher.start(step)
    return kind
  }
  function toggleCard(kind) {
    if (expanded) collapse()
    islandCard = islandCard === kind ? "" : kind
    return islandCard === "" ? "closed" : kind
  }
  // omarchy-shell hyperoot-island wifi|bluetooth|close
  IpcHandler {
    target: "hyperoot-island"
    function wifi(): string { return window.toggleCard("wifi") }
    function bluetooth(): string { return window.toggleCard("bluetooth") }
    function power(): string { return window.toggleCard("power") }
    // Super+Ctrl+Up/Down and Super+Ctrl+Alt+Left/Right: "next" or "prev".
    function palette(step: string): string { return window.openSwitcher("palette", step === "prev" ? -1 : 1) }
    function wallpaper(step: string): string { return window.openSwitcher("wallpaper", step === "prev" ? -1 : 1) }
    function close(): string { window.closeCard(); return "closed" }
    // The control centre on one of HypeShell's pages: appearance, power or
    // settings; "home" opens it as a click on the island does, "apps" opens
    // the launcher, "" closes it.
    function page(id: string): string {
      if (id === "") { window.collapse(); return "closed" }
      if (["home", "appearance", "apps", "power", "settings"].indexOf(id) === -1) return "unknown page"
      if (id === "home") window.openControlCentre()
      else window.openPage(id)
      return id
    }
    // For checks: whether the pointer is in and what the island shows.
    function state(): string {
      return JSON.stringify({ hovered: window.hovered, pointer: windowHover.hovered, card: window.islandCard,
        expanded: window.expanded, keyboard: body.Window.active, height: Math.round(window.notchHeight), width: Math.round(window.notchWidth) })
    }
  }

  property real hoverProgress: hoverActive || expanded || cardOpen ? 1 : 0
  Behavior on hoverProgress {
    NumberAnimation { duration: window.hoverActive || window.expanded || window.cardOpen ? 190 : 140; easing.type: Easing.OutCubic }
  }
  property real expandProgress: expanded ? 1 : 0
  Behavior on expandProgress {
    NumberAnimation { duration: window.expanded ? 220 : 150; easing.type: Easing.OutCubic }
  }

  // ------------------------------------------------------------ host
  ScreenHost {
    id: screenHost
    root: window.bar
    screenName: window.screen ? String(window.screen.name) : ""
    position: "top"
    slotSize: window.headerHeight
    // Header widgets (camera, updates) hang their panels under the header.
    strip: Math.max(0, window.thickness + window.headerHeight)
    // The card sits one rail gap right of the rail, as HypeShell's pages do.
    railStrip: Math.max(0, window.railRightTarget + window.railGap - Style.gapsOut)
    bottomStrip: window.bar.stripThickness
    layoutConfig: window.bar.layout
    onPanelRequested: function(slot) { window.openPanel(slot) }
    onHideRequested: function(slot) { window.collapse() }
    onPopoutOpened: function(owner) { window.opening = false }
    onActivePopoutChanged: if (!activePopout) closeCheck.restart()
  }
  Component.onCompleted: { bar.addHost(screenHost); refreshMarks() }
  Component.onDestruction: bar.removeHost(screenHost)

  // The rail panel on show, or the one to show next.
  property string selectedId: ""
  readonly property var openSlot: screenHost.activePopout ? screenHost.slotOf(screenHost.activePopout) : null
  readonly property string chosenId: page !== "" ? "page." + page : openSlot && openSlot.rail ? openSlot.moduleName : selectedId

  // HypeShell's own pages (Appearance, Settings, Power), or "" while one of
  // Omarchy's panels is open beside the rail.
  property string page: ""
  readonly property string shownPage: page
  function openLauncher() {
    collapse()
    Quickshell.execDetached(["omarchy-shell", "shell", "summon", "hyperoot.launcher", "{\"all\":true}"])
  }
  function openPage(id) {
    if (id === "apps") { openLauncher(); return }
    islandCard = ""
    var owner = screenHost.activePopout
    page = id
    expanded = true
    if (owner && "close" in owner) owner.close()
  }
  readonly property bool cardShown: expanded && !!openSlot && openSlot.rail && !!screenHost.lastCard
  property bool opening: false

  function openPanel(slot) {
    if (!slot || !slot.hasPanel) return
    if (!slot.rail) { slot.item.open(); return }
    page = ""
    fitPanel(slot)
    selectedId = slot.moduleName
    opening = true
    openingTimeout.restart()
    var growing = !expanded
    expanded = true
    if (growing) {
      openDelay.slot = slot
      openDelay.restart()
    } else {
      slot.item.open()
    }
  }
  Timer {
    id: openDelay
    property var slot: null
    // Let the notch grow most of the way before the card grows in.
    interval: 110
    onTriggered: if (slot && slot.item && window.expanded) slot.item.open()
  }
  Timer {
    id: openingTimeout
    interval: 600
    onTriggered: window.opening = false
  }

  // A click on the island opens the control centre on the panel last used,
  // else the first tab (AI agents), else Appearance.
  function openControlCentre() {
    var last = selectedId ? screenHost.slotFor(selectedId) : null
    var slot = last && last.rail && last.hasPanel ? last : railEntries.length > 0 ? railEntries[0].slot : null
    if (slot) openPanel(slot)
    else openPage("appearance")
  }
  function openSettings() {
    collapse()
    Quickshell.execDetached(["omarchy-shell", "shell", "summon", "hyperoot.settings", "{}"])
  }
  function collapse() {
    islandCard = ""
    var owner = screenHost.activePopout
    expanded = false
    hovered = false
    if (owner && "close" in owner) owner.close()
  }

  // A panel closed on its own: by Escape, or by a press outside its card.
  // A press inside the notch (the toggles, the rail's empty space) leaves
  // the control centre up without a panel; anything else closes it.
  Timer {
    id: closeCheck
    interval: 120
    onTriggered: {
      if (screenHost.activePopout || !window.expanded || window.opening) return
      cursorProbe.running = true
    }
  }
  Process {
    id: cursorProbe
    command: ["hyprctl", "cursorpos", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        var p = null
        try { p = JSON.parse(text) } catch (e) {}
        if (screenHost.activePopout || !window.expanded) return
        var sx = window.screen ? window.screen.x : 0, sy = window.screen ? window.screen.y : 0
        var x = p ? Number(p.x) - sx : -1, y = p ? Number(p.y) - sy : -1
        var inside = x >= window.notchLeft && x <= window.notchLeft + window.notchWidth
          && y >= window.thickness + window.headerHeight && y <= window.thickness + window.notchHeight
        if (!inside) window.collapse()
      }
    }
  }

  // Outside clicks and Escape close the control centre while no panel holds
  // the keyboard.
  readonly property bool pinnedIdle: expanded && !screenHost.activePopout && !opening
  HyprlandFocusGrab {
    active: (window.pinnedIdle || window.cardOpen) && window.visible
    windows: [window]
    onCleared: Qt.callLater(function() {
      if (window.cardOpen) window.closeCard()
      else if (window.pinnedIdle) window.collapse()
    })
  }

  // v1's notification corner.
  Loader {
    id: cornerLoader
    active: window.bar.cornerOn
    sourceComponent: CornerWindow {
      bar: window.bar
      screen: window.screen
      hidden: window.underFullscreen
    }
  }

  // The clipboard corner: a pill in the frame's top-left corner, the history
  // only after a click.
  Loader {
    id: clipboardLoader
    active: window.bar.clipboardOn
    sourceComponent: ClipboardCorner {
      bar: window.bar
      screen: window.screen
      hidden: window.underFullscreen
    }
  }

  // v1's bottom bar, sharing this screen's host.
  StripWindow {
    id: stripWindow
    bar: window.bar
    host: screenHost
    screen: window.screen
    hidden: window.underFullscreen
  }

  // ------------------------------------------------------------ live state
  SystemClock { id: clock; precision: SystemClock.Minutes }
  readonly property string timeText: Qt.formatTime(clock.date, "HH:mm")

  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var player: {
    var list = players
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].isPlaying) return list[i]
    return list.length > 0 ? list[0] : null
  }
  readonly property string trackTitle: player && player.trackTitle ? String(player.trackTitle) : ""
  readonly property string trackArtist: player && player.trackArtist ? String(player.trackArtist) : ""
  readonly property string artUrl: player && player.trackArtUrl ? String(player.trackArtUrl) : ""

  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: window.sink ? [window.sink] : [] }

  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!battery && battery.isPresent === true && battery.isLaptopBattery === true
  readonly property real chargeLevel: Math.max(0, Math.min(1, battery ? battery.percentage : 0))

  readonly property var monitor: Hyprland.monitorFor(screen)
  // Workspace marks, one per workspace in the order workspace navigation
  // walks them. With Dynamic Workspaces (hyperoot.workspaces) loaded in
  // Hyprland, that is its own logical order (occupied workspaces in the order
  // they were first used, then the one empty workspace Super+Down leads to),
  // read the way its bar widget reads it: o.dynamic_workspace_model() through
  // hyprctl repl. Without it, the monitor's workspaces in ID order.
  readonly property int activeWorkspaceId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
  readonly property var idMarks: {
    var name = monitor ? monitor.name : ""
    var activeId = activeWorkspaceId
    return Hyprland.workspaces.values
      .filter(function(w) { return w.monitor && w.monitor.name === name && w.id > 0 })
      .sort(function(a, b) { return a.id - b.id })
      .map(function(w) { return { key: String(w.id), active: w.id === activeId, occupied: w.toplevels.values.length > 0 } })
  }
  property var dynamicMarks: null
  readonly property var workspaceMarks: dynamicMarks || idMarks || []
  readonly property int markCount: workspaceMarks ? workspaceMarks.length : 0

  Timer {
    id: marksTimer
    interval: 20
    onTriggered: {
      if (!marksQuery.running && window.monitor) {
        marksQuery.monitorName = window.monitor.name
        marksQuery.running = true
      }
    }
  }
  Process {
    id: marksQuery
    property string monitorName: ""
    command: ["hyprctl", "repl", "return o.dynamic_workspace_model(" + JSON.stringify(monitorName) + ")"]
    stdout: StdioCollector { id: marksOutput }
    onExited: function(exitCode) {
      var next = null
      if (exitCode === 0) {
        try {
          var rows = JSON.parse(marksOutput.text)
          if (Array.isArray(rows) && rows.length > 0) next = rows.map(function(row) {
            return { key: String(row.key), active: row.active === true, occupied: row.occupied === true }
          })
        } catch (error) { next = null }
      }
      if (JSON.stringify(next) !== JSON.stringify(window.dynamicMarks)) window.dynamicMarks = next
      if (marksQuery.again) { marksQuery.again = false; marksTimer.restart() }
    }
    property bool again: false
  }
  function refreshMarks() {
    if (marksQuery.running) marksQuery.again = true
    else marksTimer.restart()
  }
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (/^(workspacev2|createworkspacev2|destroyworkspacev2|moveworkspacev2|changeworkspaceid|renameworkspace|openwindow|closewindow|movewindowv2|focusedmon|configreloaded)$/.test(name))
        window.refreshMarks()
    }
  }
  function focusMark(key) {
    var expression = window.dynamicMarks
      ? "o.focus_dynamic_workspace(" + JSON.stringify(window.monitor ? window.monitor.name : "") + ", " + JSON.stringify(key) + ")"
      : "hl.dsp.focus({ workspace = " + JSON.stringify(key) + " })"
    Quickshell.execDetached(["hyprctl", "dispatch", expression])
  }
  readonly property string activeWorkspace: monitor && monitor.activeWorkspace ? String(monitor.activeWorkspace.id) : ""

  // The layout of the active workspace (tiled, scrolling, floating), read
  // with Omarchy's own command, as v1 did.
  property string layoutMode: ""
  function refreshLayout() {
    if (activeWorkspace && !layoutQuery.running) {
      layoutQuery.workspace = activeWorkspace
      layoutQuery.running = true
    }
  }
  onActiveWorkspaceChanged: refreshLayout()
  Timer { interval: 1500; running: window.activeWorkspace !== "" && window.visible; repeat: true; onTriggered: window.refreshLayout() }
  Process {
    id: layoutQuery
    property string workspace: ""
    command: ["omarchy-hyprland-workspace-layout-current", workspace]
    stdout: StdioCollector {
      onStreamFinished: {
        var mode = text.trim()
        if (layoutQuery.workspace === window.activeWorkspace && mode) window.layoutMode = mode
      }
    }
  }

  // Hyprland reports fullscreen only through IPC objects, refreshed on demand.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? event.name : ""
      if (name === "fullscreen" || name === "activewindowv2" || name === "workspacev2" || name === "closewindow")
        Hyprland.refreshToplevels()
    }
  }
  readonly property bool underFullscreen: {
    var workspace = monitor ? monitor.activeWorkspace : null
    var ipc = monitor ? monitor.lastIpcObject : null
    if (!workspace || !ipc) return false
    return NotchModel.fullscreenOn(Hyprland.toplevels.values, workspace.id, workspace.hasFullscreen,
      { x: ipc.x, y: ipc.y, width: screen.width, height: screen.height })
  }

  // ------------------------------------------------------------ window
  visible: !underFullscreen
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "hyperoot-notch"
  WlrLayershell.layer: WlrLayer.Top
  // OnDemand, not Exclusive: Exclusive ends the focus grab below at once,
  // which closes the card. The grab gives the keyboard to the notch.
  // None while only the island shows: with Hyprland's follow_mouse, an
  // OnDemand layer takes the keyboard on hover, and the window under the
  // notch is the focused one anyway, so a click there moves nothing.
  WlrLayershell.keyboardFocus: pinnedIdle || cardOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  anchors { top: true; left: true; right: true }
  implicitHeight: screen ? screen.height : 1080
  exclusionMode: ExclusionMode.Normal
  // The frame strip and the compact notch, less the window gap below it.
  exclusiveZone: thickness + Math.max(0, headerHeight - Style.gapsOut)
  mask: Region { item: body }

  // ------------------------------------------------------------ geometry
  readonly property real workspaceExtra: Math.max(0, markCount - reservedMarks) * 2 * markPitch
  readonly property real rightExtra: Math.max(0, rightStatus.width - 44) * 2
  readonly property real compactWidth: baseWidth + workspaceExtra + rightExtra
  readonly property real hoverWidth: Math.max(compactWidth + 90, islandWidth)
  // As in v1, the control centre has one size whatever tab is open: the
  // width is fixed, and the height follows the rail, never less than five
  // tabs. Each hosted panel's card is set to fill the space beside the rail,
  // and content taller than that scrolls inside it (see fitPanel).
  readonly property real expandedTarget: Math.max(hoverWidth, controlWidth)
  readonly property real expandedWidth: expandedTarget
  readonly property real cardRightGap: pad
  readonly property real cardWidth: expandedTarget - sideInset - railWidth - railGap - cardRightGap

  readonly property real notchWidth: Math.round(compactWidth
    + hoverProgress * (hoverWidth - compactWidth)
    + expandProgress * (expandedWidth - hoverWidth))
  readonly property real notchLeft: Math.round((width - notchWidth) / 2)
  readonly property real railRightTarget: Math.round((width - expandedTarget) / 2) + sideInset + railWidth

  readonly property int minTabs: 5
  readonly property real railBody: Math.max(minTabs * tabHeight + (minTabs - 1) * tabSpacing + 16,
    railColumn.implicitHeight + 16)
  // On a short screen the rail scrolls rather than push the card off it.
  readonly property real maxBody: Math.max(120, (screen ? screen.height : 1080) - cardTop - 2 * Style.gapsOut)
  readonly property real minBody: Math.min(railBody, maxBody)
  readonly property real bodyTarget: minBody
  readonly property real bodyHeight: bodyTarget
  readonly property real controlsHeight: controlsTop + togglesHeight + togglesGap + bodyHeight + controlsBottom
  readonly property real notchHeight: headerHeight
    + (1 - expandProgress) * hoverProgress * islandHeight
    + expandProgress * controlsHeight
  // Where a rail panel's card top lands: under the toggles, beside the rail.
  readonly property real cardTop: thickness + headerHeight + controlsTop + togglesHeight + togglesGap
  readonly property real controlsOpacity: Math.max(0, Math.min(1, (expandProgress - 0.22) / 0.62))

  // The frame's top strip, the notch and its shoulders: one fill. In glass
  // mode the same fill is the whole frame ring instead (sides and bottom
  // strip band too, the frame and strip drawing none), so every band is one
  // see-through surface with one blur: separate surfaces blur what is
  // behind each on its own and meet in a visible edge.
  Shape {
    id: paint
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    readonly property real t: window.thickness
    readonly property real l: window.notchLeft
    readonly property real r: window.notchLeft + window.notchWidth
    readonly property real b: window.thickness + window.notchHeight
    readonly property real s: Math.max(0, Math.min(window.radius, window.notchWidth / 2))
    readonly property real rad: Math.max(0, Math.min(window.radius, window.notchWidth / 2, window.notchHeight / 2))
    readonly property bool ring: window.bar.glassRing
    // The window hole, as the frame cuts it: one thickness in from the sides
    // and top, the strip's height from the bottom, rounded like windows.
    readonly property real hb: height - (window.bar.stripThickness > 0 ? window.bar.stripThickness : t)
    readonly property real hr: Math.max(0, Math.min(Style.cornerRadius, (width - 2 * t) / 2, (hb - t) / 2))
    // The glass ring as SVG path data: the screen, the hole the other way
    // round (counter-clockwise arcs are sweep 0), then each open drawer.
    readonly property string ringPath: {
      if (!ring) return ""
      var w = width, h = height, T = t, R = hr, B = hb
      function a(rad, sweep, x, y) { return " A" + rad + " " + rad + " 0 0 " + sweep + " " + x + " " + y }
      function L(x, y) { return " L" + x + " " + y }
      var out = "M0 0" + L(w, 0) + L(w, h) + L(0, h) + " Z"
      out += " M" + (T + R) + " " + T + a(R, 0, T, T + R) + L(T, B - R) + a(R, 0, T + R, B)
        + L(w - T - R, B) + a(R, 0, w - T, B - R) + L(w - T, T + R) + a(R, 0, w - T - R, T)
        + L(r + s, T) + a(s, 0, r, T + s) + L(r, b - rad) + a(rad, 1, r - rad, b)
        + L(l + rad, b) + a(rad, 1, l, b - rad) + L(l, T + s) + a(s, 0, l - s, T) + " Z"
      var corner = cornerLoader.item ? cornerLoader.item.glassPath : ""
      var clip = clipboardLoader.item ? clipboardLoader.item.glassPath : ""
      var cal = stripWindow.calendarPath
      var extra = ""
      for (var k in glassSink.paths) if (glassSink.paths[k]) extra += " " + glassSink.paths[k]
      return out + (corner ? " " + corner : "") + (clip ? " " + clip : "") + (cal ? " " + cal : "") + extra
    }

    ShapePath {
      fillColor: paint.ring ? "transparent" : window.bar.surface(window.fillColor)
      strokeWidth: -1
      startX: 0; startY: 0
      PathLine { x: paint.width; y: 0 }
      PathLine { x: paint.width; y: paint.t }
      PathLine { x: paint.r + paint.s; y: paint.t }
      PathArc { x: paint.r; y: paint.t + paint.s; radiusX: paint.s; radiusY: paint.s; direction: PathArc.Counterclockwise }
      PathLine { x: paint.r; y: paint.b - paint.rad }
      PathArc { x: paint.r - paint.rad; y: paint.b; radiusX: paint.rad; radiusY: paint.rad }
      PathLine { x: paint.l + paint.rad; y: paint.b }
      PathArc { x: paint.l; y: paint.b - paint.rad; radiusX: paint.rad; radiusY: paint.rad }
      PathLine { x: paint.l; y: paint.t + paint.s }
      PathArc { x: paint.l - paint.s; y: paint.t; radiusX: paint.s; radiusY: paint.s; direction: PathArc.Counterclockwise }
      PathLine { x: 0; y: paint.t }
      PathLine { x: 0; y: 0 }
    }
    // Glass: the screen less the hole, the notch hanging into the hole, and
    // the open drawers (notification corner, clipboard, calendar), which draw
    // no background of their own then. One path filled with the non-zero
    // rule is their union, so where they overlap the ring nothing is painted
    // twice, and one surface means one blur.
  }
  // Outlines other plugins hand to the ring through GlassBridge (the menu).
  QtObject {
    id: glassSink
    property var paths: ({})
    readonly property string screenName: window.screen ? window.screen.name : ""
    readonly property bool ringOn: paint.ring
    function setPath(key, path) {
      if ((paths[key] || "") === path) return
      var next = Object.assign({}, paths); next[key] = path; paths = next
    }
    Component.onCompleted: GlassBridge.register(glassSink)
    Component.onDestruction: GlassBridge.unregister(glassSink)
  }

  // The glass ring is drawn by the geometry renderer, which fills the union
  // of overlapping subpaths with the non-zero rule as one area (the curve
  // renderer left the drawers out), multisampled for smooth corners.
  Shape {
    id: glassPaint
    anchors.fill: parent
    visible: paint.ring
    preferredRendererType: Shape.GeometryRenderer
    layer.enabled: visible
    layer.samples: 4
    ShapePath {
      fillColor: window.bar.surface(window.fillColor)
      fillRule: ShapePath.WindingFill
      strokeWidth: -1
      PathSvg { path: paint.ringPath }
    }
  }

  // The pointer region and hover: the notch below the strip.
  Item {
    id: body
    x: window.notchLeft
    y: window.thickness
    width: Math.max(1, window.notchWidth)
    height: Math.max(1, window.notchHeight)

  }

  // Hover is tracked on the window itself, not on one item: the island's
  // buttons accept hover, and in Qt Quick an item that does blocks hover for
  // the siblings below it, though never for its ancestors. A handler here
  // sees the pointer anywhere in the input region (the notch and the grown
  // island, see mask), so moving onto the island keeps it open. Leaving
  // starts a short grace delay, so a pointer that slips over the edge for a
  // moment does not close it.
  HoverHandler {
    id: windowHover
    onHoveredChanged: {
      if (hovered) { leaveTimer.stop(); window.hovered = true }
      else leaveTimer.restart()
    }
  }
  Timer {
    id: leaveTimer
    interval: 300
    onTriggered: window.hovered = false
  }

  FocusScope {
    id: keys
    anchors.fill: parent
    focus: window.pinnedIdle || window.cardOpen
    Keys.onEscapePressed: {
      if (window.cardOpen && window.islandCard === "power") powerCard.back()
      else if (window.cardOpen) window.closeCard()
      else window.collapse()
    }
    Keys.onReturnPressed: window.confirmCard()
    Keys.onEnterPressed: window.confirmCard()
    Keys.onLeftPressed: if (window.switcherOpen) switcher.move(-1)
    Keys.onRightPressed: if (window.switcherOpen) switcher.move(1)
    Keys.onUpPressed: if (window.switcherOpen) switcher.move(-1)
    Keys.onDownPressed: if (window.switcherOpen) switcher.move(1)
  }

  // ------------------------------------------------------------ components
  component Label: Text {
    textFormat: Text.PlainText
    color: window.ink
    font.family: window.iconFont
    font.pixelSize: window.px(11)
    elide: Text.ElideRight
    maximumLineCount: 1
  }

  component SmallButton: Item {
    id: smallButton
    property string glyph: ""
    property color glyphColor: window.ink
    signal clicked()
    width: 20
    height: 20
    Rectangle {
      anchors.fill: parent
      radius: 4
      color: smallArea.containsMouse ? window.wash : "transparent"
    }
    Label {
      anchors.centerIn: parent
      text: smallButton.glyph
      color: smallButton.glyphColor
      font.pixelSize: window.px(12)
    }
    MouseArea {
      id: smallArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: smallButton.clicked()
    }
  }

  // ------------------------------------------------------------ clock
  // When a digit changes, the old one rolls up and out and the new one rolls
  // up from below; digits that stay the same stay still.
  component RollingClock: Row {
    id: clockRow
    property string text: ""
    spacing: 0
    Repeater {
      model: clockRow.text.length
      Item {
        id: digit
        required property int index
        readonly property string ch: clockRow.text.charAt(index)
        property string shown: ch
        property string previous: ""
        property real roll: 1
        width: /[0-9]/.test(ch) ? digitMetrics.advanceWidth : colonMetrics.advanceWidth
        height: digitMetrics.height
        clip: true
        onChChanged: {
          if (ch === shown) return
          previous = shown
          shown = ch
          roll = 0
          rolling.restart()
        }
        NumberAnimation on roll {
          id: rolling
          running: false
          from: 0
          to: 1
          duration: Style.duration(320)
          easing.type: Easing.OutCubic
        }
        Label {
          y: -digit.roll * digit.height
          visible: digit.roll < 1
          text: digit.previous
          opacity: 1 - digit.roll
          font: digitMetrics.font
        }
        Label {
          y: (1 - digit.roll) * digit.height
          text: digit.shown
          font: digitMetrics.font
        }
      }
    }
    TextMetrics {
      id: digitMetrics
      text: "0"
      font.family: window.iconFont
      font.pixelSize: window.px(12)
      font.weight: Font.DemiBold
    }
    TextMetrics {
      id: colonMetrics
      text: ":"
      font: digitMetrics.font
    }
  }

  // ------------------------------------------------------------ signal
  // Four bars: Wi-Fi strength from NetworkManager, all four on a cable,
  // all dim when offline.
  readonly property var netDevices: Networking.devices ? Networking.devices.values : []
  readonly property var wiredDevice: netDevices.find(function(d) { return d && d.type === DeviceType.Wired && d.connected }) || null
  readonly property var wifiDevice: netDevices.find(function(d) { return d && d.type === DeviceType.Wifi && d.connected })
    || netDevices.find(function(d) { return d && d.type === DeviceType.Wifi }) || null
  readonly property var wifiNetwork: wifiDevice && wifiDevice.networks
    ? (wifiDevice.networks.values.find(function(n) { return n && n.connected }) || null) : null
  readonly property int signalBars: wiredDevice ? 4
    : wifiNetwork ? Math.max(1, Math.min(4, Math.ceil(wifiNetwork.signalStrength * 4)))
    : wifiDevice && wifiDevice.connected ? 3 : 0
  component SignalGlyph: Row {
    spacing: 1.5
    Repeater {
      model: 4
      Rectangle {
        required property int index
        anchors.bottom: parent.bottom
        width: 2.5
        height: Math.round((index + 1) / 4 * parent.height)
        radius: 1
        color: index < window.signalBars ? window.ink : Util.alpha(window.ink, 0.28)
      }
    }
  }

  // ------------------------------------------------------------ header
  // A click target too, so a press on it closes the control centre even
  // while a panel's overlay is up.
  Item {
    id: header
    x: window.notchLeft
    y: window.thickness
    width: window.notchWidth
    height: window.headerHeight
    readonly property bool interactive: true

    function triggerPress(button) {
      if (window.expanded) window.collapse()
      else window.openControlCentre()
    }
    Component.onCompleted: screenHost.registerClickTarget(header)
    Component.onDestruction: screenHost.unregisterClickTarget(header)

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: header.triggerPress(Qt.LeftButton)
      onWheel: function(event) {
        if (!window.sink || !window.sink.audio) return
        var step = event.angleDelta.y > 0 ? 0.05 : -0.05
        window.sink.audio.volume = Math.max(0, Math.min(1, window.sink.audio.volume + step))
      }
    }

    // Workspace pills, one per workspace in navigation order (see workspaceMarks):
    // the active one a wider pill in the accent that its neighbours slide
    // aside for, the rest dots, brighter where windows are open. The
    // Repeater's model is a count, so a switch only changes properties and
    // never rebuilds the row; a new pill grows in from nothing. A click goes
    // to that workspace.
    Row {
      id: marks
      anchors.left: parent.left
      anchors.leftMargin: window.headerInset
      anchors.verticalCenter: parent.verticalCenter
      height: window.pillSize
      spacing: window.pillGap
      Repeater {
        model: window.markCount
        Rectangle {
          id: pill
          required property int index
          readonly property var mark: window.workspaceMarks[index] || ({ key: "", active: false, occupied: false })
          property bool born: false
          Component.onCompleted: born = true
          anchors.verticalCenter: parent.verticalCenter
          width: !born ? 0 : mark.active ? window.pillActiveWidth : window.pillSize
          height: window.pillSize
          radius: height / 2
          color: mark.active ? window.accent
            : Qt.tint(window.fillColor, Util.alpha(window.ink, pillArea.containsMouse ? 0.7 : mark.occupied ? 0.5 : 0.24))
          Behavior on width { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
          Behavior on color { ColorAnimation { duration: 140 } }
          MouseArea {
            id: pillArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (pill.mark.key) window.focusMark(pill.mark.key)
          }
        }
      }
    }

    RollingClock {
      id: clockLabel
      anchors.centerIn: parent
      text: window.timeText
    }

    Row {
      id: rightStatus
      x: Math.round(parent.width - width - window.headerInset)
      anchors.verticalCenter: parent.verticalCenter
      spacing: 8

      // Omarchy's own camera, update and keyboard-layout widgets; each shows
      // itself only when it has something to say.
      Repeater {
        model: window.headerIds.filter(function(id) { return window.layoutHas(id) })
        WidgetSlot {
          required property var modelData
          required property int index
          entry: window.layoutEntry(modelData)
          section: "right"
          order: 100 + index
          host: screenHost
          registry: window.bar.barWidgetRegistry
          barShell: window.bar.shell
          anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        }
      }

      LayoutGlyph {
        anchors.verticalCenter: parent.verticalCenter
        visible: window.layoutMode !== ""
        mode: window.layoutMode
        height: window.statusHeight
      }

      SignalGlyph {
        anchors.verticalCenter: parent.verticalCenter
        height: window.statusHeight
      }

      Item {
        width: 17
        height: window.statusHeight
        visible: window.hasBattery
        anchors.verticalCenter: parent.verticalCenter
        Rectangle { width: 16; height: parent.height; color: "transparent"; border.color: window.ink; radius: 2 }
        Rectangle { x: 2; y: 2; width: 12 * window.chargeLevel; height: parent.height - 4; radius: 1; color: window.ink }
        Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 3; color: window.ink }
      }
    }
  }

  // ------------------------------------------------------------ hover island
  readonly property var btAdapter: Bluetooth.defaultAdapter
  readonly property bool wifiOn: Networking.wifiEnabled === true
  readonly property bool btOn: !!btAdapter && btAdapter.enabled === true
  readonly property var hub: bar.notify && bar.notify.held ? bar.notify : null
  readonly property bool dndOn: hub ? hub.doNotDisturb : !!notifyService && notifyService.doNotDisturb === true
  function toggleDnd() {
    if (hub) hub.toggleDnd()
    else if (notifyService) notifyService.setDoNotDisturb(!notifyService.doNotDisturb)
  }
  SystemClock { id: islandClock; precision: SystemClock.Seconds; enabled: window.hoverProgress > 0 }

  function openTab(id) {
    var slot = screenHost.slotFor(id)
    if (slot && slot.hasPanel && slot.rail) openPanel(slot)
    else openControlCentre()
  }

  // MPRIS does not push the position; ask for it while the island shows.
  Timer {
    interval: 1000
    repeat: true
    running: window.hoverProgress > 0 && window.islandHasMedia && !!window.player && window.player.isPlaying
    onTriggered: if (window.player) window.player.positionChanged()
  }
  function mmss(seconds) {
    var t = Math.max(0, Math.floor(seconds || 0))
    var m = Math.floor(t / 60), sec = t % 60
    return m + ":" + (sec < 10 ? "0" : "") + sec
  }

  Item {
    id: island
    x: window.notchLeft
    y: window.thickness + window.headerHeight
    width: window.notchWidth
    height: (1 - window.expandProgress) * window.hoverProgress * window.islandHeight
    clip: true
    opacity: (1 - window.expandProgress) * Math.max(0, Math.min(1, (window.hoverProgress - 0.15) / 0.65))
    visible: opacity > 0

    // A click anywhere on the island that no button takes opens the control centre.
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: window.openControlCentre()
    }

    IslandRadioCard {
      id: radioCard
      notch: window
      kind: window.islandCard === "bluetooth" ? "bluetooth" : "wifi"
      open: window.cardOpen && (window.islandCard === "wifi" || window.islandCard === "bluetooth")
      visible: open
      width: window.islandWidth - 2 * window.headerInset
      height: targetHeight
      anchors.horizontalCenter: parent.horizontalCenter
      onCloseRequested: window.closeCard()
      onMoreRequested: window.openTab(kind === "wifi" ? "omarchy.network" : "omarchy.bluetooth")
    }

    IslandSwitcher {
      id: switcher
      notch: window
      kind: window.islandCard === "wallpaper" ? "wallpaper" : "palette"
      open: window.cardOpen && window.switcherOpen
      visible: open
      width: window.islandWidth - 2 * window.headerInset
      height: targetHeight
      anchors.horizontalCenter: parent.horizontalCenter
      onCloseRequested: window.closeCard()
    }

    IslandPowerCard {
      id: powerCard
      notch: window
      open: window.cardOpen && window.islandCard === "power"
      visible: open
      width: window.islandWidth - 2 * window.headerInset
      height: targetHeight
      anchors.horizontalCenter: parent.horizontalCenter
      onCloseRequested: window.closeCard()
    }

    Item {
      id: islandBody
      visible: !window.cardOpen
      width: window.islandWidth - 2 * window.headerInset
      height: window.islandTarget
      anchors.horizontalCenter: parent.horizontalCenter

      // The date; the time is already in the notch's header.
      Item {
        id: topRow
        width: parent.width
        height: window.islandTopRow
        Label {
          anchors.centerIn: parent
          text: islandClock.date.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), "dddd, d MMMM")
          color: window.muted
          font.pixelSize: window.px(11)
        }
      }

      // The playing track: cover, title and artist, progress, controls.
      Item {
        id: mediaRow
        y: window.islandTopRow
        width: parent.width
        height: window.islandMediaRow
        visible: window.islandHasMedia
        Rectangle {
          id: cover
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: 46
          height: 46
          radius: 8
          clip: true
          color: window.tile
          Label {
            anchors.centerIn: parent
            visible: coverImage.status !== Image.Ready
            text: "󰎈"
            color: window.muted
            font.pixelSize: window.px(16)
          }
          Image {
            id: coverImage
            anchors.fill: parent
            source: window.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 92
            sourceSize.height: 92
          }
        }
        Column {
          anchors.left: cover.right
          anchors.leftMargin: 10
          anchors.right: mediaButtons.left
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          spacing: 3
          Label {
            width: parent.width
            text: window.trackTitle
            font.pixelSize: window.px(12)
            font.weight: Font.DemiBold
          }
          Label {
            width: parent.width
            visible: text !== ""
            text: window.trackArtist
            color: window.muted
            font.pixelSize: window.px(10)
          }
          Item {
            width: parent.width
            height: 12
            visible: !!window.player && window.player.lengthSupported && window.player.length > 0
            readonly property real fraction: window.player && window.player.length > 0
              ? Math.max(0, Math.min(1, window.player.position / window.player.length)) : 0
            Label {
              id: playedLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: window.mmss(window.player ? window.player.position : 0)
              color: window.muted
              font.pixelSize: window.px(9)
            }
            Rectangle {
              id: track
              anchors.left: playedLabel.right
              anchors.leftMargin: 6
              anchors.right: lengthLabel.left
              anchors.rightMargin: 6
              anchors.verticalCenter: parent.verticalCenter
              height: 3
              radius: 1.5
              color: Util.alpha(window.ink, 0.18)
              Rectangle {
                width: parent.width * parent.parent.fraction
                height: parent.height
                radius: parent.radius
                color: window.accent
              }
            }
            Label {
              id: lengthLabel
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: window.mmss(window.player ? window.player.length : 0)
              color: window.muted
              font.pixelSize: window.px(9)
            }
          }
        }
        Row {
          id: mediaButtons
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 4
          SmallButton {
            glyph: "󰒮"
            onClicked: if (window.player && window.player.canGoPrevious) window.player.previous()
          }
          SmallButton {
            glyph: window.player && window.player.isPlaying ? "󰏤" : "󰐊"
            glyphColor: window.accent
            onClicked: if (window.player) window.player.togglePlaying()
          }
          SmallButton {
            glyph: "󰒭"
            onClicked: if (window.player && window.player.canGoNext) window.player.next()
          }
        }
      }

      // Toggles, volume and brightness. A click on the island outside them
      // opens the control centre.
      IslandQuick {
        id: quickControls
        y: window.islandTopRow + (window.islandHasMedia ? window.islandMediaRow : 0) + 2
        width: parent.width
        notch: window
        shown: window.hoverProgress > 0 && !window.cardOpen
      }
    }
  }

  // ------------------------------------------------------------ control centre
  Item {
    id: controls
    x: window.notchLeft + window.sideInset
    y: window.thickness + window.headerHeight + window.controlsTop
    width: Math.max(0, window.notchWidth - 2 * window.sideInset)
    height: Math.max(0, window.notchHeight - window.headerHeight - window.controlsTop - window.controlsBottom)
    clip: true
    opacity: window.controlsOpacity
    visible: opacity > 0
    enabled: window.expanded

    // The tab rail.
    Rectangle {
      id: railTile
      y: window.togglesHeight + window.togglesGap
      width: window.railWidth
      height: window.bodyHeight
      radius: 10
      color: window.tile

      clip: true

      Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: railColumn.implicitHeight + 16
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: railColumn
          anchors.horizontalCenter: parent.horizontalCenter
          y: 8
          spacing: window.tabSpacing
          Repeater {
            model: window.railEntries
            RailTab {
              required property var modelData
              entry: modelData
            }
          }
          Repeater {
            model: window.pageTabs
            RailTab {
              required property var modelData
              entry: modelData
            }
          }
        }
      }
    }

    // HypeShell's own pages, beside the rail.
    Item {
      id: pageArea
      x: railTile.width + window.railGap
      y: railTile.y
      width: parent.width - x
      height: window.bodyHeight
      NotchAppearance { anchors.fill: parent; notch: window; shown: window.expanded && window.shownPage === "appearance"; visible: shown }
      NotchSettings { anchors.fill: parent; notch: window; shown: window.expanded && window.shownPage === "settings"; visible: shown }
      Rectangle {
        visible: window.shownPage === "power"
        width: parent.width
        height: powerPage.targetHeight
        radius: 10
        color: window.tile
        IslandPowerCard {
          id: powerPage
          notch: window
          open: window.expanded && window.shownPage === "power"
          width: parent.width - 24
          height: targetHeight
          anchors.horizontalCenter: parent.horizontalCenter
          onCloseRequested: window.collapse()
        }
      }
    }
  }
  readonly property bool screenHost_activeRail: !!openSlot && openSlot.rail

  readonly property var pageTabs: [
    // HypeShell's own pages, at the foot of the rail under Omarchy's panels.
    { id: "page.appearance", label: "Appearance", icon: "", glyph: "󰏘", run: function() { window.openPage("appearance") } },
    { id: "page.settings", label: "Settings", icon: "", glyph: "󰒓", run: function() { window.openPage("settings") } },
    { id: "page.power", label: "Session", icon: "", glyph: "󰐥", run: function() { window.openPage("power") } }
  ]

  component RailTab: Item {
    id: tab
    property var entry: null
    readonly property bool chosen: !!entry && window.chosenId === entry.id
    readonly property bool interactive: true
    width: 38
    height: window.tabHeight
    Accessible.role: Accessible.Button
    Accessible.name: entry ? entry.label : ""

    function triggerPress(button) {
      if (entry && entry.run) entry.run()
      else if (entry && entry.slot) window.openPanel(entry.slot)
    }
    Component.onCompleted: screenHost.registerClickTarget(tab)
    Component.onDestruction: screenHost.unregisterClickTarget(tab)

    Rectangle {
      anchors.fill: parent
      radius: 6
      color: tab.chosen ? window.selection : (tabArea.containsMouse ? window.wash : "transparent")
    }
    Image {
      id: tabIcon
      visible: !!tab.entry && tab.entry.icon !== ""
      anchors.centerIn: parent
      width: 16
      height: 16
      sourceSize: Qt.size(32, 32)
      source: tab.entry && tab.entry.icon ? Qt.resolvedUrl("icons/" + tab.entry.icon + ".svg") : ""
      layer.enabled: true
      layer.effect: MultiEffect {
        autoPaddingEnabled: false
        colorization: 1
        colorizationColor: tab.chosen ? window.accent : window.muted
      }
    }
    Label {
      visible: !!tab.entry && tab.entry.icon === ""
      anchors.centerIn: parent
      text: tab.entry ? tab.entry.glyph : ""
      font.pixelSize: window.px(15)
      color: tab.chosen ? window.accent : window.muted
    }
    MouseArea {
      id: tabArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: tab.triggerPress(Qt.LeftButton)
    }
  }

  // ------------------------------------------------------------ quick toggles
  // v1's row of five indicator tiles, drawn here from the same sources
  // Omarchy's Indicators widget reads: the first-party services the bar is
  // lent, and Omarchy's own commands.
  readonly property var shellApi: bar.shell
  function service(id) {
    return shellApi && typeof shellApi.firstPartyServiceFor === "function" ? shellApi.firstPartyServiceFor(id) : null
  }
  readonly property var idleService: service("omarchy.idle")
  readonly property var nightService: service("omarchy.nightlight")
  readonly property var notifyService: service("omarchy.notifications")

  property bool recording: false
  property int reminders: 0
  onExpandedChanged: if (expanded) { recordProbe.running = true; reminderProbe.running = true }
  Process {
    id: recordProbe
    command: ["omarchy-capture-screenrecording", "--status"]
    onExited: function(code) { window.recording = code === 0 }
  }
  Process {
    id: reminderProbe
    command: ["omarchy-reminder", "show", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { window.reminders = Number(JSON.parse(text).count || 0) } catch (e) { window.reminders = 0 }
      }
    }
  }

  // ------------------------------------------------------------ widgets
  // v1 draws the workspaces, clock and status itself; the header hosts these
  // three of Omarchy's widgets; the rest go out of sight as rail anchors.
  readonly property var headerIds: ["omarchy.camera", "omarchy.system-update", "omarchy.keyboard-layout"]
  readonly property var nativeIds: ["omarchy.workspaces", "hyperoot.workspaces", "omarchy.indicators"]
  readonly property var knownTabs: ({
    "omarchy.agents": { label: "Agents", icon: "bot", glyph: "" },
    "omarchy.audio": { label: "Audio", icon: "audio-lines", glyph: "" },
    "omarchy.monitor": { label: "Display", icon: "monitor", glyph: "" },
    "omarchy.network": { label: "Network", icon: "ethernet-port", glyph: "" },
    "omarchy.bluetooth": { label: "Bluetooth", icon: "", glyph: "󰂯" },
    "omarchy.power": { label: "Power", icon: "battery-medium", glyph: "" },
    "omarchy.weather": { label: "Weather", icon: "cloud-sun", glyph: "" },
    "omarchy.elsewhen": { label: "World Clock", icon: "", glyph: "󰥔" },
    "omarchy.mv7plus": { label: "MV7+ Mic", icon: "", glyph: "󰍬" },
    "omarchy.clock": { label: "Calendar", icon: "", glyph: "󰃭" }
  })
  readonly property var tabOrder: ["omarchy.agents", "omarchy.audio", "omarchy.monitor", "omarchy.network",
    "omarchy.bluetooth", "omarchy.power", "omarchy.weather", "omarchy.elsewhen", "omarchy.mv7plus"]

  function entryId(entry) { return bar.entryId(entry) }
  function layoutEntry(id) { return bar.layoutEntry(id) }
  function layoutHas(id) { return bar.layoutHas(id) }

  readonly property var anchorEntries: {
    var out = []
    var names = bar.sectionNames
    for (var i = 0; i < names.length; i++) {
      var list = bar.sectionEntries(names[i])
      for (var j = 0; j < list.length; j++) {
        var id = entryId(list[j])
        if (!id || bar.hiddenIds.indexOf(id) !== -1 || headerIds.indexOf(id) !== -1 || nativeIds.indexOf(id) !== -1
            || bar.stripIds.indexOf(id) !== -1) continue
        out.push({ entry: list[j], section: names[i], id: id })
      }
    }
    return out
  }

  // Tabs: v1's sections first, in v1's order, then any other panel widget.
  property int slotsRevision: 0
  readonly property var railEntries: {
    var _ = slotsRevision + screenHost.slots.length
    var out = []
    var seen = {}
    function add(id) {
      if (seen[id]) return
      var slot = screenHost.slotFor(id)
      if (!slot || !slot.rail || !slot.hasPanel) return
      // A widget that hides itself (the Shure MV7+ panel with no MV7+
      // plugged in) gets no tab, as it gets no place on Omarchy's bar.
      if (slot.item && slot.item.visible === false) return
      seen[id] = true
      var known = knownTabs[id] || { label: id.replace(/^[^.]*\./, ""), icon: "", glyph: "󰏗" }
      out.push({ id: id, label: known.label, icon: known.icon, glyph: known.glyph, slot: slot })
    }
    for (var i = 0; i < tabOrder.length; i++) add(tabOrder[i])
    for (var j = 0; j < anchorEntries.length; j++) add(anchorEntries[j].id)
    return out
  }

  Item {
    id: anchors_
    x: -4000
    y: 0
    width: 1
    height: 1
    opacity: 0

    Repeater {
      model: window.anchorEntries
      WidgetSlot {
        id: anchorSlot
        required property var modelData
        required property int index
        entry: modelData.entry
        section: modelData.section
        order: index
        rail: true
        host: screenHost
        registry: window.bar.barWidgetRegistry
        barShell: window.bar.shell
        // KeyboardPanel centres a "left" card on its anchor; put the anchor
        // half a card below where the card's top belongs.
        y: Math.round(window.cardTop + window.bodyTarget / 2 - height / 2)
        onHasPanelChanged: window.slotsRevision++
      }
    }
  }

  // ------------------------------------------------------------ fixed cards
  // A rail widget's panel is Omarchy's KeyboardPanel, which sizes its card
  // from contentWidth and contentHeight. These rail instances live only in
  // the notch, so their sizes are bound here to the space beside the rail.
  // A panel whose content scrolls itself (audio, display, world clock,
  // agents) gets that space as is; for the rest, the content's loader is
  // moved into a Flickable inside the card, so taller content scrolls
  // instead of spilling. Omarchy's own panels elsewhere are untouched.
  function keyboardPanelOf(item, depth, seen) {
    if (!item || depth > 12 || seen.indexOf(item) !== -1) return null
    seen.push(item)
    if (item.content !== undefined && item.contentWidth !== undefined && item.loadedContent !== undefined
        && typeof item.ensureContent === "function") return item
    if (item.item) {
      var loaded = keyboardPanelOf(item.item, depth + 1, seen)
      if (loaded) return loaded
    }
    var list = item.data || item.children || []
    for (var i = 0; i < list.length; i++) {
      var found = keyboardPanelOf(list[i], depth + 1, seen)
      if (found) return found
    }
    return null
  }
  // KeyboardPanel's card (its BorderSurface, id card) paints
  // Commons.Color.popups.background; in glass mode these notch-only
  // instances paint it at the glass alpha, and glass.lua blurs behind the
  // omarchy-keyboard-panel layer.
  function cardOf(item, depth) {
    if (!item || depth > 4) return null
    var list = item.data || item.children || []
    for (var i = 0; i < list.length; i++) {
      var c = list[i]
      if (c && c.borderSpec !== undefined && c.radius !== undefined && c.color !== undefined && c.padding !== undefined)
        return c
      var found = cardOf(c, depth + 1)
      if (found) return found
    }
    return null
  }
  function glassCard(kp) {
    var card = cardOf(kp, 0)
    if (!card || card.hypershellGlass) return
    card.color = Qt.binding(function() {
      var base = Commons.Color.popups.background
      return window.bar.glassOn ? Qt.rgba(base.r, base.g, base.b, window.bar.glassAlpha) : base
    })
  }
  function scrollsItself(item, depth) {
    if (!item || depth > 8) return false
    if (depth > 0 && item.contentY !== undefined && item.flickableDirection !== undefined) return true
    var list = item.children || []
    for (var i = 0; i < list.length; i++) if (scrollsItself(list[i], depth + 1)) return true
    return false
  }
  property var scrolledLoaders: []
  function fitPanel(slot) {
    var kp = keyboardPanelOf(slot.item, 0, [])
    if (!kp) return
    glassCard(kp)
    kp.contentWidth = Qt.binding(function() { return Math.round(window.cardWidth) })
    kp.contentHeight = Qt.binding(function() { return Math.round(window.bodyTarget) })
    var content = kp.ensureContent()
    if (!content) {
      contentWait.panel = kp
      contentWait.tries = 0
      contentWait.restart()
      return
    }
    wrapContent(content)
  }
  function wrapContent(content) {
    var loader = content.parent
    if (!loader || scrolledLoaders.indexOf(loader) !== -1 || scrollsItself(content, 0)) return
    var holder = loader.parent
    if (!holder) return
    var flick = panelScroller.createObject(holder)
    if (!flick) return
    scrolledLoaders = scrolledLoaders.concat([loader])
    loader.anchors.fill = undefined
    loader.parent = flick.contentItem
    loader.width = Qt.binding(function() { return flick.width })
    loader.height = Qt.binding(function() {
      return Math.max(flick.height, loader.item ? loader.item.implicitHeight : 0)
    })
    flick.contentHeight = Qt.binding(function() { return loader.height })
  }
  Timer {
    id: contentWait
    property var panel: null
    property int tries: 0
    interval: 50
    repeat: true
    onTriggered: {
      if (panel && panel.loadedContent) { stop(); window.wrapContent(panel.loadedContent) }
      else if (++tries > 20) stop()
    }
  }
  Component {
    id: panelScroller
    Flickable {
      anchors.fill: parent
      contentWidth: width
      clip: true
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds
    }
  }

  // ------------------------------------------------------------ layout glyph
  /* Tabler Filled icons, MIT License, Copyright (c) 2020-2026 Paweł Kuna */
  component LayoutGlyph: Item {
    id: glyph
    property string mode: ""
    readonly property rect viewBox: mode === "scrolling" ? Qt.rect(3, 5, 18, 14)
      : mode === "floating" ? Qt.rect(2, 2, 20, 20) : Qt.rect(3, 3, 18, 18)
    width: Math.round(height * viewBox.width / viewBox.height)

    Item {
      transform: Scale { xScale: glyph.width / glyph.viewBox.width; yScale: glyph.height / glyph.viewBox.height }
      Shape {
        x: -glyph.viewBox.x
        y: -glyph.viewBox.y
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeWidth: -1
          fillColor: window.ink
          fillRule: ShapePath.WindingFill
          PathSvg {
            path: glyph.mode === "scrolling"
              ? "M13 6c0 -.89 1.077 -1.337 1.707 -.707l6 6a1 1 0 0 1 0 1.414l-6 6c-.63 .63 -1.707 .184 -1.707 -.707z M9.293 5.293c.63 -.63 1.707 -.184 1.707 .707v12c0 .89 -1.077 1.337 -1.707 .707l-6 -6a1 1 0 0 1 0 -1.414z"
              : glyph.mode === "floating"
              ? "M20.926 7.074a3.67 3.67 0 0 1 1.074 2.593v8.666a3.667 3.667 0 0 1 -3.667 3.667h-8.666a3.667 3.667 0 0 1 -3.667 -3.667v-8.666q 0 -.053 .005 -.102a3.66 3.66 0 0 1 3.662 -3.565h8.666c.973 0 1.905 .386 2.593 1.074 M17.374 3.514a1 1 0 1 1 -1.748 .972c-.221 -.398 -.342 -.486 -.626 -.486h-10c-.548 0 -1 .452 -1 1v9.998c0 .36 .194 .692 .507 .87a1 1 0 1 1 -.99 1.738a3 3 0 0 1 -1.517 -2.606v-10c0 -1.652 1.348 -3 3 -3h10c1.094 0 1.828 .533 2.374 1.514"
              : "M9 3a2 2 0 0 1 2 2v4a2 2 0 0 1 -2 2h-4a2 2 0 0 1 -2 -2v-4a2 2 0 0 1 2 -2z M19 3a2 2 0 0 1 2 2v4a2 2 0 0 1 -2 2h-4a2 2 0 0 1 -2 -2v-4a2 2 0 0 1 2 -2z M9 13a2 2 0 0 1 2 2v4a2 2 0 0 1 -2 2h-4a2 2 0 0 1 -2 -2v-4a2 2 0 0 1 2 -2z M19 13a2 2 0 0 1 2 2v4a2 2 0 0 1 -2 2h-4a2 2 0 0 1 -2 -2v-4a2 2 0 0 1 2 -2z"
          }
        }
      }
    }
  }
}
