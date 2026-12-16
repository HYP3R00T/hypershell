import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// The power card the hover island grows into: Lock, Suspend (when Omarchy
// allows sleep), Log out, Restart and Shut down. The last three ask first
// ("Shut down?"); Enter or the button confirms, Escape or Cancel goes back.
// Every action is Omarchy's own command, as its System menu runs it.
Item {
  id: card

  property var notch: null
  property bool open: false
  signal closeRequested()

  readonly property int rowHeight: 34
  readonly property int headerHeight: 40

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  property bool canSuspend: false
  property string asking: ""   // the action id waiting for confirmation

  readonly property var actions: [
    { id: "lock", glyph: "󰌾", label: strings.t("power.lock"), command: ["omarchy-system-lock"], confirm: false },
    { id: "suspend", glyph: "󰒲", label: strings.t("power.suspend"), command: ["systemctl", "suspend"], confirm: false, when: "suspend" },
    { id: "logout", glyph: "󰍃", label: strings.t("power.logout"), command: ["omarchy-system", "logout"], confirm: true },
    { id: "reboot", glyph: "󰜉", label: strings.t("power.reboot"), command: ["omarchy-system", "reboot"], confirm: true },
    { id: "shutdown", glyph: "󰐥", label: strings.t("power.shutdown"), command: ["omarchy-system", "shutdown"], confirm: true }
  ]
  readonly property var rows: actions.filter(function(a) { return a.when !== "suspend" || card.canSuspend })
  readonly property var askingAction: rows.find(function(a) { return a.id === card.asking }) || null

  // Omarchy's menu shows Suspend only under this guard; ask once per open.
  Process {
    id: suspendProbe
    command: ["bash", "-c", "! omarchy-toggle-enabled suspend-off && ! omarchy-sleep-disabled"]
    onExited: function(code) { card.canSuspend = code === 0 }
  }
  onOpenChanged: {
    asking = ""
    if (open) suspendProbe.running = true
  }

  function run(action) {
    if (!action) return
    if (action.confirm && asking !== action.id) { asking = action.id; return }
    asking = ""
    closeRequested()
    Quickshell.execDetached(action.command)
  }
  function confirm() { if (askingAction) run(askingAction) }
  function back() {
    if (asking !== "") asking = ""
    else closeRequested()
  }

  readonly property real targetHeight: askingAction
    ? headerHeight + 52
    : headerHeight + rows.length * rowHeight + 8

  component Label: Text {
    textFormat: Text.PlainText
    color: card.notch.ink
    font.family: card.notch.iconFont
    font.pixelSize: card.notch.px(11)
    elide: Text.ElideRight
    maximumLineCount: 1
    verticalAlignment: Text.AlignVCenter
  }

  Label {
    width: parent.width
    height: card.headerHeight
    text: card.askingAction ? strings.t("power.ask." + card.askingAction.id) : strings.t("power.title")
    font.pixelSize: card.notch.px(13)
    font.weight: Font.DemiBold
  }

  // The list of actions.
  Column {
    y: card.headerHeight
    width: parent.width
    visible: !card.askingAction
    Repeater {
      model: card.rows
      Item {
        id: row
        required property var modelData
        width: parent.width
        height: card.rowHeight
        Rectangle {
          anchors.fill: parent
          radius: 8
          color: rowArea.containsMouse ? card.notch.wash : "transparent"
        }
        Label {
          id: glyph
          x: 8
          width: 20
          height: parent.height
          horizontalAlignment: Text.AlignHCenter
          text: row.modelData.glyph
          font.pixelSize: card.notch.px(14)
        }
        Label {
          anchors.left: glyph.right
          anchors.leftMargin: 8
          height: parent.height
          text: row.modelData.label
        }
        MouseArea {
          id: rowArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: card.run(row.modelData)
        }
      }
    }
  }

  // The question: Cancel on the left, the action on the right.
  Row {
    y: card.headerHeight + 6
    anchors.right: parent.right
    spacing: 8
    visible: !!card.askingAction
    Repeater {
      model: card.askingAction ? [
        { label: strings.t("power.cancel"), primary: false },
        { label: card.askingAction.label, primary: true }
      ] : []
      Rectangle {
        id: choice
        required property var modelData
        width: Math.max(84, choiceLabel.implicitWidth + 28)
        height: 32
        radius: 16
        color: modelData.primary
          ? (choiceArea.containsMouse ? card.notch.ink : Util.alpha(card.notch.ink, 0.85))
          : (choiceArea.containsMouse ? card.notch.wash : "transparent")
        border.width: modelData.primary ? 0 : 1
        border.color: Util.alpha(card.notch.ink, 0.3)
        Label {
          id: choiceLabel
          anchors.centerIn: parent
          text: choice.modelData.label
          color: choice.modelData.primary ? card.notch.fillColor : card.notch.ink
          font.weight: choice.modelData.primary ? Font.DemiBold : Font.Normal
        }
        MouseArea {
          id: choiceArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: choice.modelData.primary ? card.confirm() : card.back()
        }
      }
    }
  }
}
