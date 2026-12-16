import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "NotchModel.js" as NotchModel
import "ThemeConfig.js" as ThemeConfig

// A notch hanging from the top edge of the screen frame. Compact, it shows
// the time and a few status glyphs; under the pointer it grows into an island
// with media controls, connection and volume tiles, and the latest
// notifications. It owns no state of its own: everything is read from
// Quickshell's services and Omarchy's notification history, and every tile
// opens Omarchy's own panel. Off unless the active theme ships a
// hypershell.toml with an enabled [notch] section.
Item {
  id: root

  property var shell: null
  property var manifest: null

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------ theme opt-in
  readonly property string themePath: Commons.Color.currentThemePath
  readonly property string stateHome: {
    var xdg = Quickshell.env("XDG_STATE_HOME")
    return xdg ? xdg : Quickshell.env("HOME") + "/.local/state"
  }

  WatchedFile {
    id: configFile
    path: root.themePath + "/hypershell.toml"
  }

  Connections {
    target: Commons.Color
    function onBackgroundChanged() { configFile.reread() }
  }

  readonly property var config: ThemeConfig.parse(configFile.text)
  readonly property var frameConfig: ThemeConfig.section(config, "frame")
  readonly property var notchConfig: ThemeConfig.section(config, "notch")
  readonly property bool notchOn: ThemeConfig.enabled(notchConfig)
  // The notch hangs from the frame's inner edge, or from the screen edge when
  // the theme has no frame.
  readonly property int frameThickness: ThemeConfig.enabled(frameConfig)
    ? Math.round(ThemeConfig.number(frameConfig, "thickness", 8, 0, 64)) : 0
  readonly property int compactWidth: Math.round(ThemeConfig.number(notchConfig, "width", 200, 120, 600))
  // Total height from the screen edge. Cinder keeps it within frame plus
  // gaps_out, so the compact notch never covers a window.
  readonly property int compactHeight: Math.max(frameThickness + 12,
    Math.round(ThemeConfig.number(notchConfig, "height", 24, 12, 64)))
  readonly property int expandedWidth: Math.round(ThemeConfig.number(notchConfig, "expanded-width", 480, 280, 800))

  // The island uses the frame's colour and Omarchy's corner radius.
  readonly property color fillColor: Commons.Color.bar.background
  readonly property color textColor: Commons.Color.bar.text
  readonly property color dimText: Util.alpha(Commons.Color.bar.text, 0.62)
  readonly property color wash: Util.alpha(Commons.Color.bar.text, 0.06)
  readonly property color washHover: Util.alpha(Commons.Color.bar.text, 0.12)
  readonly property int shoulder: Math.max(4, Math.min(10, Style.cornerRadius))
  readonly property int pad: Style.space(14)

  // The screen the island was opened on over IPC, for a keybinding.
  property string summonedScreen: ""
  Timer {
    id: summonTimer
    interval: 6000
    onTriggered: root.summonedScreen = ""
  }
  ShellIpc {
    target: "hyperoot.notch"
    function open(): string {
      var monitor = Hyprland.focusedMonitor
      root.summonedScreen = monitor ? String(monitor.name) : ""
      summonTimer.restart()
      return root.summonedScreen !== "" ? "ok" : "no screen"
    }
    function close(): string { root.summonedScreen = ""; return "ok" }
    function toggle(): string { return root.summonedScreen !== "" ? close() : open() }
  }

  function openPanel(id) {
    Quickshell.execDetached(["omarchy-shell", "shell", "toggle", id, "{}"])
  }

  // ------------------------------------------------------------ live state
  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  readonly property string timeText: clock.date.toLocaleTimeString(root.locale, Locale.ShortFormat)
  readonly property string dateText: clock.date.toLocaleDateString(root.locale, "dddd d MMMM")

  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var player: {
    var list = root.players
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].isPlaying) return list[i]
    for (var j = 0; j < list.length; j++) if (list[j] && (list[j].trackTitle || list[j].trackArtist)) return list[j]
    return null
  }

  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }
  readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
  readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
  function nudgeVolume(delta) {
    if (!sink || !sink.audio) return
    sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + delta))
  }

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool bluetoothOn: !!adapter && adapter.enabled
  readonly property int bluetoothConnected: {
    var list = Bluetooth.devices ? Bluetooth.devices.values : []
    var n = 0
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].connected) n++
    return n
  }

  readonly property var netDevices: Networking.devices ? Networking.devices.values : []
  function findDevice(type) {
    for (var i = 0; i < netDevices.length; i++) if (netDevices[i] && netDevices[i].type === type) return netDevices[i]
    return null
  }
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property var wiredDevice: findDevice(DeviceType.Wired)
  readonly property var wifiNetwork: {
    var nets = wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
    for (var i = 0; i < nets.length; i++) if (nets[i] && nets[i].connected) return nets[i]
    return null
  }
  readonly property string netKind: wiredDevice && wiredDevice.connected ? "ethernet" : (wifiNetwork ? "wifi" : "")
  readonly property int wifiStrength: wifiNetwork ? Math.round((wifiNetwork.signalStrength || 0) * 100) : 0
  readonly property string netLabel: netKind === "ethernet" ? strings.t("ethernet")
    : (netKind === "wifi" ? String(wifiNetwork.name || strings.t("wifi")) : strings.t("wifi"))
  readonly property string netDetail: netKind === "ethernet" ? strings.t("ethernet.connected")
    : (netKind === "wifi" ? strings.t("wifi") : (Networking.wifiEnabled ? strings.t("wifi.disconnected") : strings.t("wifi.off")))

  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!battery && battery.isLaptopBattery === true
  readonly property bool charging: hasBattery && !UPower.onBattery

  WatchedFile {
    id: historyFile
    path: root.stateHome + "/omarchy/notifications/history.json"
  }
  readonly property var notifications: NotchModel.recentNotifications(historyFile.text, 3)

  // Hyprland reports a window's fullscreen mode only through IPC objects,
  // which are refreshed on demand.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? event.name : ""
      if (name === "fullscreen" || name === "activewindowv2" || name === "workspacev2" || name === "closewindow")
        Hyprland.refreshToplevels()
    }
  }

  // ------------------------------------------------------------ components
  component Label: Text {
    textFormat: Text.PlainText
    color: root.textColor
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
    maximumLineCount: 1
  }

  component Glyph: Text {
    textFormat: Text.PlainText
    color: root.textColor
    font.family: Style.font.family
    font.pixelSize: Style.font.icon
  }

  component IconButton: Item {
    id: iconButton
    property string glyph: ""
    property bool enabledState: true
    signal clicked()
    implicitWidth: Style.space(30)
    implicitHeight: Style.space(30)
    opacity: enabledState ? 1 : 0.35
    Rectangle {
      anchors.fill: parent
      radius: height / 2
      color: buttonArea.containsMouse && iconButton.enabledState ? root.washHover : "transparent"
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    }
    Glyph {
      anchors.centerIn: parent
      text: iconButton.glyph
      font.pixelSize: Style.font.iconLarge
    }
    MouseArea {
      id: buttonArea
      anchors.fill: parent
      hoverEnabled: true
      enabled: iconButton.enabledState
      cursorShape: Qt.PointingHandCursor
      onClicked: iconButton.clicked()
    }
  }

  component Tile: Rectangle {
    id: tile
    property string glyph: ""
    property string title: ""
    property string detail: ""
    property bool lit: false
    signal clicked()
    signal wheel(int delta)
    radius: Style.cornerRadius
    color: tileArea.containsMouse ? root.washHover : root.wash
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    implicitHeight: Style.space(56)

    Row {
      anchors.fill: parent
      anchors.leftMargin: Style.space(12)
      anchors.rightMargin: Style.space(10)
      spacing: Style.space(10)
      Glyph {
        anchors.verticalCenter: parent.verticalCenter
        text: tile.glyph
        font.pixelSize: Style.font.iconLarge
        color: tile.lit ? Commons.Color.accent : root.textColor
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - Style.space(40)
        Label { width: parent.width; text: tile.title; font.bold: true }
        Label { width: parent.width; text: tile.detail; color: root.dimText; font.pixelSize: Style.font.bodySmall }
      }
    }
    MouseArea {
      id: tileArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: tile.clicked()
      onWheel: function(event) { tile.wheel(event.angleDelta.y) }
    }
  }

  // A concave corner joining the notch to the edge it hangs from.
  component Shoulder: Canvas {
    id: shoulderCanvas
    property bool leftSide: true
    property color fill: root.fillColor
    onFillChanged: requestPaint()
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var s = width
      ctx.fillStyle = fill
      ctx.beginPath()
      if (leftSide) {
        ctx.moveTo(0, 0)
        ctx.lineTo(s, 0)
        ctx.lineTo(s, s)
        ctx.arc(0, s, s, 0, -Math.PI / 2, true)
      } else {
        ctx.moveTo(s, 0)
        ctx.lineTo(0, 0)
        ctx.lineTo(0, s)
        ctx.arc(s, s, s, Math.PI, Math.PI * 1.5, false)
      }
      ctx.closePath()
      ctx.fill()
    }
  }

  // ------------------------------------------------------------ windows
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: window
      required property var modelData
      screen: modelData

      // Open while the pointer is on it, or while summoned over IPC on this
      // screen (until the pointer has been and gone, or a few seconds pass).
      property bool hoverOpen: false
      readonly property bool expanded: hoverOpen || root.summonedScreen === screen.name
      readonly property var monitor: Hyprland.monitorFor(screen)
      readonly property bool underFullscreen: {
        var workspace = monitor ? monitor.activeWorkspace : null
        var ipc = monitor ? monitor.lastIpcObject : null
        if (!workspace || !ipc) return false
        return NotchModel.fullscreenOn(Hyprland.toplevels.values, workspace.id, workspace.hasFullscreen,
          { x: ipc.x, y: ipc.y, width: screen.width, height: screen.height })
      }

      visible: root.notchOn && !underFullscreen
      color: "transparent"
      surfaceFormat.opaque: false
      WlrLayershell.namespace: "hyperoot-notch"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      anchors.top: true
      implicitWidth: root.expandedWidth + 2 * root.shoulder
      implicitHeight: root.frameThickness + Style.space(420)

      // Only the notch itself takes the pointer; the rest of the window lets
      // clicks through to whatever is underneath.
      mask: Region { item: shape }

      function collapse() {
        hoverOpen = false
        if (root.summonedScreen === screen.name) root.summonedScreen = ""
      }

      Timer {
        id: collapseTimer
        interval: 220
        onTriggered: window.collapse()
      }

      Item {
        id: shape
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: body.width + 2 * root.shoulder
        height: root.frameThickness + body.height

        HoverHandler {
          onHoveredChanged: {
            if (hovered) {
              collapseTimer.stop()
              window.hoverOpen = true
            } else {
              collapseTimer.restart()
            }
          }
        }

        Shoulder {
          leftSide: true
          x: 0
          y: root.frameThickness
          width: root.shoulder
          height: root.shoulder
        }
        Shoulder {
          leftSide: false
          x: shape.width - root.shoulder
          y: root.frameThickness
          width: root.shoulder
          height: root.shoulder
        }

        Rectangle {
          id: body
          x: root.shoulder
          y: root.frameThickness
          color: root.fillColor
          readonly property int compactBodyHeight: root.compactHeight - root.frameThickness
          width: window.expanded ? root.expandedWidth : root.compactWidth
          height: window.expanded ? expandedContent.implicitHeight + 2 * root.pad : compactBodyHeight
          topLeftRadius: 0
          topRightRadius: 0
          bottomLeftRadius: window.expanded ? Style.cornerRadius + Style.space(6) : Math.min(Style.cornerRadius, compactBodyHeight)
          bottomRightRadius: bottomLeftRadius
          clip: true

          Behavior on width {
            NumberAnimation {
              duration: Style.duration(window.expanded ? 220 : 160)
              easing.type: Easing.Bezier
              easing.bezierCurve: Style.easeOut
            }
          }
          Behavior on height {
            NumberAnimation {
              duration: Style.duration(window.expanded ? 220 : 160)
              easing.type: Easing.Bezier
              easing.bezierCurve: Style.easeOut
            }
          }

          // Compact: time between connection and audio, battery last.
          Row {
            id: compactRow
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((body.compactBodyHeight - height) / 2) - 1
            spacing: Style.space(10)
            opacity: window.expanded ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Style.duration(window.expanded ? 90 : 160) } }

            Glyph {
              anchors.verticalCenter: parent.verticalCenter
              text: NotchModel.networkGlyph(root.netKind, root.wifiStrength)
              font.pixelSize: Style.font.iconSmall
            }
            Glyph {
              anchors.verticalCenter: parent.verticalCenter
              text: NotchModel.volumeGlyph(root.volume, root.muted)
              font.pixelSize: Style.font.iconSmall
            }
            Label {
              anchors.verticalCenter: parent.verticalCenter
              text: root.timeText
              font.bold: true
            }
            Glyph {
              anchors.verticalCenter: parent.verticalCenter
              visible: root.player !== null && root.player.isPlaying
              text: NotchModel.GLYPH.music
              color: Commons.Color.accent
              font.pixelSize: Style.font.iconSmall
            }
            Glyph {
              anchors.verticalCenter: parent.verticalCenter
              visible: root.hasBattery
              text: NotchModel.batteryGlyph(root.battery ? root.battery.percentage : 0, root.charging)
              font.pixelSize: Style.font.iconSmall
            }
          }

          // Expanded island.
          Column {
            id: expandedContent
            x: root.pad
            y: root.pad
            width: root.expandedWidth - 2 * root.pad
            spacing: Style.space(12)
            opacity: window.expanded ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
              NumberAnimation { duration: Style.duration(window.expanded ? 180 : 80); easing.type: Easing.OutCubic }
            }

            // Time and date, with the battery level when there is one.
            Item {
              width: parent.width
              height: Math.max(timeLabel.implicitHeight, Style.space(30))
              Label {
                id: timeLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.timeText
                font.pixelSize: Style.font.display
                font.bold: true
              }
              Label {
                anchors.left: timeLabel.right
                anchors.leftMargin: Style.space(12)
                anchors.right: batteryRow.left
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: root.dateText
                color: root.dimText
              }
              Row {
                id: batteryRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(6)
                visible: root.hasBattery
                Glyph { text: NotchModel.batteryGlyph(root.battery ? root.battery.percentage : 0, root.charging) }
                Label {
                  text: strings.t("battery.percent").arg(Commons.I18n.formatNumber(Math.round((root.battery ? root.battery.percentage : 0) * 100)))
                  color: root.dimText
                }
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openPanel("omarchy.clock")
              }
            }

            // Now playing.
            Rectangle {
              width: parent.width
              height: Style.space(56)
              radius: Style.cornerRadius
              color: root.wash
              visible: root.player !== null
              Row {
                anchors.fill: parent
                anchors.leftMargin: Style.space(12)
                anchors.rightMargin: Style.space(6)
                spacing: Style.space(10)
                Glyph {
                  anchors.verticalCenter: parent.verticalCenter
                  text: NotchModel.GLYPH.music
                  color: Commons.Color.accent
                  font.pixelSize: Style.font.iconLarge
                }
                Column {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width - Style.space(40) - mediaButtons.width
                  Label {
                    width: parent.width
                    font.bold: true
                    text: root.player ? (root.player.trackTitle || root.player.identity || strings.t("media.unknown")) : ""
                  }
                  Label {
                    width: parent.width
                    color: root.dimText
                    font.pixelSize: Style.font.bodySmall
                    text: root.player ? (root.player.trackArtist || root.player.identity || "") : ""
                  }
                }
                Row {
                  id: mediaButtons
                  anchors.verticalCenter: parent.verticalCenter
                  IconButton {
                    glyph: NotchModel.GLYPH.previous
                    enabledState: !!root.player && root.player.canGoPrevious
                    onClicked: root.player.previous()
                  }
                  IconButton {
                    glyph: root.player && root.player.isPlaying ? NotchModel.GLYPH.pause : NotchModel.GLYPH.play
                    enabledState: !!root.player && root.player.canTogglePlaying
                    onClicked: root.player.togglePlaying()
                  }
                  IconButton {
                    glyph: NotchModel.GLYPH.next
                    enabledState: !!root.player && root.player.canGoNext
                    onClicked: root.player.next()
                  }
                }
              }
            }

            // Connections and volume. Each opens Omarchy's own panel.
            Row {
              width: parent.width
              spacing: Style.space(8)
              readonly property real tileWidth: (width - 2 * spacing) / 3
              Tile {
                width: parent.tileWidth
                glyph: NotchModel.networkGlyph(root.netKind, root.wifiStrength)
                title: root.netLabel
                detail: root.netDetail
                lit: root.netKind !== ""
                onClicked: { window.collapse(); root.openPanel("omarchy.network") }
              }
              Tile {
                width: parent.tileWidth
                glyph: NotchModel.bluetoothGlyph(root.bluetoothOn, root.bluetoothConnected)
                title: strings.t("bluetooth")
                detail: !root.bluetoothOn ? strings.t("bluetooth.off")
                  : (root.bluetoothConnected > 0
                    ? strings.tn("bluetooth.connected", root.bluetoothConnected).arg(Commons.I18n.formatNumber(root.bluetoothConnected))
                    : strings.t("bluetooth.on"))
                lit: root.bluetoothOn
                onClicked: { window.collapse(); root.openPanel("omarchy.bluetooth") }
              }
              Tile {
                width: parent.tileWidth
                glyph: NotchModel.volumeGlyph(root.volume, root.muted)
                title: strings.t("volume")
                detail: root.muted ? strings.t("volume.muted")
                  : strings.t("volume.percent").arg(Commons.I18n.formatNumber(Math.round(root.volume * 100)))
                lit: !root.muted && root.volume > 0
                onClicked: { window.collapse(); root.openPanel("omarchy.audio") }
                onWheel: function(delta) { root.nudgeVolume(delta > 0 ? 0.05 : -0.05) }
              }
            }

            // Latest notifications, read-only from Omarchy's history.
            Column {
              width: parent.width
              spacing: Style.space(6)
              Row {
                spacing: Style.space(6)
                Glyph { text: NotchModel.GLYPH.bell; color: root.dimText; font.pixelSize: Style.font.iconSmall }
                Label { text: strings.t("notifications"); color: root.dimText; font.pixelSize: Style.font.bodySmall }
              }
              Label {
                visible: root.notifications.length === 0
                text: strings.t("notifications.empty")
                color: root.dimText
              }
              Repeater {
                model: root.notifications
                Rectangle {
                  required property var modelData
                  width: parent.width
                  height: noteColumn.implicitHeight + Style.space(14)
                  radius: Style.cornerRadius
                  color: root.wash
                  Column {
                    id: noteColumn
                    x: Style.space(12)
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - Style.space(24)
                    spacing: Style.space(2)
                    Label {
                      width: parent.width
                      font.bold: true
                      text: modelData.app !== "" ? modelData.app + " · " + modelData.summary : modelData.summary
                    }
                    Label {
                      width: parent.width
                      visible: modelData.body !== ""
                      text: modelData.body
                      color: root.dimText
                      font.pixelSize: Style.font.bodySmall
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
