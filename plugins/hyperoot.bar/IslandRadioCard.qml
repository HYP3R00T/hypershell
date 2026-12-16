import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.Commons
import qs.Commons as Commons

// The Wi-Fi or Bluetooth list the hover island grows into: a title with an
// on/off switch, then the networks or devices. Wi-Fi: connected first, saved
// next, then by signal; a click joins, asking for a password when the
// network needs one. Bluetooth: connected, paired, then devices found while
// the card is open; a click connects, pairs or disconnects. Hover a saved
// network or paired device for Forget. Actions go through Omarchy's own
// omarchy-network-wifi and omarchy-bluetooth commands.
Item {
  id: card

  property var notch: null
  property string kind: "wifi"   // "wifi" or "bluetooth"
  property bool open: false
  signal closeRequested()
  signal moreRequested()

  readonly property int rowHeight: 34
  readonly property int maxRows: 6
  readonly property int headerHeight: 40
  readonly property bool isWifi: kind === "wifi"

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------ Wi-Fi state
  readonly property var netDevices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: netDevices.find(function(d) { return d && d.type === DeviceType.Wifi && d.connected })
    || netDevices.find(function(d) { return d && d.type === DeviceType.Wifi }) || null
  readonly property bool wifiOn: Networking.wifiEnabled === true
  readonly property var wifiRows: {
    var list = wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
    var seen = {}
    var rows = []
    for (var i = 0; i < list.length; i++) {
      var n = list[i]
      if (!n || !n.name || seen[n.name]) continue
      seen[n.name] = true
      rows.push(n)
    }
    rows.sort(function(a, b) {
      if (a.connected !== b.connected) return a.connected ? -1 : 1
      if (a.known !== b.known) return a.known ? -1 : 1
      return (b.signalStrength || 0) - (a.signalStrength || 0)
    })
    return rows
  }

  // ------------------------------------------------------------ Bluetooth state
  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool btOn: !!adapter && adapter.enabled === true
  readonly property var btRows: {
    var list = Bluetooth.devices ? Bluetooth.devices.values : []
    var rows = []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d || !d.address) continue
      var known = d.paired || d.bonded || d.trusted
      if (!known && !d.connected && !d.name) continue
      rows.push(d)
    }
    function rank(d) { return d.connected ? 0 : (d.paired || d.bonded || d.trusted) ? 1 : 2 }
    rows.sort(function(a, b) {
      var r = rank(a) - rank(b)
      return r !== 0 ? r : String(a.name || a.address).localeCompare(String(b.name || b.address))
    })
    return rows
  }

  readonly property bool radioOn: isWifi ? wifiOn : btOn
  readonly property var rows: !radioOn ? [] : isWifi ? wifiRows : btRows

  // Scan while the card is open, and hand the radio back afterwards.
  property var scannedDevice: null
  property bool discoveryOurs: false
  function updateScanning() {
    var wantWifi = open && isWifi && wifiOn ? wifiDevice : null
    if (scannedDevice && scannedDevice !== wantWifi) { scannedDevice.scannerEnabled = false; scannedDevice = null }
    if (wantWifi && !wantWifi.scannerEnabled) { wantWifi.scannerEnabled = true; scannedDevice = wantWifi }
    var wantBt = open && !isWifi && btOn
    if (wantBt && adapter && !adapter.discovering) { adapter.discovering = true; discoveryOurs = true }
    if (!wantBt && discoveryOurs) { if (adapter) adapter.discovering = false; discoveryOurs = false }
  }
  onOpenChanged: { if (!open) { passwordFor = ""; failedFor = "" } updateScanning() }
  onKindChanged: { passwordFor = ""; failedFor = ""; updateScanning() }
  onWifiOnChanged: updateScanning()
  onBtOnChanged: updateScanning()
  onWifiDeviceChanged: updateScanning()
  Component.onDestruction: { open = false; updateScanning() }

  // ------------------------------------------------------------ actions
  property string busyKey: ""
  property string passwordFor: ""
  property string failedFor: ""

  function toggleRadio() {
    if (isWifi) Quickshell.execDetached(["omarchy-network-wifi", wifiOn ? "off" : "on"])
    else Quickshell.execDetached(["omarchy-bluetooth", btOn ? "off" : "on"])
  }

  function needsPassword(n) {
    return !n.known && n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe
  }

  function activate(item) {
    if (!item) return
    if (isWifi) {
      if (item.connected) {
        runWifi(item.name, wifiDevice && wifiDevice.name
          ? ["omarchy-network-wifi", "disconnect", "--", wifiDevice.name]
          : ["omarchy-network-wifi", "disconnect"], "")
      } else if (needsPassword(item)) {
        passwordFor = passwordFor === item.name ? "" : item.name
        failedFor = ""
      } else {
        runWifi(item.name, connectCommand(item.name, false), "")
      }
    } else {
      var cmd = item.connected ? "disconnect" : (item.paired || item.bonded || item.trusted) ? "connect" : "pair"
      busyKey = item.address
      busyClear.restart()
      Quickshell.execDetached(["omarchy-bluetooth", cmd, "--", item.address])
    }
  }

  function forget(item) {
    if (!item) return
    if (isWifi) runWifi(item.name, ["omarchy-network-wifi", "forget", "--ssid", "--", item.name], "")
    else {
      busyKey = item.address
      busyClear.restart()
      Quickshell.execDetached(["omarchy-bluetooth", "forget", "--", item.address])
    }
  }

  function connectCommand(ssid, withPassword) {
    var cmd = ["omarchy-network-wifi", "connect"]
    if (withPassword) cmd.push("--password-stdin")
    if (wifiDevice && wifiDevice.name) { cmd.push("--interface"); cmd.push(wifiDevice.name) }
    cmd.push("--")
    cmd.push(ssid)
    return cmd
  }

  function join(ssid, password) {
    if (password === "") return
    runWifi(ssid, connectCommand(ssid, true), password)
  }

  // The password travels over stdin, never on the command line.
  function runWifi(ssid, command, secret) {
    if (wifiAction.running) return
    busyKey = ssid
    failedFor = ""
    wifiAction.target = ssid
    wifiAction.secret = secret
    wifiAction.command = command
    wifiAction.running = true
  }
  Process {
    id: wifiAction
    property string target: ""
    property string secret: ""
    stdinEnabled: true
    onStarted: {
      if (secret !== "") write(secret + "\n")
      secret = ""
    }
    onExited: function(code) {
      var hadPassword = card.passwordFor === target
      card.busyKey = ""
      if (code === 0) { card.passwordFor = ""; card.failedFor = "" }
      else if (hadPassword) card.failedFor = target
    }
  }
  Timer { id: busyClear; interval: 4000; onTriggered: card.busyKey = "" }

  // ------------------------------------------------------------ size
  readonly property int listRows: Math.max(1, Math.min(maxRows, rows.length))
  readonly property real passwordExtra: passwordFor !== "" ? 40 : 0
  readonly property real targetHeight: headerHeight + listRows * rowHeight + passwordExtra + 8

  // ------------------------------------------------------------ parts
  component Label: Text {
    textFormat: Text.PlainText
    color: card.notch.ink
    font.family: card.notch.iconFont
    font.pixelSize: card.notch.px(11)
    elide: Text.ElideRight
    maximumLineCount: 1
    verticalAlignment: Text.AlignVCenter
  }

  Keys.onEscapePressed: {
    if (passwordFor !== "") passwordFor = ""
    else closeRequested()
  }

  // Title, a "more" link to the full panel, and the switch.
  Item {
    id: header
    width: parent.width
    height: card.headerHeight
    Label {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: card.isWifi ? strings.t("island.wifi") : strings.t("island.bluetooth")
      font.pixelSize: card.notch.px(13)
      font.weight: Font.DemiBold
    }
    Row {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 10
      Label {
        anchors.verticalCenter: parent.verticalCenter
        text: strings.t("island.more")
        color: moreArea.containsMouse ? card.notch.ink : card.notch.muted
        font.pixelSize: card.notch.px(10)
        MouseArea {
          id: moreArea
          anchors.fill: parent
          anchors.margins: -4
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: card.moreRequested()
        }
      }
      // The switch: a pill with a knob, the knob right and filled when on.
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 18
        radius: 9
        color: card.radioOn ? card.notch.ink : "transparent"
        border.width: 1
        border.color: card.radioOn ? card.notch.ink : Util.alpha(card.notch.ink, 0.35)
        Behavior on color { ColorAnimation { duration: Style.duration(140) } }
        Rectangle {
          width: 12
          height: 12
          radius: 6
          anchors.verticalCenter: parent.verticalCenter
          x: card.radioOn ? parent.width - width - 3 : 3
          color: card.radioOn ? card.notch.fillColor : Util.alpha(card.notch.ink, 0.6)
          Behavior on x { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: card.toggleRadio()
        }
      }
    }
  }

  Flickable {
    id: list
    y: card.headerHeight
    width: parent.width
    height: card.listRows * card.rowHeight + card.passwordExtra
    contentHeight: column.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    Label {
      visible: card.rows.length === 0
      width: list.width
      height: card.rowHeight
      color: card.notch.muted
      text: !card.radioOn
        ? (card.isWifi ? strings.t("island.wifiOff") : strings.t("island.btOff"))
        : (card.isWifi ? strings.t("island.noNetworks") : strings.t("island.noDevices"))
    }

    Column {
      id: column
      width: list.width
      Repeater {
        model: card.rows
        Item {
          id: row
          required property var modelData
          readonly property string key: card.isWifi ? String(modelData.name) : String(modelData.address)
          readonly property bool connected: modelData.connected === true
          readonly property bool known: card.isWifi ? modelData.known === true
            : (modelData.paired || modelData.bonded || modelData.trusted) === true
          readonly property bool asking: card.isWifi && card.passwordFor === key
          readonly property bool busy: card.busyKey === key
          width: column.width
          height: card.rowHeight + (asking ? 40 : 0)

          Rectangle {
            width: parent.width
            height: card.rowHeight
            radius: 8
            color: rowArea.containsMouse ? card.notch.wash : "transparent"
          }
          MouseArea {
            id: rowArea
            width: parent.width
            height: card.rowHeight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: card.activate(row.modelData)
          }
          Label {
            id: glyph
            x: 8
            width: 20
            height: card.rowHeight
            horizontalAlignment: Text.AlignHCenter
            color: row.connected ? card.notch.accent : card.notch.ink
            font.pixelSize: card.notch.px(14)
            text: {
              if (!card.isWifi) return row.modelData.batteryAvailable ? "󰥉" : "󰂯"
              var s = Math.round((row.modelData.signalStrength || 0) * 100)
              return s >= 60 ? "󰤨" : s >= 50 ? "󰤥" : s >= 40 ? "󰤢" : s >= 15 ? "󰤟" : "󰤯"
            }
          }
          Label {
            anchors.left: glyph.right
            anchors.leftMargin: 8
            anchors.right: trailing.left
            anchors.rightMargin: 8
            height: card.rowHeight
            text: card.isWifi ? String(row.modelData.name)
              : String(row.modelData.name || row.modelData.deviceName || row.modelData.address)
            font.weight: row.connected ? Font.DemiBold : Font.Normal
          }
          Row {
            id: trailing
            anchors.right: parent.right
            anchors.rightMargin: 8
            height: card.rowHeight
            spacing: 8
            Label {
              height: parent.height
              color: card.notch.muted
              font.pixelSize: card.notch.px(10)
              visible: text !== ""
              text: {
                if (row.busy) return strings.t("island.working")
                if (card.failedFor === row.key) return strings.t("island.wrongPassword")
                if (rowArea.containsMouse && row.known && !row.connected) return ""
                if (row.connected) {
                  if (!card.isWifi && row.modelData.batteryAvailable)
                    return Commons.I18n.formatNumber(Math.round(row.modelData.battery * 100)) + "%"
                  return strings.t("island.connected")
                }
                if (row.known) return card.isWifi ? strings.t("island.saved") : strings.t("island.paired")
                return ""
              }
            }
            Label {
              height: parent.height
              visible: card.isWifi && card.needsPassword(row.modelData)
              text: "󰌾"
              color: card.notch.muted
              font.pixelSize: card.notch.px(11)
            }
            Label {
              height: parent.height
              visible: rowArea.containsMouse && row.known && !row.connected && !row.busy || forgetArea.containsMouse
              text: strings.t("island.forget")
              color: forgetArea.containsMouse ? card.notch.ink : card.notch.muted
              font.pixelSize: card.notch.px(10)
              MouseArea {
                id: forgetArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.forget(row.modelData)
              }
            }
          }

          // Password for a locked network: Enter or Join connects.
          Item {
            visible: row.asking
            y: card.rowHeight
            width: parent.width
            height: 40
            Rectangle {
              id: field
              x: 36
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width - x - joinButton.width - 16
              height: 28
              radius: 7
              color: card.notch.tile
              border.width: 1
              border.color: passwordInput.activeFocus ? Util.alpha(card.notch.ink, 0.4) : Util.alpha(card.notch.ink, 0.15)
              TextInput {
                id: passwordInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: card.notch.ink
                font.family: card.notch.iconFont
                font.pixelSize: card.notch.px(11)
                clip: true
                onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                Keys.onReturnPressed: card.join(row.key, text)
                Keys.onEnterPressed: card.join(row.key, text)
                Keys.onEscapePressed: card.passwordFor = ""
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: passwordInput.text === ""
                  text: strings.t("island.password")
                  color: card.notch.muted
                  font: passwordInput.font
                }
              }
            }
            Rectangle {
              id: joinButton
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              width: 56
              height: 28
              radius: 14
              color: joinArea.containsMouse ? card.notch.ink : Util.alpha(card.notch.ink, 0.85)
              Label {
                anchors.centerIn: parent
                text: strings.t("island.join")
                color: card.notch.fillColor
                font.weight: Font.DemiBold
              }
              MouseArea {
                id: joinArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.join(row.key, passwordInput.text)
              }
            }
          }
        }
      }
    }
  }
}
