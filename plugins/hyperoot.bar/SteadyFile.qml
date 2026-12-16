import QtQuick
import qs.Commons

// A watched theme file whose text survives Omarchy restaging the theme.
// `omarchy theme set` deletes the current theme folder before it moves the
// next one in, so a watcher briefly reads nothing. Taking that at face value
// tore the notch down to a plain bar and built it again on every theme
// refresh. An empty read only counts once it is still empty a moment later:
// the new theme really has no such file.
QtObject {
  id: root

  property string path: ""
  property string text: ""

  function reread() { file.reread() }

  readonly property WatchedFile file: WatchedFile {
    path: root.path
    onTextChanged: {
      if (text !== "") {
        confirmEmpty.stop()
        root.text = text
      } else if (root.text !== "") {
        confirmEmpty.restart()
      }
    }
  }
  readonly property Timer confirmEmpty: Timer {
    interval: 700
    onTriggered: {
      root.file.reread()
      Qt.callLater(function() { if (root.file.text === "") root.text = "" })
    }
  }
}
