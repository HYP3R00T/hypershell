import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Commons

// The hover island's quick toggles: Omarchy's own, from its Toggle menu
// (omarchy-menu.jsonc "trigger.toggle") and its layout key (Super+L), each
// run through Omarchy's own command or service, each an icon-only button lit
// in the accent while on. The icons are HypeShell's own SVGs in icons/
// (Lucide's style, ISC; see icons/LICENSE), recoloured to the theme:
//   Layout          omarchy-hyprland-workspace-layout-toggle (cycles the
//                   workspace's tiling / scrolling / floating; shows which)
//   Stay awake      Omarchy's idle service (omarchy-toggle-idle)
//   Silence         Do Not Disturb: the notification hub's own state, with
//                   Cinder's quiet hold underneath; Omarchy's when no hub
//   Night light     Omarchy's nightlight service
//   Screensaver     omarchy-toggle-screensaver (on unless the
//                   screensaver-off flag is set)
//   Glass           HypeShell's glass mode (Settings' glass.sh): Omarchy's
//                   Glassy windows plus see-through, blurred HypeShell
//                   surfaces
//   Record          omarchy-capture-screenrecording --stop-recording, or
//                   Omarchy's screen-record menu to start one
Item {
  id: quick

  required property var notch
  property bool shown: false

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  implicitHeight: toggles.implicitHeight

  // State Omarchy keeps in files and commands, read each time the island shows.
  property bool screensaverOff: false
  property bool recording: false
  onShownChanged: if (shown) { probe.running = true; notch.refreshLayout() }
  Process {
    id: probe
    command: ["bash", "-c", "omarchy-toggle-enabled screensaver-off && echo off || echo on; "
      + "omarchy-capture-screenrecording --status >/dev/null 2>&1 && echo rec || echo idle"]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = String(text).trim().split("\n")
        quick.screensaverOff = lines[0] === "off"
        quick.recording = lines[1] === "rec"
      }
    }
  }
  Timer { id: reprobe; interval: 400; onTriggered: { probe.running = true; quick.notch.refreshLayout() } }
  function run(argv) { Quickshell.execDetached(argv); reprobe.restart() }

  readonly property string layout: notch.layoutMode
  readonly property var layoutLook: layout === "scrolling" ? { icon: "layout-scrolling", label: "Layout: scrolling" }
    : layout === "floating" ? { icon: "layout-floating", label: "Layout: floating" }
    : { icon: "layout-tiling", label: "Layout: tiling" }

  Row {
    id: toggles
    width: parent.width
    spacing: 6
    readonly property var tiles: [
      { icon: quick.layoutLook.icon, label: quick.layoutLook.label, on: false,
        run: function() { quick.run(["omarchy-hyprland-workspace-layout-toggle"]) } },
      { icon: "awake", label: "Stay awake", on: !!quick.notch.idleService && quick.notch.idleService.stayAwake === true,
        run: function() { if (quick.notch.idleService) quick.notch.idleService.setIdleEnabled(quick.notch.idleService.stayAwake === true) } },
      { icon: "silence", label: "Silence notifications", on: quick.notch.dndOn,
        run: function() { quick.notch.toggleDnd() } },
      { icon: "night", label: "Night light", on: !!quick.notch.nightService && quick.notch.nightService.enabled === true,
        run: function() { if (quick.notch.nightService) quick.notch.nightService.setNightlight(!quick.notch.nightService.enabled) } },
      { icon: "saver", label: "Screensaver", on: !quick.screensaverOff,
        run: function() { quick.run(["omarchy-toggle-screensaver"]) } },
      { icon: "glass", label: "Glass", on: quick.notch.bar.glassOn,
        run: function() { quick.notch.bar.toggleGlass() } },
      { icon: quick.recording ? "record-stop" : "record", label: quick.recording ? "Stop recording" : "Record the screen", on: quick.recording,
        run: function() {
          quick.run(quick.recording ? ["omarchy-capture-screenrecording", "--stop-recording"]
            : ["omarchy-menu", "toggle", "trigger.capture.screenrecord"])
          if (!quick.recording) quick.notch.collapse()
        } }
    ]
    Repeater {
      model: toggles.tiles
      Rectangle {
        id: tile
        required property var modelData
        width: (toggles.width - toggles.spacing * (toggles.tiles.length - 1)) / toggles.tiles.length
        height: 36
        radius: 9
        color: modelData.on ? quick.notch.accent : (area.containsMouse ? quick.notch.hoverTile : quick.notch.tile)
        Behavior on color { ColorAnimation { duration: Style.duration(140) } }
        Accessible.role: Accessible.Button
        Accessible.name: modelData.label
        Image {
          anchors.centerIn: parent
          width: 18; height: 18
          sourceSize.width: 36; sourceSize.height: 36
          source: Qt.resolvedUrl("icons/" + tile.modelData.icon + ".svg")
          layer.enabled: true
          layer.effect: MultiEffect {
            autoPaddingEnabled: false
            colorization: 1
            colorizationColor: tile.modelData.on ? quick.notch.fillColor : quick.notch.ink
          }
        }
        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: tile.modelData.run()
        }
      }
    }
  }
}
