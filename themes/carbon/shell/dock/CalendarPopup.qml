pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// Quickshell supplies the creatable PanelWindow backend at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: calendarOverlay

    required property ShellScreen targetScreen
    required property bool open
    required property bool motionEnabled
    required property CarbonPalette themePalette
    required property int bezel
    required property int curveRadius
    required property int bottomInset
    required property date today
    signal dismissed()
    screen: calendarOverlay.targetScreen
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "linear-carbon-calendar"
    WlrLayershell.keyboardFocus: calendarOverlay.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region {
        width: calendarOverlay.open ? calendarOverlay.width : 0
        height: calendarOverlay.open ? calendarOverlay.height : 0
    }

    readonly property int calendarWidth: Math.min(320, Math.max(0,
        width - 2 * (calendarOverlay.bezel + calendarOverlay.curveRadius)))
    readonly property int calendarHeight: Math.ceil(calendarPane.implicitHeight) + 24
    onOpenChanged: if (open) calendarCard.forceActiveFocus()

    PanelReveal {
        id: reveal
        open: calendarOverlay.open
        motionEnabled: calendarOverlay.motionEnabled && calendarOverlay.visible
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: calendarOverlay.dismissed()
    }

    Shape {
        id: calendarShape
        anchors.fill: parent
        visible: calendarCard.width > 0 && calendarCard.height > 0
        preferredRendererType: Shape.CurveRenderer
        readonly property real leftEdge: calendarCard.x
        readonly property real rightEdge: width - calendarOverlay.bezel
        readonly property real topEdge: calendarCard.y
        readonly property real bottomEdge: calendarCard.y + calendarCard.height
        readonly property real dockEdge: bottomEdge - 1
        readonly property real curve: Math.max(0, Math.min(calendarOverlay.curveRadius,
            (rightEdge - leftEdge) / 2, (dockEdge - topEdge) / 2))

        ShapePath {
            fillColor: calendarOverlay.themePalette.frame
            strokeWidth: -1
            startX: calendarShape.leftEdge - calendarShape.curve
            startY: calendarShape.dockEdge

            PathArc {
                x: calendarShape.leftEdge
                y: calendarShape.dockEdge - calendarShape.curve
                radiusX: calendarShape.curve
                radiusY: calendarShape.curve
                direction: PathArc.Counterclockwise
            }
            PathLine { x: calendarShape.leftEdge; y: calendarShape.topEdge + calendarShape.curve }
            PathArc {
                x: calendarShape.leftEdge + calendarShape.curve
                y: calendarShape.topEdge
                radiusX: calendarShape.curve
                radiusY: calendarShape.curve
            }
            PathLine { x: calendarShape.rightEdge - calendarShape.curve; y: calendarShape.topEdge }
            PathArc {
                x: calendarShape.rightEdge
                y: calendarShape.topEdge - calendarShape.curve
                radiusX: calendarShape.curve
                radiusY: calendarShape.curve
                direction: PathArc.Counterclockwise
            }
            PathLine { x: calendarShape.rightEdge + 1; y: calendarShape.topEdge - calendarShape.curve }
            PathLine { x: calendarShape.rightEdge + 1; y: calendarShape.bottomEdge }
            PathLine { x: calendarShape.leftEdge - calendarShape.curve; y: calendarShape.bottomEdge }
            PathLine { x: calendarShape.leftEdge - calendarShape.curve; y: calendarShape.dockEdge }
        }
    }

    FocusScope {
        id: calendarCard
        anchors { right: parent.right; bottom: parent.bottom }
        anchors.rightMargin: calendarOverlay.bezel - 1
        anchors.bottomMargin: calendarOverlay.bottomInset
        width: Math.round(calendarOverlay.calendarWidth * reveal.progress)
        height: Math.round(calendarOverlay.calendarHeight * reveal.progress)
        focus: true
        clip: true
        Keys.onEscapePressed: calendarOverlay.dismissed()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Loader {
            id: calendarPane
            active: calendarOverlay.open || reveal.progress > 0
            anchors { top: parent.top; right: parent.right }
            anchors.margins: 12
            width: Math.max(0, calendarOverlay.calendarWidth - 24)
            sourceComponent: PanelCalendar {
                themePalette: calendarOverlay.themePalette
                today: calendarOverlay.today
            }
        }
    }
}
