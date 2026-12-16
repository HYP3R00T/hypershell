import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// The control centre's Settings page: Omarchy's window gaps and animation
// toggles, HypeShell's glass switch with its opacity and blur levels while
// it is on, HypeShell's keys as chips with
// Omarchy's full key list a click away, resetting the look, and the full
// HypeShell Settings window. Toggles go through Omarchy's own commands.
Item {
  id: page

  required property var notch
  property bool shown: false

  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  readonly property string applyScript: configHome + "/omarchy/plugins/hyperoot.settings/bin/apply-theme.sh"
  FileView { id: themeNameFile; path: Commons.Color.stateHome + "/omarchy/current/theme.name"; blockLoading: true; printErrors: false; watchChanges: true; onFileChanged: reload() }

  // Which of Omarchy's Hyprland toggles are on.
  property var flags: []
  onShownChanged: if (shown) flagRead.running = true
  Process {
    id: flagRead
    command: ["bash", "-c", "for f in window-no-gaps no-animations; do omarchy-hyprland-toggle-enabled $f && echo $f; done; true"]
    stdout: StdioCollector { onStreamFinished: page.flags = String(text).split("\n").filter(function(l) { return l !== "" }) }
  }
  function has(flag) { return flags.indexOf(flag) !== -1 }
  // Each switch shows the look being on, so the flag is its opposite.
  function flip(flag) {
    var on = has(flag)
    flags = on ? flags.filter(function(f) { return f !== flag }) : flags.concat([flag])
    Quickshell.execDetached(flag === "no-animations"
      ? ["omarchy-toggle-animations", on ? "on" : "off"]
      : ["omarchy-hyprland-toggle", flag, on ? "off" : "on"])
  }

  readonly property var switches: [
    { glyph: "󰕰", flag: "window-no-gaps", label: "Window gaps", note: "Space between windows and around them" },
    { glyph: "󰕇", flag: "no-animations", label: "Animations", note: "Windows and workspaces slide and fade" },
    { glyph: "󰖌", flag: "glass", label: "Glass", note: "See-through, blurred frame, bar and windows" }
  ]
  // Glass levels (glass.sh's [glass] keys in settings.toml): how solid the
  // glass is, and how strongly what is behind it is blurred.
  readonly property var glassLevels: [
    { key: "opacity", label: "Opacity", max: 100 },
    { key: "blur", label: "Blur", max: 100 }
  ]
  readonly property var keys: [
    { glyph: "󰀻", keys: "Super Space" },
    { glyph: "󰍜", keys: "Super Alt Space" },
    { glyph: "󰏘", keys: "Super Ctrl ↑ ↓" },
    { glyph: "󰸉", keys: "Super Ctrl Alt ← →" },
    { glyph: "󰒓", keys: "Super Ctrl /" },
    { glyph: "󰖌", keys: "Super Ctrl G" }
  ]

  component Glyph: Text {
    textFormat: Text.PlainText
    color: page.notch.ink
    font.family: page.notch.iconFont
    font.pixelSize: page.notch.px(15)
    verticalAlignment: Text.AlignVCenter
  }
  component Small: Text {
    textFormat: Text.PlainText
    color: page.notch.muted
    font.family: page.notch.iconFont
    font.pixelSize: page.notch.px(10)
    verticalAlignment: Text.AlignVCenter
  }
  component Button: Rectangle {
    id: button
    property string glyph: ""
    property string label: ""
    signal clicked()
    height: 34
    radius: 8
    color: buttonArea.containsMouse ? page.notch.hoverTile : page.notch.tile
    Accessible.role: Accessible.Button
    Accessible.name: label
    Row {
      anchors.centerIn: parent
      spacing: 8
      Glyph { text: button.glyph; height: 34 }
      Small { text: button.label; height: 34; color: page.notch.ink }
    }
    MouseArea {
      id: buttonArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: button.clicked()
    }
  }

  Flickable {
    anchors.fill: parent
    contentWidth: width
    contentHeight: column.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

    Column {
      id: column
      width: parent.width - 8
      spacing: 8

      // Window toggles: a row each, the switch on the right.
      Rectangle {
        width: parent.width
        height: switchColumn.implicitHeight + 8
        radius: 10
        color: page.notch.tile
        Column {
          id: switchColumn
          y: 4
          width: parent.width
          Repeater {
            model: page.switches
            Item {
              id: row
              required property var modelData
              readonly property bool on: modelData.flag === "glass" ? page.notch.bar.glassOn : !page.has(modelData.flag)
              width: switchColumn.width
              height: 42
              Accessible.role: Accessible.CheckBox
              Accessible.name: modelData.label
              Accessible.checked: on
              Glyph { x: 12; height: parent.height; text: row.modelData.glyph; color: page.notch.muted }
              Column {
                x: 40
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Small { text: row.modelData.label; color: page.notch.ink; font.pixelSize: page.notch.px(11) }
                Small { text: row.modelData.note; font.pixelSize: page.notch.px(9) }
              }
              Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 18; radius: 9
                color: row.on ? page.notch.accent : page.notch.track
                Behavior on color { ColorAnimation { duration: Style.duration(140) } }
                Rectangle {
                  x: row.on ? parent.width - width - 2 : 2
                  anchors.verticalCenter: parent.verticalCenter
                  width: 14; height: 14; radius: 7
                  color: page.notch.fillColor
                  Behavior on x { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
                }
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: row.modelData.flag === "glass" ? page.notch.bar.toggleGlass() : page.flip(row.modelData.flag)
              }
            }
          }
          // Glass levels, while glass is on.
          Repeater {
            model: page.notch.bar.glassOn ? page.glassLevels : []
            Item {
              id: level
              required property var modelData
              readonly property real value: page.notch.bar.glassLevel(modelData.key)
              width: switchColumn.width
              height: 30
              Accessible.role: Accessible.Slider
              Accessible.name: modelData.label
              Small { x: 40; width: 76; height: parent.height; text: level.modelData.label; color: page.notch.ink; font.pixelSize: page.notch.px(10) }
              Item {
                id: groove
                x: 120
                width: parent.width - x - 48
                height: parent.height
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width; height: 4; radius: 2
                  color: page.notch.track
                  Rectangle {
                    width: parent.width * level.value / level.modelData.max
                    height: parent.height; radius: 2
                    color: page.notch.accent
                  }
                }
                Rectangle {
                  x: groove.width * level.value / level.modelData.max - width / 2
                  anchors.verticalCenter: parent.verticalCenter
                  width: 12; height: 12; radius: 6
                  color: page.notch.ink
                }
                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -4
                  cursorShape: Qt.PointingHandCursor
                  function pick(mouse) {
                    var v = Math.max(0, Math.min(1, (mouse.x - 4) / groove.width)) * level.modelData.max
                    page.notch.bar.setGlassLevel(level.modelData.key, v)
                  }
                  onPressed: function(mouse) { pick(mouse) }
                  onPositionChanged: function(mouse) { if (pressed) pick(mouse) }
                }
              }
              Small {
                anchors.right: parent.right
                anchors.rightMargin: 12
                height: parent.height
                text: Math.round(level.value) + "%"
                font.pixelSize: page.notch.px(9)
              }
            }
          }
        }
      }

      // HypeShell's keys.
      Flow {
        width: parent.width
        spacing: 6
        Repeater {
          model: page.keys
          Rectangle {
            id: chip
            required property var modelData
            width: chipRow.implicitWidth + 16
            height: 28
            radius: 7
            color: "transparent"
            border.width: 1
            border.color: page.notch.track
            Row {
              id: chipRow
              anchors.centerIn: parent
              spacing: 6
              Glyph { text: chip.modelData.glyph; height: 28; font.pixelSize: page.notch.px(13); color: page.notch.muted }
              Small { text: chip.modelData.keys; height: 28 }
            }
          }
        }
      }

      Row {
        width: parent.width
        spacing: 6
        readonly property real third: (width - 2 * spacing) / 3
        Button {
          width: parent.third
          glyph: "󰌌"
          label: "Keys"
          onClicked: { page.notch.collapse(); Quickshell.execDetached(["omarchy-menu-keybindings"]) }
        }
        Button {
          width: parent.third
          glyph: "󰑓"
          label: "Reset look"
          onClicked: Quickshell.execDetached([page.applyScript, "--unset", "accent", "--unset", "palette", themeNameFile.text().trim()])
        }
        Button {
          width: parent.third
          glyph: "󰒓"
          label: "More"
          onClicked: page.notch.openSettings()
        }
      }
    }
  }
}
