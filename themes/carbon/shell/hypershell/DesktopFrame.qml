import QtQuick
import Quickshell
import Quickshell.Wayland

// Draw the bezel with a transparent interior so Omarchy owns wallpaper selection.
// Quickshell supplies the creatable PanelWindow backend at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: frame

    required property ShellScreen targetScreen
    required property bool themeActive
    required property color frameColor
    required property int bezel
    required property int frameRadius
    required property real bottomFrameRadius
    property string dockPosition: "bottom"
    property bool dockBarActive: true
    property int dockBarThickness: 42

    readonly property int topInset: bezel
    readonly property int bottomInset: (dockBarActive && dockPosition === "bottom") ? dockBarThickness : bezel
    readonly property int leftInset: (dockBarActive && dockPosition === "left") ? dockBarThickness : bezel
    readonly property int rightInset: (dockBarActive && dockPosition === "right") ? dockBarThickness : bezel

    screen: frame.targetScreen
    visible: frame.themeActive
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "omarchy-top-preview-frame"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    Rectangle {
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        width: frame.bezel
        color: frame.frameColor
    }

    Rectangle {
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        width: frame.bezel
        color: frame.frameColor
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: frame.bezel
        color: frame.frameColor
    }

    FrameShoulder {
        x: frame.leftInset
        y: frame.topInset
        width: frame.frameRadius
        mirrored: true
        paintColor: frame.frameColor
    }

    FrameShoulder {
        x: parent.width - frame.rightInset - width
        y: frame.topInset
        width: frame.frameRadius
        paintColor: frame.frameColor
    }

    FrameShoulder {
        x: frame.leftInset
        y: parent.height - frame.bottomInset - height
        width: frame.bottomFrameRadius
        visible: width > 0
        mirrored: true
        inverted: true
        paintColor: frame.frameColor
    }

    FrameShoulder {
        x: parent.width - frame.rightInset - width
        y: parent.height - frame.bottomInset - height
        width: frame.bottomFrameRadius
        visible: width > 0
        inverted: true
        paintColor: frame.frameColor
    }
}
