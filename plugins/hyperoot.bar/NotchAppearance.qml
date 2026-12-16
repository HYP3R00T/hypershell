import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// The control centre's Appearance page: the theme's palettes, accent
// colours (with a hex field) and wallpapers, each a click away. The same
// mechanisms as the key switchers and HypeShell Settings: palettes and
// accents go through Settings' apply-theme.sh, wallpapers through its
// wallpapers.sh, which lists and remembers each palette's own set. A small
// chip shows each section's keys.
Item {
  id: page

  required property var notch
  property bool shown: false

  readonly property string stateHome: Commons.Color.stateHome
  readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  readonly property string applyScript: configHome + "/omarchy/plugins/hyperoot.settings/bin/apply-theme.sh"

  FileView { id: themeNameFile; path: page.stateHome + "/omarchy/current/theme.name"; blockLoading: true; printErrors: false; watchChanges: true; onFileChanged: reload() }
  readonly property string themeName: themeNameFile.text().trim()

  // ------------------------------------------------------------ palettes
  FileView {
    id: paletteIndex
    path: page.dataHome + "/hypershell/themes/" + page.themeName + "/palettes/index.json"
    blockLoading: true
    printErrors: false
  }
  FileView {
    id: settingsFile
    path: page.configHome + "/hypershell/settings.toml"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }
  readonly property var palettes: {
    var list = []
    try { list = JSON.parse(paletteIndex.text() || "[]") } catch (e) { list = [] }
    return Array.isArray(list) ? list.filter(function(p) {
      return p && /^[a-z0-9][a-z0-9-]*$/.test(String(p.id)) && Array.isArray(p.colors) && p.colors.length >= 5
    }).slice(0, 40) : []
  }
  function setting(key) {
    var lines = String(settingsFile.text() || "").split("\n")
    var inSection = false
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim()
      var header = line.match(/^\[([A-Za-z0-9_-]+)\]$/)
      if (header) { inSection = header[1] === themeName; continue }
      var kv = inSection ? line.match(/^([a-z_]+)\s*=\s*"([^"]*)"/) : null
      if (kv && kv[1] === key) return kv[2]
    }
    return ""
  }
  readonly property string currentPalette: setting("palette") || "default"
  readonly property string currentAccent: String(Commons.Color.accent).toLowerCase()

  readonly property var accents: ["#d6d6d6", "#d5a479", "#d6bb85", "#a0bf9d", "#8dbfba", "#98b5d3", "#b8a3cb", "#db9191"]

  function applyPalette(id) {
    var args = id === "default" ? ["--unset", "palette"] : ["--set", "palette=" + id]
    Quickshell.execDetached([applyScript].concat(args, ["--unset", "accent", themeName]))
    relist.restart()
  }
  // A new palette brings its own wallpapers; list them once it has applied.
  Timer { id: relist; interval: 2500; onTriggered: if (page.shown) wallpaperList.running = true }
  function applyAccent(hex) {
    if (!/^#[0-9a-f]{6}$/.test(hex)) return
    Quickshell.execDetached([applyScript, "--set", "accent=" + hex, themeName])
  }

  // ------------------------------------------------------------ wallpapers
  property var wallpapers: []
  property string currentWallpaper: ""
  onShownChanged: if (shown) { paletteIndex.reload(); wallpaperList.running = true }
  Process {
    id: wallpaperList
    command: [page.configHome + "/omarchy/plugins/hyperoot.settings/bin/wallpapers.sh", "list", page.themeName]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = String(text || "").split("\n")
        page.currentWallpaper = lines.length > 0 ? lines[0] : ""
        page.wallpapers = lines.slice(1).filter(function(l) { return l !== "" })
      }
    }
  }
  function applyWallpaper(file) {
    currentWallpaper = file
    Quickshell.execDetached([configHome + "/omarchy/plugins/hyperoot.settings/bin/wallpapers.sh", "pick", themeName, file])
  }

  // ------------------------------------------------------------ pieces
  component Heading: Item {
    id: heading
    property string glyph: ""
    property string keys: ""
    width: parent ? parent.width : 0
    height: 22
    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: heading.glyph
      color: page.notch.muted
      font.family: page.notch.iconFont
      font.pixelSize: page.notch.px(14)
    }
    // The section's keys, as a small chip.
    Rectangle {
      visible: heading.keys !== ""
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: keyText.implicitWidth + 12
      height: 18
      radius: 5
      color: "transparent"
      border.width: 1
      border.color: page.notch.track
      Text {
        id: keyText
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: heading.keys
        color: page.notch.muted
        font.family: page.notch.iconFont
        font.pixelSize: page.notch.px(9)
      }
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

      // Palettes: five swatches each, the name under them.
      Heading { glyph: "󰏘"; keys: "Super Ctrl ↑ ↓" }
      Grid {
        id: paletteGrid
        width: parent.width
        columns: 3
        spacing: 6
        Repeater {
          model: page.palettes
          Rectangle {
            id: paletteCard
            required property var modelData
            readonly property bool chosen: page.currentPalette === modelData.id
            width: (paletteGrid.width - 2 * paletteGrid.spacing) / 3
            height: 52
            radius: 8
            color: paletteArea.containsMouse ? page.notch.hoverTile : page.notch.tile
            border.width: chosen ? 2 : 0
            border.color: Util.alpha(Commons.Color.accent, 0.7)
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Row {
              x: 8; y: 8
              width: parent.width - 16
              height: 20
              Repeater {
                model: paletteCard.modelData.colors.slice(0, 5)
                Rectangle {
                  required property var modelData
                  required property int index
                  width: parent.width / 5
                  height: parent.height
                  color: modelData
                  topLeftRadius: index === 0 ? 4 : 0
                  bottomLeftRadius: index === 0 ? 4 : 0
                  topRightRadius: index === 4 ? 4 : 0
                  bottomRightRadius: index === 4 ? 4 : 0
                }
              }
            }
            Text {
              x: 8
              y: 32
              width: parent.width - 16
              textFormat: Text.PlainText
              text: paletteCard.modelData.name
              color: paletteCard.chosen ? page.notch.ink : page.notch.muted
              font.family: page.notch.iconFont
              font.pixelSize: page.notch.px(10)
              elide: Text.ElideRight
            }
            MouseArea {
              id: paletteArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: page.applyPalette(paletteCard.modelData.id)
            }
          }
        }
      }

      // Accent: the swatches and a hex field.
      Heading { glyph: "󰸌" }
      Row {
        width: parent.width
        spacing: 6
        Repeater {
          model: page.accents
          Rectangle {
            id: swatch
            required property string modelData
            readonly property bool chosen: page.currentAccent === modelData
            width: 26; height: 26; radius: 13
            color: modelData
            border.width: chosen ? 2 : 0
            border.color: Util.alpha(Commons.Color.accent, 0.7)
            Accessible.role: Accessible.Button
            Accessible.name: modelData
            Rectangle {
              anchors.centerIn: parent
              visible: swatch.chosen
              width: 8; height: 8; radius: 4
              color: page.notch.fillColor
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: page.applyAccent(swatch.modelData)
            }
          }
        }
        Rectangle {
          width: 84; height: 26; radius: 6
          color: page.notch.tile
          border.width: hexInput.activeFocus ? 1 : 0
          border.color: page.notch.track
          TextInput {
            id: hexInput
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            verticalAlignment: TextInput.AlignVCenter
            text: page.currentAccent
            color: page.notch.ink
            font.family: page.notch.iconFont
            font.pixelSize: page.notch.px(11)
            maximumLength: 7
            selectByMouse: true
            validator: RegularExpressionValidator { regularExpression: /#?[0-9a-fA-F]{0,6}/ }
            onAccepted: {
              var hex = text.toLowerCase()
              if (hex.charAt(0) !== "#") hex = "#" + hex
              page.applyAccent(hex)
            }
          }
        }
      }

      // Wallpapers.
      Heading { glyph: "󰸉"; keys: "Super Ctrl Alt ← →" }
      // Up to three a row, sharing the width: two wallpapers take half each.
      // The current one wears a thin accent ring, set off by a dark gap, and
      // the others sit back a little.
      Grid {
        id: wallGrid
        width: parent.width
        columns: Math.max(1, Math.min(3, page.wallpapers.length))
        spacing: 6
        Repeater {
          model: page.wallpapers
          Item {
            id: wall
            required property string modelData
            readonly property bool chosen: page.currentWallpaper === modelData
            width: (wallGrid.width - (wallGrid.columns - 1) * wallGrid.spacing) / wallGrid.columns
            height: Math.round(width * 9 / 16)
            Rectangle {
              anchors.fill: parent
              visible: wall.chosen
              radius: 10
              color: "transparent"
              border.width: 2
              border.color: Util.alpha(Commons.Color.accent, 0.7)
            }
            ClippingRectangle {
              anchors.fill: parent
              anchors.margins: wall.chosen ? 4 : 0
              radius: wall.chosen ? 7 : 9
              color: page.notch.tile
              opacity: wall.chosen || wallMouse.containsMouse ? 1 : 0.7
            Image {
              anchors.fill: parent
              source: page.shown ? "file://" + wall.modelData : ""
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              sourceSize.width: 480
              sourceSize.height: 272
            }
            }
            MouseArea {
              id: wallMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: page.applyWallpaper(wall.modelData)
            }
          }
        }
      }
    }
  }
}
