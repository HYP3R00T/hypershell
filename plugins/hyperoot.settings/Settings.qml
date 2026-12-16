import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// HypeShell Settings: a window with tabs on the left and their options on the
// right. Its first page sets the Cinder theme's accent colour and palette.
//
// The window never writes a file itself. Each change goes through
// bin/apply-theme.sh, the one writer of ~/.config/hypershell/settings.toml,
// which then rebuilds the theme Omarchy applies from the theme's defaults and
// those choices, and refreshes it, so terminals and apps follow as well as the
// shell. See README.md.
Item {
  id: root

  property var shell: null
  property var manifest: null
  readonly property string pluginId: "hyperoot.settings"
  readonly property string themeName: "cinder"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------------ files
  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")
  readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || (home + "/.local/share")
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")
  readonly property string settingsPath: configHome + "/hypershell/settings.toml"
  readonly property string builtPath: configHome + "/omarchy/themes/" + themeName
  readonly property string glassScript: String(Qt.resolvedUrl("bin/glass.sh")).replace(/^file:\/\//, "")
  readonly property string applyScript: String(Qt.resolvedUrl("bin/apply-theme.sh")).replace(/^file:\/\//, "")

  FileView {
    id: settingsFile
    path: root.settingsPath
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }
  FileView {
    id: defaultsFile
    path: root.dataHome + "/hypershell/themes/" + root.themeName + "/colors.toml"
    blockLoading: true
    printErrors: false
  }
  FileView {
    id: currentThemeFile
    path: root.stateHome + "/omarchy/current/theme.name"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }

  // A value from one [section] of a small TOML file: quoted strings only.
  function tomlValue(text, section, key) {
    var lines = String(text || "").split("\n")
    var inSection = section === ""
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim()
      var header = line.match(/^\[([A-Za-z0-9_-]+)\]$/)
      if (header) { inSection = header[1] === section; continue }
      if (!inSection) continue
      var kv = line.match(/^([A-Za-z0-9_-]+)\s*=\s*"([^"]*)"/)
      if (kv && kv[1] === key) return kv[2]
    }
    return ""
  }
  function isHex(value) { return /^#[0-9a-fA-F]{6}$/.test(String(value || "")) }

  readonly property bool available: currentThemeFile.text().trim() === themeName
  readonly property bool installed: isHex(defaultAccent)
  readonly property string defaultAccent: tomlValue(defaultsFile.text(), "", "accent").toLowerCase()
  readonly property string savedAccent: {
    var value = tomlValue(settingsFile.text(), themeName, "accent").toLowerCase()
    return isHex(value) ? value : ""
  }
  readonly property string savedPalette: tomlValue(settingsFile.text(), themeName, "palette") || "default"
  readonly property string effectiveAccent: savedAccent || defaultAccent

  // The choice on screen, applied or not.
  property string pendingAccent: ""
  property string pendingPalette: "default"
  readonly property bool dirty: pendingAccent !== effectiveAccent || pendingPalette !== savedPalette

  readonly property var swatches: [
    { name: "Neutral", color: "#d6d6d6" },
    { name: "Ember", color: "#d5a479" },
    { name: "Sand", color: "#d6bb85" },
    { name: "Sage", color: "#a0bf9d" },
    { name: "Teal", color: "#8dbfba" },
    { name: "Steel", color: "#98b5d3" },
    { name: "Lilac", color: "#b8a3cb" },
    { name: "Rose", color: "#db9191" }
  ]
  // "default" is the theme's own colours. Another palette is a file in the
  // theme's palettes/ folder that sets the colors.toml keys it names. The
  // list, with five swatches each (darkest to lightest, then the accent),
  // is the theme's palettes/index.json.
  FileView {
    id: paletteIndexFile
    path: root.dataHome + "/hypershell/themes/" + root.themeName + "/palettes/index.json"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }
  readonly property var palettes: {
    var list = []
    try { list = JSON.parse(paletteIndexFile.text() || "[]") } catch (e) { list = [] }
    list = Array.isArray(list) ? list.filter(function(p) {
      return p && /^[a-z0-9][a-z0-9-]*$/.test(String(p.id)) && Array.isArray(p.colors) && p.colors.length >= 5
        && p.colors.every(isHex)
    }).slice(0, 40) : []
    if (!list.some(function(p) { return p.id === "default" }))
      list.unshift({ id: "default", name: "Cinder Black", colors: ["#000000", "#111111", "#1c1c1c", "#e6e6e6", defaultAccent || "#d6d6d6"] })
    return list
  }
  // A palette's own accent: the fifth swatch, or the theme's for the default.
  function paletteAccent(id) {
    for (var i = 0; i < palettes.length; i++)
      if (palettes[i].id === id) return id === "default" ? defaultAccent : String(palettes[i].colors[4]).toLowerCase()
    return defaultAccent
  }

  // ------------------------------------------------------------ open/close
  property bool opened: false
  property string tab: "appearance"
  readonly property var tabs: [
    { id: "appearance", glyph: "󰏘" },
    { id: "about", glyph: "󰋽" }
  ]

  function open(payload) {
    var args = {}
    try { args = JSON.parse(payload || "{}") || {} } catch (e) { args = {} }
    if (typeof args.tab === "string" && tabs.some(function(t) { return t.id === args.tab })) tab = args.tab
    settingsFile.reload()
    defaultsFile.reload()
    currentThemeFile.reload()
    if (!applying.running) {
      pendingAccent = effectiveAccent
      pendingPalette = savedPalette
      customField.text = pendingAccent
      status = ""
    }
    glassFlag.reload()
    opened = true
    focusTimer.restart()
  }
  function close() {
    if (!opened) return
    opened = false
    if (shell) shell.hide(pluginId)
  }
  Timer { id: focusTimer; interval: 10; onTriggered: keys.forceActiveFocus() }

  // ----------------------------------------------------------------- apply
  property string status: ""
  property string failure: ""
  function apply() {
    if (applying.running || !available || !installed) return
    var args = [applyScript]
    if (pendingAccent === paletteAccent(pendingPalette)) args.push("--unset", "accent")
    else if (isHex(pendingAccent)) args.push("--set", "accent=" + pendingAccent)
    if (pendingPalette === "default") args.push("--unset", "palette")
    else args.push("--set", "palette=" + pendingPalette)
    args.push(themeName)
    failure = ""
    status = "applying"
    applying.command = args
    applying.running = true
  }
  function reset() {
    pendingAccent = defaultAccent
    pendingPalette = "default"
    customField.text = pendingAccent
  }
  Process {
    id: applying
    stderr: StdioCollector { id: applyErrors }
    onExited: function(code) {
      settingsFile.reload()
      if (code === 0) {
        root.status = "applied"
      } else {
        var lines = String(applyErrors.text || "").trim().split("\n")
        root.failure = lines[lines.length - 1].slice(0, 200) || ("exit " + code)
        root.status = "failed"
      }
    }
  }

  // ---------------------------------------------------------------- colours
  readonly property real fontScale: Style.fontScale
  function px(size) { return Math.round(size * fontScale) }
  readonly property color fill: Commons.Color.menu.background

  // Glass mode (HypeShell Settings' glass.sh writes "on" here): the card
  // takes the alpha glass.sh writes on the flag's second line, and Cinder's hyprland.lua blurs
  // behind it. Read again on each open, since the file may be new.
  readonly property string glassPath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/hypershell/glass"
  FileView { id: glassFlag; path: root.glassPath; printErrors: false; watchChanges: true; blockLoading: true; onFileChanged: reload() }
  Timer { id: glassReread; interval: 700; onTriggered: glassFlag.reload() }
  // Glass levels, opacity and blur, 0-100, from settings.toml's [glass] (glass.sh's defaults
  // when unset). A drag shows at once and is written once it settles.
  property var glassPending: ({})
  function glassLevel(key) {
    if (glassPending[key] !== undefined) return glassPending[key]
    var text = String(settingsFile.text())
    var at = text.search(/^\s*\[glass\]\s*$/m)
    var m = at < 0 ? null : new RegExp("^\\s*" + key + "\\s*=\\s*(\\d+)", "m").exec(text.slice(at).split(/\n\s*\[/)[0])
    return m ? Math.min(Number(m[1]), 100) : key === "opacity" ? 70 : 50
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
      for (var key in root.glassPending) Quickshell.execDetached([root.glassScript, "set", key, String(root.glassPending[key])])
      glassSettle.restart()
    }
  }
  Timer { id: glassSettle; interval: 1200; onTriggered: { settingsFile.reload(); root.glassPending = ({}) } }
  readonly property var glassLevels: [
    { key: "opacity", max: 100 },
    { key: "blur", max: 100 }
  ]
  readonly property bool glassOn: String(glassFlag.text()).indexOf("on") === 0
  readonly property real glassAlpha: {
    var m = /alpha=([0-9.]+)/.exec(String(glassFlag.text()))
    return m ? Math.max(0, Math.min(1, Number(m[1]))) : 0.7
  }
  readonly property color surfaceFill: glassOn ? Qt.rgba(fill.r, fill.g, fill.b, glassAlpha) : fill
  readonly property color ink: Commons.Color.menu.text
  readonly property color line: Commons.Color.tooltip.border
  function tint(alpha) { return Qt.rgba(ink.r, ink.g, ink.b, alpha) }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.ink
    font.family: Style.fontFamily
    font.pixelSize: root.px(12)
  }

  component ActionButton: Rectangle {
    id: button
    property string label: ""
    property bool primary: false
    property bool active: true
    signal activated()
    implicitWidth: Math.max(84, buttonLabel.implicitWidth + 28)
    implicitHeight: 32
    radius: 7
    opacity: active ? 1 : 0.45
    color: primary ? root.ink : (buttonArea.containsMouse && active ? root.tint(0.12) : root.tint(0.06))
    border.width: primary ? 0 : 1
    border.color: root.tint(0.14)
    Label {
      id: buttonLabel
      anchors.centerIn: parent
      text: button.label
      color: button.primary ? root.fill : root.ink
      font.weight: Font.DemiBold
    }
    MouseArea {
      id: buttonArea
      anchors.fill: parent
      hoverEnabled: true
      enabled: button.active
      cursorShape: Qt.PointingHandCursor
      onClicked: button.activated()
    }
  }

  // ----------------------------------------------------------------- window
  PanelWindow {
    id: window
    visible: root.opened || card.opacity > 0
    color: "transparent"
    surfaceFormat.opaque: false
    WlrLayershell.namespace: "hyperoot-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.35)
      opacity: root.opened ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(root.opened ? 180 : 120); easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; enabled: root.opened; onClicked: root.close() }

    Item {
      id: keys
      focus: true
      Keys.onEscapePressed: root.close()
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
          var i = root.tabs.findIndex(function(t) { return t.id === root.tab })
          var step = event.key === Qt.Key_Backtab ? -1 : 1
          root.tab = root.tabs[(i + step + root.tabs.length) % root.tabs.length].id
          event.accepted = true
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) {
          root.apply()
          event.accepted = true
        }
      }
    }

    Rectangle {
      id: card
      width: Math.min(760, parent.width - 40)
      height: Math.min(480, parent.height - 40)
      anchors.centerIn: parent
      radius: 12
      color: root.surfaceFill
      border.width: 1
      border.color: root.line
      opacity: root.opened ? 1 : 0
      scale: root.opened ? 1 : 0.97
      Behavior on opacity { NumberAnimation { duration: Style.duration(root.opened ? 180 : 120); easing.type: Easing.OutCubic } }
      Behavior on scale { NumberAnimation { duration: Style.duration(root.opened ? 180 : 120); easing.type: Easing.OutCubic } }

      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

      // Tabs.
      Rectangle {
        id: sidebar
        x: 1
        y: 1
        width: 196
        height: parent.height - 2
        radius: 11
        color: root.tint(0.03)

        Label {
          x: 18
          y: 18
          text: strings.t("title")
          font.pixelSize: root.px(15)
          font.weight: Font.DemiBold
        }

        Column {
          x: 10
          y: 56
          width: parent.width - 20
          spacing: 2
          Repeater {
            model: root.tabs
            Rectangle {
              id: tabRow
              required property var modelData
              readonly property bool chosen: root.tab === modelData.id
              width: parent.width
              height: 34
              radius: 7
              color: chosen ? root.tint(0.10) : (tabArea.containsMouse ? root.tint(0.05) : "transparent")
              Label {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: tabRow.modelData.glyph
                opacity: 0.74
                font.pixelSize: root.px(14)
              }
              Label {
                x: 38
                anchors.verticalCenter: parent.verticalCenter
                text: strings.t("tab." + tabRow.modelData.id)
              }
              MouseArea {
                id: tabArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.tab = tabRow.modelData.id
              }
            }
          }
        }
      }

      // Close.
      Rectangle {
        x: parent.width - width - 12
        y: 12
        width: 28
        height: 28
        radius: 7
        color: closeArea.containsMouse ? root.tint(0.10) : "transparent"
        Label { anchors.centerIn: parent; text: "✕"; font.pixelSize: root.px(12); opacity: 0.7 }
        MouseArea { id: closeArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.close() }
        Accessible.role: Accessible.Button
        Accessible.name: strings.t("close")
      }

      // Appearance.
      Flickable {
        id: appearance
        visible: root.tab === "appearance"
        x: sidebar.width + 28
        y: 22
        width: parent.width - x - 28
        height: parent.height - y - footer.height - 20
        contentWidth: width
        contentHeight: appearanceColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: appearanceColumn
          width: parent.width
          spacing: 10

          Label {
            text: strings.t("accent.heading")
            font.pixelSize: root.px(15)
            font.weight: Font.DemiBold
          }
          Label {
            width: parent.width - 40
            wrapMode: Text.Wrap
            opacity: 0.62
            text: strings.t("accent.caption")
          }

          Flow {
            width: parent.width
            spacing: 6
            topPadding: 4
            Repeater {
              model: root.swatches
              Item {
                id: swatch
                required property var modelData
                readonly property bool chosen: root.pendingAccent === modelData.color
                width: 54
                height: 58
                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: 36
                  height: 36
                  radius: 18
                  color: "transparent"
                  border.width: 2
                  border.color: swatch.chosen ? root.ink : (swatchArea.containsMouse ? root.tint(0.3) : "transparent")
                  Rectangle {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    radius: 13
                    color: swatch.modelData.color
                  }
                }
                Label {
                  anchors.horizontalCenter: parent.horizontalCenter
                  y: 40
                  text: swatch.modelData.color === root.defaultAccent ? swatch.modelData.name + " ·" : swatch.modelData.name
                  font.pixelSize: root.px(10)
                  opacity: swatch.chosen ? 1 : 0.6
                }
                MouseArea {
                  id: swatchArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.pendingAccent = swatch.modelData.color
                    customField.text = swatch.modelData.color
                  }
                }
              }
            }
          }

          Row {
            spacing: 10
            Label {
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("accent.custom")
              opacity: 0.8
            }
            Controls.TextField {
              id: customField
              width: 116
              height: 30
              color: root.ink
              font.family: Style.fontFamily
              font.pixelSize: root.px(12)
              maximumLength: 7
              selectByMouse: true
              placeholderText: "#rrggbb"
              placeholderTextColor: root.tint(0.35)
              validator: RegularExpressionValidator { regularExpression: /#?[0-9a-fA-F]{0,6}/ }
              background: Rectangle {
                radius: 6
                color: root.tint(0.05)
                border.width: 1
                border.color: customField.activeFocus ? root.tint(0.35) : root.tint(0.12)
              }
              onTextEdited: {
                var value = text.charAt(0) === "#" ? text : "#" + text
                if (root.isHex(value)) root.pendingAccent = value.toLowerCase()
              }
              Keys.onEscapePressed: keys.forceActiveFocus()
              Keys.onReturnPressed: root.apply()
            }
            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: 22
              height: 22
              radius: 6
              color: root.isHex(root.pendingAccent) ? root.pendingAccent : "transparent"
              border.width: 1
              border.color: root.tint(0.2)
            }
            Label {
              anchors.verticalCenter: parent.verticalCenter
              visible: root.pendingAccent === root.paletteAccent(root.pendingPalette)
              text: strings.t("accent.default")
              opacity: 0.5
            }
          }

          Item { width: 1; height: 8 }

          Label {
            text: strings.t("palette.heading")
            font.pixelSize: root.px(15)
            font.weight: Font.DemiBold
          }
          Repeater {
            model: root.palettes
            Rectangle {
              id: paletteRow
              required property var modelData
              readonly property bool chosen: root.pendingPalette === modelData.id
              width: Math.min(appearanceColumn.width, 360)
              height: 46
              radius: 8
              color: chosen ? root.tint(0.08) : (paletteArea.containsMouse ? root.tint(0.05) : "transparent")
              border.width: 1
              border.color: chosen ? root.tint(0.3) : root.tint(0.1)
              Row {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                  model: paletteRow.modelData.colors.slice(0, 4).concat([paletteRow.chosen ? root.pendingAccent : paletteRow.modelData.colors[4]])
                  Rectangle {
                    required property var modelData
                    width: 16
                    height: 16
                    radius: 4
                    color: modelData
                    border.width: 1
                    border.color: root.tint(0.15)
                  }
                }
              }
              Label {
                x: 12 + 5 * 20 + 10
                anchors.verticalCenter: parent.verticalCenter
                text: paletteRow.modelData.name
              }
              Label {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                visible: paletteRow.chosen
                text: "✓"
              }
              MouseArea {
                id: paletteArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // A palette brings its own accent; pick another after if you like.
                onClicked: {
                  root.pendingPalette = paletteRow.modelData.id
                  root.pendingAccent = root.paletteAccent(paletteRow.modelData.id)
                  customField.text = root.pendingAccent
                }
              }
            }
          }
          Label {
            width: parent.width - 40
            wrapMode: Text.Wrap
            opacity: 0.5
            text: strings.t("palette.caption")
          }

          // Glass mode applies at once, not with Apply: it is one switch.
          Item {
            width: parent.width
            height: 52
            Accessible.role: Accessible.CheckBox
            Accessible.name: strings.t("glass.heading")
            Accessible.checked: root.glassOn
            Column {
              width: parent.width - 80
              anchors.verticalCenter: parent.verticalCenter
              spacing: 2
              Label {
                text: strings.t("glass.heading")
                font.pixelSize: root.px(15)
                font.weight: Font.DemiBold
              }
              Label {
                width: parent.width
                wrapMode: Text.Wrap
                opacity: 0.62
                text: strings.t("glass.caption")
              }
            }
            Rectangle {
              anchors.right: parent.right
              anchors.rightMargin: 40
              anchors.verticalCenter: parent.verticalCenter
              width: 34; height: 18; radius: 9
              color: root.glassOn ? Commons.Color.accent : root.tint(0.14)
              Behavior on color { ColorAnimation { duration: Style.duration(140) } }
              Rectangle {
                x: root.glassOn ? parent.width - width - 2 : 2
                anchors.verticalCenter: parent.verticalCenter
                width: 14; height: 14; radius: 7
                color: root.fill
                Behavior on x { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
              }
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: { Quickshell.execDetached([root.glassScript, root.glassOn ? "off" : "on"]); glassReread.restart() }
            }
          }
          Repeater {
            model: root.glassLevels
            Item {
              id: glassRow
              required property var modelData
              readonly property real value: root.glassLevel(modelData.key)
              width: parent.width
              height: 30
              Accessible.role: Accessible.Slider
              Accessible.name: strings.t("glass." + modelData.key)
              Label { width: 110; height: parent.height; verticalAlignment: Text.AlignVCenter; text: strings.t("glass." + glassRow.modelData.key) }
              Item {
                id: glassGroove
                x: 120
                width: parent.width - x - 96
                height: parent.height
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width; height: 4; radius: 2
                  color: root.tint(0.14)
                  Rectangle {
                    width: parent.width * glassRow.value / glassRow.modelData.max
                    height: parent.height; radius: 2
                    color: Commons.Color.accent
                  }
                }
                Rectangle {
                  x: glassGroove.width * glassRow.value / glassRow.modelData.max - width / 2
                  anchors.verticalCenter: parent.verticalCenter
                  width: 14; height: 14; radius: 7
                  color: root.ink
                }
                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -4
                  cursorShape: Qt.PointingHandCursor
                  function pick(mouse) {
                    root.setGlassLevel(glassRow.modelData.key, Math.max(0, Math.min(1, (mouse.x - 4) / glassGroove.width)) * glassRow.modelData.max)
                  }
                  onPressed: function(mouse) { pick(mouse) }
                  onPositionChanged: function(mouse) { if (pressed) pick(mouse) }
                }
              }
              Label {
                x: glassGroove.x + glassGroove.width + 14
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                opacity: 0.62
                text: Math.round(glassRow.value) + "%"
              }
            }
          }
        }
      }

      // About.
      Column {
        visible: root.tab === "about"
        x: sidebar.width + 28
        y: 22
        width: parent.width - x - 40
        spacing: 10
        Label {
          text: strings.t("tab.about")
          font.pixelSize: root.px(15)
          font.weight: Font.DemiBold
        }
        Label {
          width: parent.width
          wrapMode: Text.Wrap
          opacity: 0.75
          lineHeight: 1.2
          text: strings.t("about.body").arg(root.settingsPath).arg(root.builtPath)
        }
      }

      // Status and actions.
      Item {
        id: footer
        visible: root.tab === "appearance"
        x: sidebar.width + 28
        width: parent.width - x - 20
        height: 52
        anchors.bottom: parent.bottom

        Label {
          anchors.left: parent.left
          anchors.right: actions.left
          anchors.rightMargin: 12
          anchors.verticalCenter: parent.verticalCenter
          elide: Text.ElideRight
          opacity: 0.6
          text: !root.available ? strings.t("status.unavailable")
            : !root.installed ? strings.t("status.notInstalled")
            : root.status === "applying" ? strings.t("status.applying")
            : root.status === "failed" ? strings.t("status.failed").arg(root.failure)
            : root.dirty ? strings.t("status.pending")
            : root.status === "applied" ? strings.t("status.applied") : ""
        }
        Row {
          id: actions
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8
          ActionButton {
            label: strings.t("reset")
            active: !applying.running && (root.pendingAccent !== root.defaultAccent || root.pendingPalette !== "default")
            onActivated: root.reset()
          }
          ActionButton {
            label: strings.t("apply")
            primary: true
            active: root.available && root.installed && root.dirty && !applying.running
            onActivated: root.apply()
          }
        }
      }
    }
  }

}
