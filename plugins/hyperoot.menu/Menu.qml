import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "MenuModel.js" as MenuModel
import "ThemeConfig.js" as ThemeConfig

// Carbon v1's Omarchy menu, rebuilt as a plugin of its own: a card that grows
// up out of the notch bar's bottom strip, with a search field on top, the
// root sections in a sidebar and the chosen section on the right.
//
// The rows are Omarchy's: its menu definition and the user's extension file,
// read as documented, with their `when`, `checked` and `disabled` guards and
// their actions run as Omarchy runs them. A row backed by one of the shell's
// row providers (fonts, languages, kernels, snapshots) has no definition to
// read, so it opens in Omarchy's own menu at that route.
//
// On a theme without the strip it hands over to Omarchy's own menu.
Item {
  id: root

  property var shell: null
  property var manifest: null
  readonly property string pluginId: "hyperoot.menu"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------- the theme
  FileView {
    id: themeFile
    path: Commons.Color.currentThemePath + "/hypershell.toml"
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

  // ---------------------------------------------------------- the definition
  // Set by the shell when it loads the plugin.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  FileView {
    id: defaultFile
    path: root.omarchyPath + "/default/omarchy/omarchy-menu.jsonc"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }
  FileView {
    id: userFile
    path: Quickshell.env("HOME") + "/.config/omarchy/extensions/omarchy-menu.jsonc"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }
  readonly property var model: MenuModel.merge(MenuModel.parse(defaultFile.text()), MenuModel.parse(userFile.text()))
  readonly property var tree: MenuModel.children(model)
  onModelChanged: evaluateGuards()

  property var guards: ({ w: {}, c: {}, d: {} })
  function evaluateGuards() {
    if (guardProc.running) { guardProc.again = true; return }
    var script = MenuModel.guardScript(model)
    if (!script) return
    guardProc.command = ["bash", "-lc", script]
    guardProc.running = true
  }
  Process {
    id: guardProc
    property bool again: false
    stdout: StdioCollector { id: guardOut }
    onExited: function(code, status) {
      if (status === 0) root.guards = MenuModel.readGuards(guardOut.text)
      if (again) { again = false; Qt.callLater(root.evaluateGuards) }
    }
  }

  // A row shows unless its `when` answered false, and its parent shows.
  function isShown(id) {
    var at = id
    while (at !== "") {
      if (guards.w[at] === false) return false
      at = MenuModel.parentOf(at)
    }
    return true
  }
  function entry(id) { return model.entries[id] || ({}) }
  function rowsOf(id) { return (tree[id] || []).filter(function(child) { return root.isShown(child) }) }
  function isSubmenu(id) {
    var row = entry(id)
    return !row.action && !row.target && (!!row.provider || (tree[id] || []).length > 0)
  }

  // --------------------------------------------------------------- the state
  property bool opened: false
  property bool hoverArmed: false
  property string query: ""
  property string section: "appearance"
  property var stack: []           // submenu ids opened inside the section
  property int selected: 0
  readonly property string current: stack.length > 0 ? stack[stack.length - 1] : section
  readonly property var sections: rowsOf("")
  readonly property var rows: query.trim() !== "" ? MenuModel.search(model, query, isShown) : rowsOf(current)
  onRowsChanged: selected = Math.min(selected, Math.max(0, rows.length - 1))

  function open(payload) {
    themeFile.reload()
    var args = {}
    try { args = JSON.parse(payload || "{}") || {} } catch (e) { args = {} }
    var route = typeof args.menu === "string" && args.menu !== "root" ? args.menu : ""
    if (!onStrip) {
      Quickshell.execDetached(["omarchy-shell", "shell", "toggle", "omarchy.menu", JSON.stringify({ menu: route || "root" })])
      if (shell) shell.hide(pluginId)
      return
    }
    evaluateGuards()
    query = typeof args.query === "string" ? args.query.slice(0, 200) : ""
    stack = []
    selected = 0
    // v1 opened the root on Appearance.
    if (route && model.entries[route]) {
      var top = route.split(".")[0]
      section = top
      var chain = []
      var parts = route.split(".")
      for (var i = 2; i <= parts.length; i++) chain.push(parts.slice(0, i).join("."))
      if (!isSubmenu(route)) chain.pop()
      stack = chain
    } else {
      section = model.entries["appearance"] ? "appearance" : (sections[0] || "")
    }
    hoverArmed = false
    glassFlag.reload()
    opened = true
    focusTimer.restart()
  }
  function close() {
    if (!opened) return
    opened = false
    if (shell) shell.hide(pluginId)
  }
  Timer { id: focusTimer; interval: 10; onTriggered: search.forceActiveFocus() }

  function chooseSection(id) {
    query = ""
    section = id
    stack = []
    selected = 0
  }
  function back() {
    if (query !== "") { query = ""; return true }
    if (stack.length > 0) { stack = stack.slice(0, -1); selected = 0; return true }
    return false
  }

  function run(command) {
    Quickshell.execDetached(["bash", "-lc", command])
  }
  function activate(id) {
    var row = entry(id)
    if (!row || guards.d[id] === true) return
    if (row.target && model.entries[row.target]) { openRoute(String(row.target)); return }
    if (id === "apps" || row.action === "omarchy-shell omarchy.dock apps") {
      // The launcher's full grid stands in for Omarchy's app grid.
      close()
      Quickshell.execDetached(["omarchy-shell", "shell", "summon", "hyperoot.launcher", "{\"all\":true}"])
      return
    }
    if (row.provider) {
      close()
      Quickshell.execDetached(["omarchy-shell", "shell", "summon", "omarchy.menu", JSON.stringify({ menu: id })])
      return
    }
    if (row.action) { close(); run(String(row.action)); return }
    if (isSubmenu(id)) {
      if (query !== "") { openRoute(id); return }
      stack = stack.concat([id])
      selected = 0
    }
  }
  function openRoute(id) {
    query = ""
    var parts = id.split(".")
    section = parts[0]
    var chain = []
    for (var i = 2; i <= parts.length; i++) chain.push(parts.slice(0, i).join("."))
    stack = chain
    selected = 0
  }

  IpcHandler {
    target: "hyperoot-menu"
    function toggle(route: string): string {
      if (root.opened) { root.close(); return "closed" }
      root.open(JSON.stringify({ menu: route }))
      return "open"
    }
  }

  // ----------------------------------------------------------------- measures
  // v1's bottom-sidebar layout.
  readonly property real fontScale: Style.fontScale
  readonly property int cardWidth: 560
  readonly property int margin: 10
  readonly property int headerHeight: 42
  readonly property int spacing: 6
  readonly property int sidebarRow: 34
  readonly property int rowHeight: 38
  readonly property int detailRow: 44
  readonly property real bodyHeight: Math.max(sections.length * (sidebarRow + 2), sidebarRow + 38 * 8)
  readonly property real cardHeight: Math.min(2 * margin + headerHeight + spacing + bodyHeight,
    (window.height || 1080) - stripThickness - Style.gapsOut)
  readonly property real sidebarWidth: Math.min(140, 0.4 * (cardWidth - 2 * margin))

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

  // In glass mode the card hands its outline to the bar's glass ring
  // (hyperoot.bar's GlassBridge), which paints it with the strip as one
  // surface; the card then draws only its content. Without the bar, or with
  // glass off, the card paints itself as before.
  // The shell loads the bar's files under the qs: scheme, and the shared
  // JavaScript behind the bridge is one instance per URL, so the bridge is
  // loaded by that scheme too.
  Loader {
    id: glassBridge
    source: String(Qt.resolvedUrl("../hyperoot.bar/GlassBridge.qml")).replace(/^file:/, "qs:")
  }
  property bool ringTaken: false
  readonly property string cardOutline: glassOn && card.visible ? card.outline : ""
  onCardOutlineChanged: publishOutline()
  onGlassOnChanged: publishOutline()
  function publishOutline() {
    var b = glassBridge.item
    ringTaken = b ? b.publish("menu", window.screen ? window.screen.name : "", cardOutline) && cardOutline !== "" : false
  }
  readonly property color ink: Commons.Color.menu.text
  function tint(alpha) { return Qt.rgba(ink.r, ink.g, ink.b, alpha) }
  readonly property color selectedFill: tint(0.10)
  readonly property string glyphFont: Style.fontFamily

  PanelWindow {
    id: window
    visible: root.opened || card.progress > 0
    color: "transparent"
    surfaceFormat.opaque: false
    WlrLayershell.namespace: "hyperoot-menu"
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
      fill: root.ringTaken ? "transparent" : root.surfaceFill
      baseInset: root.stripThickness
      cardWidth: root.cardWidth
      cardHeight: root.cardHeight

      // Search.
      Controls.TextField {
        id: search
        x: root.margin; y: root.margin
        width: root.cardWidth - 2 * root.margin
        height: root.headerHeight
        leftPadding: 35
        rightPadding: root.query !== "" ? 36 : 10
        color: root.ink
        font.family: "sans-serif"
        font.pixelSize: Math.round(12 * root.fontScale)
        placeholderText: strings.t("search")
        placeholderTextColor: root.tint(0.58)
        text: root.query
        onTextEdited: { root.query = text; root.selected = 0 }
        background: Rectangle { radius: 8; color: root.tint(0.07) }
        IconImage {
          x: 11
          anchors.verticalCenter: parent.verticalCenter
          implicitSize: 16
          source: Quickshell.iconPath("edit-find-symbolic", true)
          opacity: 0.7
        }
        Controls.Button {
          visible: root.query !== ""
          anchors.right: parent.right
          anchors.rightMargin: 5
          anchors.verticalCenter: parent.verticalCenter
          width: 28; height: 28
          hoverEnabled: true
          onClicked: { root.query = ""; search.forceActiveFocus() }
          background: Rectangle { radius: 6; color: parent.hovered ? root.selectedFill : "transparent" }
          contentItem: Text { text: "×"; color: root.ink; font.pixelSize: 16; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        }

        Keys.onPressed: function(event) {
          var count = root.rows.length
          if (event.key === Qt.Key_Escape) {
            if (!root.back()) root.close()
            event.accepted = true
          } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            var next = root.selected + (event.key === Qt.Key_Down ? 1 : -1)
            if (next >= 0 && next < count) root.selected = next
            list.positionViewAtIndex(root.selected, ListView.Contain)
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (count > 0) root.activate(root.rows[root.selected])
            event.accepted = true
          } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            // Tab walks the sections.
            var at = root.sections.indexOf(root.section)
            var step = event.key === Qt.Key_Tab ? 1 : -1
            var n = root.sections.length
            if (n > 0) root.chooseSection(root.sections[((at + step) % n + n) % n])
            event.accepted = true
          } else if (event.key === Qt.Key_Left && search.text === "" && root.stack.length > 0) {
            root.back()
            event.accepted = true
          }
        }
      }

      // Sections.
      ListView {
        id: sidebar
        x: root.margin
        y: root.margin + root.headerHeight + root.spacing
        width: root.sidebarWidth
        height: root.cardHeight - y - root.margin
        spacing: 2
        clip: true
        interactive: contentHeight > height
        model: root.sections
        delegate: Rectangle {
          id: sectionRow
          required property string modelData
          readonly property bool chosen: root.query === "" && root.section === modelData
          width: sidebar.width
          height: root.sidebarRow
          radius: 7
          color: sectionMouse.containsMouse ? root.selectedFill : chosen ? root.tint(0.08) : "transparent"
          Row {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7
            Text {
              width: 20
              anchors.verticalCenter: parent.verticalCenter
              text: String(root.entry(sectionRow.modelData).icon || "")
              color: root.ink
              opacity: 0.74
              font.family: root.entry(sectionRow.modelData).iconFont || root.glyphFont
              font.pixelSize: Math.round(12 * root.fontScale)
              horizontalAlignment: Text.AlignHCenter
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: String(root.entry(sectionRow.modelData).label || sectionRow.modelData)
              textFormat: Text.PlainText
              color: root.ink
              opacity: sectionRow.chosen ? 1 : 0.8
              font.family: "sans-serif"
              font.pixelSize: Math.round(12 * root.fontScale)
            }
          }
          MouseArea {
            id: sectionMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: { root.chooseSection(sectionRow.modelData); search.forceActiveFocus() }
          }
        }
      }

      // The chosen section.
      Item {
        id: pane
        x: sidebar.x + sidebar.width + 12
        y: sidebar.y
        width: root.cardWidth - x - root.margin
        height: sidebar.height

        Controls.Button {
          id: backButton
          visible: root.query !== "" || root.stack.length > 0
          x: 1
          width: 27; height: 27
          anchors.verticalCenter: heading.verticalCenter
          hoverEnabled: true
          onClicked: { root.back(); search.forceActiveFocus() }
          background: Rectangle { radius: 6; color: backButton.hovered ? root.selectedFill : "transparent" }
          contentItem: Text { text: "←"; color: root.ink; font.pixelSize: 15; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        }
        Text {
          id: heading
          x: backButton.visible ? 44 : 12
          width: parent.width - x
          height: 34
          verticalAlignment: Text.AlignVCenter
          text: root.query !== "" ? strings.t("searchHeading")
            : String(root.entry(root.current).title || root.entry(root.current).label || "")
          textFormat: Text.PlainText
          color: root.ink
          font.family: "sans-serif"
          font.pixelSize: Math.round(16 * root.fontScale)
          font.weight: Font.DemiBold
          elide: Text.ElideRight
        }

        ListView {
          id: list
          y: heading.height
          width: parent.width
          height: parent.height - y
          clip: true
          spacing: 2
          model: root.rows
          currentIndex: root.selected
          boundsBehavior: Flickable.StopAtBounds
          Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
          delegate: Rectangle {
            id: row
            required property string modelData
            required property int index
            readonly property var info: root.entry(modelData)
            readonly property bool current: index === root.selected
            readonly property bool off: root.guards.d[modelData] === true
            readonly property bool checked: root.guards.c[modelData] === true || off
            readonly property string detail: root.query !== "" ? root.pathOf(modelData) : String(info.description || "")
            width: list.width
            height: detail !== "" ? root.detailRow : root.rowHeight
            radius: 8
            color: current ? root.selectedFill : "transparent"
            opacity: off ? 0.45 : 1
            Text {
              x: 4
              width: 22
              anchors.verticalCenter: parent.verticalCenter
              text: String(row.info.icon || "")
              color: root.ink
              font.family: row.info.iconFont || root.glyphFont
              font.pixelSize: Math.round(12 * root.fontScale)
              horizontalAlignment: Text.AlignHCenter
            }
            Column {
              x: 34
              width: parent.width - x - 30
              anchors.verticalCenter: parent.verticalCenter
              Text {
                width: parent.width
                text: String(row.info.label || row.modelData) + (row.checked ? "  ✓" : "")
                textFormat: Text.PlainText
                color: row.current ? Commons.Color.menu.text : root.ink
                font.family: "sans-serif"
                font.pixelSize: Math.round(12 * root.fontScale)
                elide: Text.ElideRight
              }
              Text {
                visible: row.detail !== ""
                width: parent.width
                text: row.detail
                textFormat: Text.PlainText
                color: root.tint(0.55)
                font.family: "sans-serif"
                font.pixelSize: Math.round(11 * root.fontScale)
                elide: Text.ElideRight
              }
            }
            Text {
              visible: root.isSubmenu(row.modelData)
              anchors.right: parent.right
              anchors.rightMargin: 12
              anchors.verticalCenter: parent.verticalCenter
              text: "›"
              color: root.tint(0.5)
              font.pixelSize: Math.round(15 * root.fontScale)
            }
            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              onPositionChanged: {
                // The card opens under a still pointer: the first event only arms hover.
                if (root.hoverArmed) root.selected = row.index
                root.hoverArmed = true
              }
              onClicked: { root.activate(row.modelData); search.forceActiveFocus() }
            }
          }
        }
      }
    }
  }

  // Where a search result lives, as "Appearance › Menu Bar".
  function pathOf(id) {
    var parts = id.split(".")
    var names = []
    for (var i = 1; i < parts.length; i++) {
      var at = parts.slice(0, i).join(".")
      names.push(String(entry(at).label || parts[i - 1]))
    }
    return names.join(" › ")
  }
}
