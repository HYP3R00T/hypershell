import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "ThemeConfig.js" as ThemeConfig

// The app launcher, a plugin of its own: a frame-coloured card centred on
// the screen, as Omarchy's menu is. It opens on the whole app grid with the
// search box taking the keyboard: typing filters, the first match is
// highlighted, Enter launches the highlighted app, and the arrows and
// Tab/Shift+Tab move the highlight without leaving the search box. Super+Space, the dock's apps button and
// the notch's Apps tab all open this one card. It uses Carbon v1's measures. Apps come from Omarchy's app library (the menu-kind
// plugin API): its search, its icons and its launcher, so an app starts here
// exactly as it does from Omarchy's own grid.
//
// On a theme without the notch bar's strip it hands over to Omarchy's own app
// grid instead.
Item {
  id: root

  property var shell: null
  property var manifest: null
  readonly property string pluginId: "hyperoot.launcher"
  readonly property var apps: shell ? shell.appLibrary : null

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------- the theme
  readonly property string themePath: Commons.Color.currentThemePath
  FileView {
    id: themeFile
    path: root.themePath + "/hypershell.toml"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }
  Connections { target: Commons.Color; function onBackgroundChanged() { themeFile.reload() } }
  readonly property var themeConfig: ThemeConfig.parse(themeFile.text())
  readonly property bool onStrip: ThemeConfig.enabled(ThemeConfig.section(themeConfig, "notch"))
    && ThemeConfig.enabled(ThemeConfig.section(themeConfig, "strip"))
  readonly property int stripThickness: Math.round(ThemeConfig.number(ThemeConfig.section(themeConfig, "strip"), "thickness", 42, 24, 96))
  // The search row stays on top. The card is centred on the screen rather
  // than grown out of the notch (Rajesh: "pop up in the middle").
  readonly property bool fromNotch: true
  readonly property int frameThickness: Math.round(ThemeConfig.number(ThemeConfig.section(themeConfig, "frame"), "thickness", 8, 0, 64))
  readonly property int notchWidth: Math.round(ThemeConfig.number(ThemeConfig.section(themeConfig, "notch"), "width", 210, 80, 800))
  readonly property int notchHeight: Math.round(ThemeConfig.number(ThemeConfig.section(themeConfig, "notch"), "height", 30, 16, 120))

  // ------------------------------------------------------------- open/close
  property bool opened: false
  property bool hoverArmed: false
  property string query: ""
  property bool showAll: false
  property int selected: 0

  function open(payload) {
    themeFile.reload()
    if (!onStrip) {
      Quickshell.execDetached(["omarchy-shell", "omarchy.dock", "apps"])
      if (shell) shell.hide(pluginId)
      return
    }
    if (apps) apps.refreshIcons()
    // A payload can start it with a query or the full grid:
    // '{"query":"ze"}' or '{"all":true}'.
    var args = {}
    try { args = JSON.parse(payload || "{}") || {} } catch (e) { args = {} }
    query = typeof args.query === "string" ? args.query.slice(0, 200) : ""
    // It always opens on the whole grid; typing filters it.
    showAll = true
    selected = 0
    menuIndex = -1
    hoverArmed = false
    pinsProc.running = true
    glassFlag.reload()
    opened = true
    focusTimer.restart()
  }
  // ------------------------------------------------------------- the dock
  // A right click on an app offers to pin it to the dock or take it off,
  // through Omarchy's own list (`omarchy dock pin|unpin`), the one the dock
  // reads.
  property int menuIndex: -1
  property var pins: []
  Process {
    id: pinsProc
    command: ["omarchy-dock", "pinned"]
    stdout: StdioCollector {
      onStreamFinished: root.pins = text.split("\n").map(function(l) { return l.trim().replace(/\.desktop$/, "") }).filter(function(l) { return l !== "" })
    }
  }
  function entryKey(entry) { return entry ? String(entry.id || "").replace(/\.desktop$/, "") : "" }
  function isPinned(entry) { return pins.indexOf(entryKey(entry)) !== -1 }
  function togglePin(entry) {
    var key = entryKey(entry)
    if (!/^[A-Za-z0-9][A-Za-z0-9._+-]*$/.test(key)) return
    var pinned = isPinned(entry)
    Quickshell.execDetached(["omarchy-dock", pinned ? "unpin" : "pin", key])
    pins = pinned ? pins.filter(function(id) { return id !== key }) : pins.concat([key])
    menuIndex = -1
  }

  function close() {
    if (!opened) return
    menuIndex = -1
    opened = false
    if (shell) shell.hide(pluginId)
  }
  Timer { id: focusTimer; interval: 10; onTriggered: search.forceActiveFocus() }

  // ---------------------------------------------------------------- results
  property int appsRevision: 0
  Connections { target: root.apps; function onAppsChanged() { root.appsRevision++ } }
  readonly property var results: {
    var revision = appsRevision
    if (!apps || (!showAll && query.trim() === "")) return []
    return apps.sortedEntries(showAll && query.trim() === "" ? "" : query).map(function(row) { return row.entry })
  }
  onResultsChanged: { selected = 0; if (grid) grid.positionViewAtBeginning() }

  function launch(index) {
    var entry = results[index]
    if (!entry || !apps) return
    apps.launch(entry.id, apps.entryName(entry))
    close()
  }

  // v1's measures.
  readonly property int inset: 8
  readonly property int headerHeight: 40
  readonly property int headerGap: 6
  readonly property int columns: 5
  readonly property int cellWidth: 115
  readonly property int iconSize: 28
  readonly property int cellPadding: 7
  readonly property int labelGap: 5
  readonly property real fontScale: Style.fontScale
  readonly property int labelSize: Math.round(12 * fontScale)
  readonly property real labelLine: Math.ceil(labelSize * 1.25)
  readonly property real cellHeight: 14 + iconSize + labelGap + 2 * labelLine + 3
  readonly property int rowsShown: Math.min(4, Math.ceil(results.length / columns))
  readonly property bool hasResults: results.length > 0
  readonly property real cardWidth: hasResults ? columns * cellWidth + 2 * inset + 2 : 360
  readonly property real cardHeight: 2 * inset + headerHeight
    + (hasResults ? headerGap + rowsShown * cellHeight : query.trim() !== "" ? headerGap + 20 : 0)

  // ----------------------------------------------------------------- colours
  readonly property color fill: Commons.Color.bar.background

  // Glass mode (HypeShell Settings' glass.sh writes "on" here): the card
  // takes the alpha glass.sh writes on the flag's second line, and Cinder's hyprland.lua blurs
  // behind it. Read again on each open, since the file may be new.
  readonly property string glassPath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/hypershell/glass"
  FileView { id: glassFlag; path: root.glassPath; printErrors: false; watchChanges: true; blockLoading: true; onFileChanged: reload() }
  readonly property bool glassOn: String(glassFlag.text()).indexOf("on") === 0
  readonly property real glassAlpha: {
    var m = /alpha=([0-9.]+)/.exec(String(glassFlag.text()))
    return m ? Math.max(0, Math.min(1, Number(m[1]))) : 0.7
  }
  readonly property color surfaceFill: glassOn ? Qt.rgba(fill.r, fill.g, fill.b, glassAlpha) : fill
  readonly property color ink: Commons.Color.menu.text
  function tint(alpha) { return Qt.rgba(ink.r, ink.g, ink.b, alpha) }

  PanelWindow {
    id: window
    visible: root.opened || card.progress > 0
    color: "transparent"
    surfaceFormat.opaque: false
    WlrLayershell.namespace: "hyperoot-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region { item: root.opened ? fullMask : null }
    Item { id: fullMask; anchors.fill: parent }

    MouseArea { anchors.fill: parent; enabled: root.opened; onClicked: root.close() }

    BottomCard {
      id: card
      shown: root.opened
      fill: root.surfaceFill
      baseInset: root.stripThickness
      centred: true
      edgeColor: Commons.Color.popups.border
      maxHeight: 2 * root.inset + root.headerHeight + root.headerGap + 4 * root.cellHeight
      topInset: root.frameThickness
      startWidth: root.notchWidth
      startHeight: root.notchHeight
      cardWidth: root.cardWidth
      cardHeight: root.cardHeight

      GridView {
        id: grid
        x: root.inset + 1
        y: root.fromNotch ? root.inset + root.headerHeight + root.headerGap : root.inset
        width: root.columns * root.cellWidth
        height: root.rowsShown * root.cellHeight
        visible: root.hasResults
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        clip: true
        model: root.results
        currentIndex: root.selected
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        delegate: Item {
          id: cell
          required property var modelData
          required property int index
          readonly property bool current: index === root.selected
          width: root.cellWidth
          height: root.cellHeight

          Rectangle {
            visible: cell.current
            anchors.horizontalCenter: parent.horizontalCenter
            y: icon.y - 4
            width: Math.min(root.cellWidth - 4, Math.max(58, label.paintedWidth + 14))
            height: root.iconSize + root.labelGap + label.height + 8
            radius: 8
            color: root.tint(0.10)
          }
          IconImage {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            implicitSize: root.iconSize
            source: root.apps ? root.apps.iconSource(cell.modelData.icon) : ""
          }
          Text {
            id: label
            anchors.horizontalCenter: parent.horizontalCenter
            y: icon.y + root.iconSize + root.labelGap
            width: root.cellWidth - 2 * root.cellPadding
            horizontalAlignment: Text.AlignHCenter
            text: root.apps ? root.apps.entryName(cell.modelData) : ""
            textFormat: Text.PlainText
            color: root.ink
            font.family: "sans-serif"
            font.pixelSize: root.labelSize
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
          }
          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPositionChanged: {
              // The card opens under a still pointer: the first event only arms hover.
              if (root.hoverArmed) root.selected = cell.index
              root.hoverArmed = true
            }
            onClicked: function(event) {
              if (event.button === Qt.RightButton) root.menuIndex = root.menuIndex === cell.index ? -1 : cell.index
              else if (root.menuIndex !== -1) root.menuIndex = -1
              else root.launch(cell.index)
            }
          }
          // The right-click choice, over the cell's foot.
          Rectangle {
            visible: root.menuIndex === cell.index
            z: 2
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            width: pinLabel.implicitWidth + 20
            height: 26
            radius: 7
            color: pinMouse.containsMouse ? Qt.lighter(Commons.Color.popups.border, 1.3) : Commons.Color.popups.border
            Text {
              id: pinLabel
              anchors.centerIn: parent
              text: root.isPinned(cell.modelData) ? strings.t("unpin") : strings.t("pin")
              textFormat: Text.PlainText
              color: root.ink
              font.pixelSize: root.labelSize
            }
            MouseArea { id: pinMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.togglePin(cell.modelData) }
          }
        }
      }

      Text {
        visible: !root.hasResults && root.query.trim() !== ""
        x: root.inset
        y: root.fromNotch ? root.inset + root.headerHeight + root.headerGap : root.inset
        text: strings.t("noResults")
        textFormat: Text.PlainText
        color: root.tint(0.6)
        font.pixelSize: root.labelSize
      }

      // The search row: on top of the card from the notch, at its foot from
      // the strip.
      Item {
        id: header
        x: root.inset
        y: root.fromNotch ? root.inset : card.animatedHeight - root.inset - root.headerHeight
        width: card.animatedWidth - 2 * root.inset
        height: root.headerHeight

        Controls.TextField {
          id: search
          width: parent.width
          height: parent.height
          leftPadding: 34
          rightPadding: 36
          color: root.ink
          font.pixelSize: Style.font.body
          placeholderText: strings.t("search")
          placeholderTextColor: root.tint(0.62)
          selectByMouse: true
          text: root.query
          onTextEdited: root.query = text
          background: Rectangle { radius: 8; color: root.tint(0.07) }
          IconImage {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 16
            source: Quickshell.iconPath("edit-find-symbolic", true)
            opacity: 0.7
          }
          // Clears the search.
          Text {
            visible: root.query !== ""
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "×"
            color: root.tint(clearMouse.containsMouse ? 1 : 0.6)
            font.pixelSize: 18
            MouseArea { id: clearMouse; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: { root.query = ""; search.forceActiveFocus() } }
          }

          Keys.onPressed: function(event) {
            var count = root.results.length
            if (event.key === Qt.Key_Escape) {
              if (root.menuIndex !== -1) { root.menuIndex = -1 }
              else if (root.query !== "") { root.query = "" }
              else root.close()
              event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              root.launch(root.selected)
              event.accepted = true
            } else if (count > 0 && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
              // Tab and Shift+Tab step through the results and wrap; the
              // search box keeps the keyboard.
              var by = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1
              root.selected = (root.selected + by + count) % count
              grid.positionViewAtIndex(root.selected, GridView.Contain)
              event.accepted = true
            } else if (count > 0 && (event.key === Qt.Key_Right || event.key === Qt.Key_Left
                                     || event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
              var step = event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Left ? -1
                : event.key === Qt.Key_Down ? root.columns : -root.columns
              // Arrows stop at the ends, as v1's did.
              var next = root.selected + step
              if (next >= 0 && next < count) root.selected = next
              grid.positionViewAtIndex(root.selected, GridView.Contain)
              event.accepted = true
            }
          }
        }

      }
    }
  }
}
