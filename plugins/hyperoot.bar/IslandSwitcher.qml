import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// The strip the island grows into for switching wallpapers or palettes: the
// chosen one in the middle, a little bigger and outlined, with its
// neighbours on each side (none past either end: it does not loop). The
// arrow keys or the key binding move it; Enter applies the middle one,
// Escape closes without changing anything.
//
// Wallpapers are the current palette's own set, listed, applied and
// remembered by HypeShell Settings' wallpapers.sh. Palettes are the theme's
// palettes/index.json, applied with HypeShell Settings' apply-theme.sh (the
// palette's own accent comes with it).
Item {
  id: strip

  property var notch: null
  property string kind: "palette"   // "palette" or "wallpaper"
  property bool open: false
  signal closeRequested()

  readonly property bool isPalette: kind === "palette"
  readonly property int centreWidth: 150
  readonly property int centreHeight: 86
  readonly property int sideWidth: 104
  readonly property int sideHeight: 60
  readonly property real targetHeight: centreHeight + 34

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string stateHome: Commons.Color.stateHome
  readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")

  // ------------------------------------------------------------ the theme
  FileView { id: themeNameFile; path: strip.stateHome + "/omarchy/current/theme.name"; blockLoading: true; printErrors: false }
  readonly property string themeName: themeNameFile.text().trim()

  // ------------------------------------------------------------ palettes
  FileView {
    id: paletteIndex
    path: strip.dataHome + "/hypershell/themes/" + strip.themeName + "/palettes/index.json"
    blockLoading: true
    printErrors: false
  }
  FileView { id: settingsFile; path: strip.configHome + "/hypershell/settings.toml"; blockLoading: true; printErrors: false }
  readonly property var palettes: {
    var list = []
    try { list = JSON.parse(paletteIndex.text() || "[]") } catch (e) { list = [] }
    return Array.isArray(list) ? list.filter(function(p) {
      return p && /^[a-z0-9][a-z0-9-]*$/.test(String(p.id)) && Array.isArray(p.colors) && p.colors.length >= 5
    }).slice(0, 40) : []
  }
  function currentPalette() {
    var lines = String(settingsFile.text() || "").split("\n")
    var inSection = false
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim()
      var header = line.match(/^\[([A-Za-z0-9_-]+)\]$/)
      if (header) { inSection = header[1] === themeName; continue }
      var kv = inSection ? line.match(/^palette\s*=\s*"([a-z0-9-]+)"/) : null
      if (kv) return kv[1]
    }
    return "default"
  }

  // ------------------------------------------------------------ wallpapers
  property var wallpapers: []
  property string currentWallpaper: ""
  Process {
    id: wallpaperList
    command: [strip.configHome + "/omarchy/plugins/hyperoot.settings/bin/wallpapers.sh", "list", strip.themeName]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = String(text || "").split("\n")
        strip.currentWallpaper = lines.length > 0 ? lines[0] : ""
        strip.wallpapers = lines.slice(1).filter(function(l) { return l !== "" })
        strip.place(strip.pendingStep)
        strip.pendingStep = 0
      }
    }
  }

  // ------------------------------------------------------------ the strip
  readonly property var items: isPalette
    ? palettes.map(function(p) { return { id: p.id, name: p.name, colors: p.colors } })
    : wallpapers.map(function(w) { return { id: w, name: w.replace(/^.*\//, "").replace(/\.[^.]*$/, ""), file: w } })
  property int index: 0
  property int pendingStep: 0

  // Open on the one in use, then take the step the key asked for.
  function start(step) {
    if (isPalette) {
      settingsFile.reload(); paletteIndex.reload()
      place(step)
    } else {
      pendingStep = step
      wallpaperList.running = true
    }
  }
  function place(step) {
    var current = isPalette ? currentPalette() : currentWallpaper
    var found = 0
    for (var i = 0; i < items.length; i++) if (items[i].id === current) found = i
    index = found
    move(step)
  }
  function move(step) {
    if (items.length === 0) return
    index = Math.max(0, Math.min(items.length - 1, index + step))
  }
  function apply() {
    var item = items[index]
    if (!item) return
    if (isPalette) {
      var script = configHome + "/omarchy/plugins/hyperoot.settings/bin/apply-theme.sh"
      var args = item.id === "default" ? ["--unset", "palette"] : ["--set", "palette=" + item.id]
      Quickshell.execDetached([script].concat(args, ["--unset", "accent", themeName]))
    } else {
      Quickshell.execDetached([strip.configHome + "/omarchy/plugins/hyperoot.settings/bin/wallpapers.sh", "pick", strip.themeName, item.file])
    }
    closeRequested()
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: strip.notch.ink
    font.family: strip.notch.iconFont
    font.pixelSize: strip.notch.px(11)
    elide: Text.ElideRight
    maximumLineCount: 1
    horizontalAlignment: Text.AlignHCenter
  }

  // One card: a wallpaper's picture, or a palette's five colours.
  // The middle one wears a thin ring in the accent, set off by a dark gap;
  // the picture is clipped to the card's round corners.
  component Card: Item {
    id: card
    property var item: null
    property bool centre: false
    readonly property int radius: 10
    readonly property int inset: centre ? 4 : 0
    visible: !!item
    Rectangle {
      anchors.fill: parent
      visible: card.centre
      radius: card.radius
      color: "transparent"
      border.width: 2
      border.color: Util.alpha(Commons.Color.accent, 0.7)
    }
    ClippingRectangle {
      id: face
      anchors.fill: parent
      anchors.margins: card.inset
      radius: card.radius - card.inset / 2
      color: strip.notch.tile
    Row {
      anchors.fill: parent
      visible: strip.isPalette && !!card.item
      Repeater {
        model: card.item && card.item.colors ? card.item.colors.slice(0, 5) : []
        Rectangle {
          required property var modelData
          width: face.width / 5
          height: parent.height
          color: modelData
        }
      }
    }
    Image {
      anchors.fill: parent
      visible: !strip.isPalette && !!card.item && status === Image.Ready
      source: !strip.isPalette && card.item && /\.(jpe?g|png|gif|bmp|webp)$/i.test(card.item.file) ? "file://" + card.item.file : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      sourceSize.width: 300
      sourceSize.height: 172
    }
    Label {
      anchors.centerIn: parent
      visible: !strip.isPalette && !!card.item && !/\.(jpe?g|png|gif|bmp|webp)$/i.test(card.item.file)
      text: "󰕧"
      color: strip.notch.muted
      font.pixelSize: strip.notch.px(20)
    }
    }
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    y: 6
    spacing: 12
    Item {
      width: strip.sideWidth
      height: strip.centreHeight
      Card {
        anchors.verticalCenter: parent.verticalCenter
        width: strip.sideWidth
        height: strip.sideHeight
        item: strip.index > 0 ? strip.items[strip.index - 1] : null
        opacity: 0.6
      }
    }
    Card {
      width: strip.centreWidth
      height: strip.centreHeight
      centre: true
      item: strip.items[strip.index] || null
    }
    Item {
      width: strip.sideWidth
      height: strip.centreHeight
      Card {
        anchors.verticalCenter: parent.verticalCenter
        width: strip.sideWidth
        height: strip.sideHeight
        item: strip.index < strip.items.length - 1 ? strip.items[strip.index + 1] : null
        opacity: 0.6
      }
    }
  }
  Label {
    anchors.horizontalCenter: parent.horizontalCenter
    y: strip.centreHeight + 12
    width: parent.width
    text: strip.items.length === 0
      ? (strip.isPalette ? strings.t("switch.noPalettes") : strings.t("switch.noWallpapers"))
      : strip.items[strip.index].name + "  ·  " + strings.t("switch.hint")
    color: strip.notch.muted
    font.pixelSize: strip.notch.px(10)
  }
}
