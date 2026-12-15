import QtQuick
import QtQuick.Shapes
import ".."
import Quickshell
import Quickshell.Wayland

// The top bezel and its inner rounded corners, for when the notch sits on
// another edge. TopPanel draws the same strip itself while the notch is on top.
// Quickshell supplies the creatable PanelWindow backend at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: bezelWindow

    required property ShellScreen targetScreen
    required property bool themeActive
    required property CarbonPalette themePalette
    required property int bezel
    required property int frameRadius
    property string dockPosition: "bottom"
    property bool dockBarActive: true
    property int dockBarThickness: 42
    property real notifCutW: 0

    readonly property int leftInset: (dockBarActive && dockPosition === "left") ? dockBarThickness : bezel
    readonly property int rightInset: (dockBarActive && dockPosition === "right") ? dockBarThickness : bezel
    readonly property bool dockOnTop: dockBarActive && dockPosition === "top"

    screen: bezelWindow.targetScreen
    visible: bezelWindow.themeActive && !bezelWindow.dockOnTop
    color: "transparent"
    anchors { left: true; top: true; right: true }
    implicitHeight: bezel + frameRadius
    exclusiveZone: bezel
    WlrLayershell.namespace: "carbon-top-bezel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    Shape {
        id: bezelShape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        readonly property real ix0: bezelWindow.leftInset
        readonly property real iy0: bezelWindow.bezel
        readonly property real ix1: width - bezelWindow.rightInset
        readonly property real rTop: Math.max(0, Math.min(bezelWindow.frameRadius, (ix1 - ix0) / 2))
        readonly property real rightLimit: bezelWindow.notifCutW > 0 ? Math.max(ix0 + rTop, width - bezelWindow.notifCutW) : width
        readonly property bool drawRightCorner: bezelWindow.notifCutW <= 0

        ShapePath {
            fillColor: bezelWindow.themePalette.frame
            strokeWidth: -1
            startX: 0
            startY: 0

            PathLine { x: bezelShape.rightLimit; y: 0 }
            PathLine { x: bezelShape.rightLimit; y: bezelShape.iy0 }
            PathLine { x: bezelShape.drawRightCorner ? bezelShape.ix1 : bezelShape.rightLimit; y: bezelShape.iy0 }
            PathLine {
                x: bezelShape.drawRightCorner ? bezelShape.ix1 : bezelShape.rightLimit
                y: bezelShape.drawRightCorner ? (bezelShape.iy0 + bezelShape.rTop) : bezelShape.iy0
            }
            PathArc {
                x: bezelShape.drawRightCorner ? (bezelShape.ix1 - bezelShape.rTop) : bezelShape.rightLimit
                y: bezelShape.iy0
                radiusX: bezelShape.drawRightCorner ? bezelShape.rTop : 0
                radiusY: bezelShape.drawRightCorner ? bezelShape.rTop : 0
                direction: PathArc.Counterclockwise
            }
            PathLine { x: bezelShape.ix0 + bezelShape.rTop; y: bezelShape.iy0 }
            PathArc {
                x: bezelShape.ix0
                y: bezelShape.iy0 + bezelShape.rTop
                radiusX: bezelShape.rTop
                radiusY: bezelShape.rTop
                direction: PathArc.Counterclockwise
            }
            PathLine { x: bezelShape.ix0; y: bezelShape.iy0 }
            PathLine { x: 0; y: bezelShape.iy0 }
            PathLine { x: 0; y: 0 }
        }
    }
}
