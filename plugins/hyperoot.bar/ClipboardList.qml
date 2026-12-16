import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Commons

// The clipboard corner's history: Omarchy's clipboard history, newest first, text and
// images. It reads the history file Omarchy's own clipboard manager keeps
// (~/.local/state/omarchy/clipboard-history.json), only while the drawer
// is open, and copies an entry back with Omarchy's own
// omarchy-clipboard-paste-text/-file --copy-only. Nothing is written to
// the history.
Item {
  id: board

  required property var drawer
  anchors.fill: parent

  readonly property string historyPath: Quickshell.env("HOME") + "/.local/state/omarchy/clipboard-history.json"
  readonly property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  FileView {
    id: historyFile
    path: board.drawer.open ? board.historyPath : ""
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }
  readonly property int maxRows: 60
  readonly property var rows: {
    if (!drawer.open) return []
    var list = []
    try { list = JSON.parse(historyFile.text() || "[]") } catch (e) { list = [] }
    if (!Array.isArray(list)) return []
    var out = []
    for (var i = 0; i < list.length && out.length < maxRows; i++) {
      var e = list[i]
      if (!e || typeof e !== "object") continue
      if (e.type === "text" && typeof e.text === "string" && e.text.trim() !== "")
        out.push({ index: i, type: "text", text: e.text.length > 400 ? e.text.slice(0, 400) : e.text })
      else if (e.type === "image" && typeof e.path === "string" && e.path.charAt(0) === "/"
          && typeof e.mime === "string" && /^image\/[a-z0-9.+-]+$/.test(e.mime))
        out.push({ index: i, type: "image", path: e.path, mime: e.mime })
    }
    return out
  }

  property int copiedIndex: -1
  Timer { id: copiedTimer; interval: 1200; onTriggered: board.copiedIndex = -1 }
  function copy(row) {
    if (row.type === "image")
      Quickshell.execDetached([omarchyPath + "/bin/omarchy-clipboard-paste-file", "--copy-only", row.mime, row.path])
    else
      Quickshell.execDetached([omarchyPath + "/bin/omarchy-clipboard-paste-text", "--copy-only", "--history-index", String(row.index)])
    copiedIndex = row.index
    copiedTimer.restart()
  }

  Text {
    x: 16
    y: 10
    textFormat: Text.PlainText
    text: "\u{F014D}"
    color: board.drawer.muted
    font.family: board.drawer.iconFont
    font.pixelSize: board.drawer.px(16)
  }
  ListView {
    id: list
    x: 8
    y: 40
    width: parent.width - 16
    height: parent.height - 48
    spacing: 4
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: board.rows
    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

    delegate: Rectangle {
      id: row
      required property var modelData
      width: list.width - 6
      height: modelData.type === "image" ? 96 : body.implicitHeight + 16
      radius: 8
      color: board.copiedIndex === modelData.index ? Qt.tint(board.drawer.tile, Qt.rgba(board.drawer.accent.r, board.drawer.accent.g, board.drawer.accent.b, 0.35))
        : area.containsMouse ? board.drawer.hoverTile : board.drawer.tile
      Text {
        id: body
        visible: row.modelData.type === "text"
        x: 10; y: 8
        width: row.width - 20
        textFormat: Text.PlainText
        text: row.modelData.type === "text" ? row.modelData.text : ""
        color: board.drawer.ink
        font.family: board.drawer.iconFont
        font.pixelSize: board.drawer.px(12)
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
      }
      Image {
        visible: row.modelData.type === "image"
        anchors.fill: parent
        anchors.margins: 6
        source: row.modelData.type === "image" ? "file://" + row.modelData.path : ""
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignLeft
        asynchronous: true
        sourceSize.height: 168
      }
      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: board.copy(row.modelData)
      }
    }
  }
}
