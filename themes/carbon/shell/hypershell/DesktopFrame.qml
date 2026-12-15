import QtQuick
import QtQuick.Shapes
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
    property real notifCutH: 0

    readonly property int topInset: bezel
    readonly property int bottomInset: (dockBarActive && dockPosition === "bottom") ? dockBarThickness : bezel
    readonly property int leftInset: (dockBarActive && dockPosition === "left") ? dockBarThickness : bezel
    readonly property int rightInset: (dockBarActive && dockPosition === "right") ? dockBarThickness : bezel
    readonly property int dockTop: (dockBarActive && dockPosition === "top") ? dockBarThickness : 0
    readonly property int dockBottom: (dockBarActive && dockPosition === "bottom") ? dockBarThickness : 0
    readonly property int dockLeft: (dockBarActive && dockPosition === "left") ? dockBarThickness : 0
    readonly property int dockRight: (dockBarActive && dockPosition === "right") ? dockBarThickness : 0

    screen: frame.targetScreen
    visible: frame.themeActive
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "omarchy-top-preview-frame"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    // Draw the bezel and bottom inner corners with Shape.CurveRenderer so its
    // color and alpha blending match DockWindow and NotificationCorner exactly.
    Shape {
        id: frameShape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        readonly property real ox0: 0
        readonly property real oy0: frame.dockTop > 0 ? 0 : frame.topInset
        readonly property real ox1: width
        readonly property real oy1: height
        readonly property real ix0: frame.leftInset
        readonly property real iy0: frame.topInset
        readonly property real ix1: width - frame.rightInset
        readonly property real iy1: height - frame.bottomInset
        readonly property real rBot: Math.max(0, Math.min(frame.bottomFrameRadius, (ix1 - ix0) / 2, (iy1 - iy0) / 2))
        readonly property real rightTopY: Math.max(oy0, Math.min(iy1 - rBot, frame.notifCutH > 0 ? frame.notifCutH : oy0))

        ShapePath {
            fillColor: frame.frameColor
            strokeWidth: -1

            startX: frameShape.ox0
            startY: frameShape.oy0
            PathLine { x: frameShape.ix0; y: frameShape.oy0 }
            PathLine { x: frameShape.ix0; y: frameShape.iy1 - frameShape.rBot }
            PathArc {
                x: frameShape.ix0 + frameShape.rBot
                y: frameShape.iy1
                radiusX: frameShape.rBot
                radiusY: frameShape.rBot
                direction: PathArc.Counterclockwise
            }
            PathLine { x: frameShape.ix1 - frameShape.rBot; y: frameShape.iy1 }
            PathArc {
                x: frameShape.ix1
                y: frameShape.iy1 - frameShape.rBot
                radiusX: frameShape.rBot
                radiusY: frameShape.rBot
                direction: PathArc.Counterclockwise
            }
            PathLine { x: frameShape.ix1; y: frameShape.rightTopY }
            PathLine { x: frameShape.ox1; y: frameShape.rightTopY }
            PathLine { x: frameShape.ox1; y: frameShape.oy1 }
            PathLine { x: frameShape.ox0; y: frameShape.oy1 }
            PathLine { x: frameShape.ox0; y: frameShape.oy0 }
        }
    }
}
