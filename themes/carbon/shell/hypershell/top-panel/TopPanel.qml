import "../../omarchy/plugins/bar"
import QtQuick
import QtQuick.Shapes
import ".."
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Quickshell supplies the creatable PanelWindow backend at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: panel

    required property ShellScreen targetScreen
    required property bool themeActive
    required property bool motionEnabled
    required property bool gapless
    required property bool gapModeReady
    required property int gapTransitionMs
    required property int bezel
    required property int frameRadius
    required property real bottomFrameRadius
    property string dockPosition: "bottom"
    property bool dockBarActive: true
    property int dockBarThickness: 42
    property real notifCutW: 0
    required property CarbonPalette themePalette
    required property string timeLabel
    property OmarchyBarAdapter barAdapter: null
    property string triggerMode: "both"
    property var hiddenWidgetIds: []
    // The edge the notch hugs ("top" | "bottom") and where along it it sits
    // ("start" | "center" | "end"). It always opens toward the screen centre.
    property string edge: "top"
    property string align: "center"
    readonly property bool fromBottom: edge === "bottom"

    readonly property int topInset: bezel
    readonly property int bottomInset: (dockBarActive && dockPosition === "bottom") ? dockBarThickness : bezel
    readonly property int leftInset: (dockBarActive && dockPosition === "left") ? dockBarThickness : bezel
    readonly property int rightInset: (dockBarActive && dockPosition === "right") ? dockBarThickness : bezel
    readonly property int dockTop: (dockBarActive && dockPosition === "top") ? dockBarThickness : 0
    readonly property int dockBottom: (dockBarActive && dockPosition === "bottom") ? dockBarThickness : 0
    readonly property int dockLeft: (dockBarActive && dockPosition === "left") ? dockBarThickness : 0
    readonly property int dockRight: (dockBarActive && dockPosition === "right") ? dockBarThickness : 0

    // The frame line the notch grows from, and the notch's left edge.
    readonly property real edgeY: fromBottom ? height - bottomInset : topInset
    readonly property real edgeClearance: Math.max(frameRadius, bottomFrameRadius) + frameRadius + 16
    readonly property real notchX: Math.round(align === "start" ? leftInset + edgeClearance
        : align === "end" ? width - rightInset - edgeClearance - activity.width
        : (width - activity.width) / 2)

    screen: panel.targetScreen
    visible: panel.themeActive
    color: "transparent"
    anchors { left: true; right: true; top: !panel.fromBottom; bottom: panel.fromBottom }
    implicitHeight: Math.min(580, screen?.height ?? 580)
    // On the bottom edge the dock reserves its strip; CarbonShell reserves the
    // notch's own height there.
    exclusionMode: panel.fromBottom ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: panel.fromBottom ? -1 : panel.bezel + (panel.gapless ? 0 : activity.collapsedHeight)
    WlrLayershell.namespace: "omarchy-top-preview"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: activity.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region {
        item: notchHitArea
        readonly property real openRadius: panel.notchReveal > 0 ? activity.curveRadius : 0
        bottomLeftRadius: panel.fromBottom ? 0 : openRadius
        bottomRightRadius: panel.fromBottom ? 0 : openRadius
        topLeftRadius: panel.fromBottom ? openRadius : 0
        topRightRadius: panel.fromBottom ? openRadius : 0
    }

    property bool peek: false
    readonly property bool notchShown: !panel.gapless || peek || activity.pinned
    readonly property real notchReveal: edgeReveal.progress

    PanelReveal {
        id: edgeReveal
        open: panel.notchShown
        motionEnabled: panel.motionEnabled && panel.gapModeReady
        openDuration: panel.gapTransitionMs
        closeDuration: panel.gapTransitionMs
    }

    onGaplessChanged: {
        hideNotch.stop();
        peek = gapless && notchHitArea.containsMouse;
        if (gapless) activity.dismiss();
    }

    Timer {
        id: hideNotch
        interval: 180
        onTriggered: {
            if (!notchHitArea.containsMouse) panel.peek = false;
        }
    }

    readonly property HyprlandMonitor monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property string monitorName: monitor?.name ?? ""
    property var dynamicWorkspaceEntries: null
    property bool workspaceRefreshPending: false
    readonly property var workspaceEntries: dynamicWorkspaceEntries ?? stockWorkspaceEntries
    readonly property var stockWorkspaceEntries: {
        const activeId = monitor?.activeWorkspace?.id;
        return Hyprland.workspaces.values
            .filter(workspace => monitorName && workspace.monitor?.name === monitorName
                && workspace.name !== "special" && !workspace.name.startsWith("special:"))
            .sort((left, right) => left.id - right.id)
            .map(workspace => ({
                key: String(workspace.id),
                active: workspace.id === activeId,
                occupied: workspace.toplevels.values.length > 0
            }));
    }

    function refreshWorkspaces() {
        if (workspaceSnapshot.running)
            workspaceRefreshPending = true;
        else if (monitorName && !workspaceDelay.running)
            workspaceDelay.start();
    }

    onMonitorNameChanged: {
        dynamicWorkspaceEntries = null;
        refreshWorkspaces();
    }
    Component.onCompleted: refreshWorkspaces()

    Timer {
        id: workspaceDelay
        interval: 20
        onTriggered: {
            if (panel.monitorName && !workspaceSnapshot.running) {
                workspaceSnapshot.requestedMonitor = panel.monitorName;
                workspaceSnapshot.running = true;
            }
        }
    }

    Process {
        id: workspaceSnapshot
        property string requestedMonitor
        command: ["hyprctl", "repl",
            "if type(o) == 'table' and type(o.dynamic_workspace_model) == 'function' then "
            + "return o.dynamic_workspace_model(" + JSON.stringify(requestedMonitor) + ") end; return 'null'"]
        stdout: StdioCollector { id: workspaceOutput }

        onExited: function(exitCode) {
            if (requestedMonitor === panel.monitorName) {
                let entries = null;
                if (exitCode === 0) {
                    try {
                        const snapshot = JSON.parse(workspaceOutput.text);
                        if (Array.isArray(snapshot) && snapshot.every(entry =>
                            entry && typeof entry.key === "string"
                            && typeof entry.active === "boolean" && typeof entry.occupied === "boolean")) {
                            entries = snapshot;
                        }
                    } catch (_) {
                        console.warn("Top notch: could not read the dynamic workspace list");
                    }
                }
                panel.dynamicWorkspaceEntries = entries;
            }
            if (panel.workspaceRefreshPending) {
                panel.workspaceRefreshPending = false;
                workspaceDelay.restart();
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const name = event?.name ?? "";
            if (/^(workspacev2|createworkspacev2|destroyworkspacev2|moveworkspacev2|changeworkspaceid|renameworkspace|openwindow|closewindow|movewindowv2|pin|focusedmon|monitoraddedv2|monitorremoved|configreloaded)$/.test(name))
                panel.refreshWorkspaces();
        }
    }

    // Single Shape.CurveRenderer draws the top bezel, top corners, and top
    // notch + shoulders so its color and alpha match DockWindow and corners.
    Shape {
        id: unifiedTopShape
        anchors.fill: parent
        z: 0
        visible: panel.dockTop === 0 && !panel.fromBottom
        preferredRendererType: Shape.CurveRenderer

        readonly property real ix0: panel.leftInset
        readonly property real iy0: panel.topInset
        readonly property real ix1: width - panel.rightInset
        readonly property real rTop: Math.max(0, Math.min(panel.frameRadius, (ix1 - ix0) / 2))
        readonly property real rightLimit: panel.notifCutW > 0 ? Math.max(ix0 + rTop, width - panel.notifCutW) : width
        readonly property bool drawRightCorner: panel.notifCutW <= 0
        readonly property real nw: activity.width
        readonly property real nh: panel.notchReveal > 0 ? Math.max(0, activity.y + activity.height) : 0
        readonly property real nx: panel.notchX
        readonly property real nr: Math.max(0, Math.min(panel.frameRadius, nw / 2, nh / 2))
        readonly property bool showNotch: nh > 0 && nw > 0 && (nx - nr) >= (ix0 + rTop) && (nx + nw + nr) <= (ix1 - rTop)

        ShapePath {
            fillColor: panel.themePalette.frame
            strokeWidth: -1
            startX: 0
            startY: 0

            PathLine { x: unifiedTopShape.rightLimit; y: 0 }
            PathLine { x: unifiedTopShape.rightLimit; y: unifiedTopShape.iy0 }
            PathLine { x: unifiedTopShape.drawRightCorner ? unifiedTopShape.ix1 : unifiedTopShape.rightLimit; y: unifiedTopShape.iy0 }
            PathLine {
                x: unifiedTopShape.drawRightCorner ? unifiedTopShape.ix1 : unifiedTopShape.rightLimit
                y: unifiedTopShape.drawRightCorner ? (unifiedTopShape.iy0 + unifiedTopShape.rTop) : unifiedTopShape.iy0
            }
            PathArc {
                x: unifiedTopShape.drawRightCorner ? (unifiedTopShape.ix1 - unifiedTopShape.rTop) : unifiedTopShape.rightLimit
                y: unifiedTopShape.iy0
                radiusX: unifiedTopShape.drawRightCorner ? unifiedTopShape.rTop : 0
                radiusY: unifiedTopShape.drawRightCorner ? unifiedTopShape.rTop : 0
                direction: PathArc.Counterclockwise
            }

            PathLine {
                x: unifiedTopShape.showNotch ? (unifiedTopShape.nx + unifiedTopShape.nw + unifiedTopShape.nr) : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.iy0
            }
            PathArc {
                x: unifiedTopShape.showNotch ? (unifiedTopShape.nx + unifiedTopShape.nw) : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.showNotch ? (unifiedTopShape.iy0 + unifiedTopShape.nr) : unifiedTopShape.iy0
                radiusX: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
                radiusY: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: unifiedTopShape.showNotch ? (unifiedTopShape.nx + unifiedTopShape.nw) : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.showNotch ? (unifiedTopShape.iy0 + unifiedTopShape.nh - unifiedTopShape.nr) : unifiedTopShape.iy0
            }
            PathArc {
                x: unifiedTopShape.showNotch ? (unifiedTopShape.nx + unifiedTopShape.nw - unifiedTopShape.nr) : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.showNotch ? (unifiedTopShape.iy0 + unifiedTopShape.nh) : unifiedTopShape.iy0
                radiusX: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
                radiusY: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
            }
            PathLine {
                x: unifiedTopShape.showNotch ? (unifiedTopShape.nx + unifiedTopShape.nr) : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.showNotch ? (unifiedTopShape.iy0 + unifiedTopShape.nh) : unifiedTopShape.iy0
            }
            PathArc {
                x: unifiedTopShape.showNotch ? unifiedTopShape.nx : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.showNotch ? (unifiedTopShape.iy0 + unifiedTopShape.nh - unifiedTopShape.nr) : unifiedTopShape.iy0
                radiusX: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
                radiusY: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
            }
            PathLine {
                x: unifiedTopShape.showNotch ? unifiedTopShape.nx : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.showNotch ? (unifiedTopShape.iy0 + unifiedTopShape.nr) : unifiedTopShape.iy0
            }
            PathArc {
                x: unifiedTopShape.showNotch ? (unifiedTopShape.nx - unifiedTopShape.nr) : (unifiedTopShape.ix0 + unifiedTopShape.rTop)
                y: unifiedTopShape.iy0
                radiusX: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
                radiusY: unifiedTopShape.showNotch ? unifiedTopShape.nr : 0
                direction: PathArc.Counterclockwise
            }

            PathLine { x: unifiedTopShape.ix0 + unifiedTopShape.rTop; y: unifiedTopShape.iy0 }
            PathArc {
                x: unifiedTopShape.ix0
                y: unifiedTopShape.iy0 + unifiedTopShape.rTop
                radiusX: unifiedTopShape.rTop
                radiusY: unifiedTopShape.rTop
                direction: PathArc.Counterclockwise
            }
            PathLine { x: unifiedTopShape.ix0; y: unifiedTopShape.iy0 }
            PathLine { x: 0; y: unifiedTopShape.iy0 }
            PathLine { x: 0; y: 0 }
        }
    }

    // The notch rising from the dock strip, with concave shoulders where it
    // meets the strip. The strip itself belongs to the frame and the dock.
    Shape {
        id: bottomNotchShape
        anchors.fill: parent
        z: 0
        visible: panel.fromBottom && nh > 0
        preferredRendererType: Shape.CurveRenderer

        readonly property real yE: panel.edgeY
        readonly property real nw: activity.width
        readonly property real nh: panel.notchReveal > 0 ? Math.max(0, activity.height * panel.notchReveal) : 0
        readonly property real nx: panel.notchX
        readonly property real nr: Math.max(0, Math.min(panel.frameRadius, nw / 2, nh / 2))

        ShapePath {
            fillColor: panel.themePalette.frame
            strokeWidth: -1
            startX: bottomNotchShape.nx - bottomNotchShape.nr
            startY: bottomNotchShape.yE + 1

            PathLine { x: bottomNotchShape.nx - bottomNotchShape.nr; y: bottomNotchShape.yE }
            PathArc {
                x: bottomNotchShape.nx
                y: bottomNotchShape.yE - bottomNotchShape.nr
                radiusX: bottomNotchShape.nr
                radiusY: bottomNotchShape.nr
                direction: PathArc.Counterclockwise
            }
            PathLine { x: bottomNotchShape.nx; y: bottomNotchShape.yE - bottomNotchShape.nh + bottomNotchShape.nr }
            PathArc {
                x: bottomNotchShape.nx + bottomNotchShape.nr
                y: bottomNotchShape.yE - bottomNotchShape.nh
                radiusX: bottomNotchShape.nr
                radiusY: bottomNotchShape.nr
            }
            PathLine { x: bottomNotchShape.nx + bottomNotchShape.nw - bottomNotchShape.nr; y: bottomNotchShape.yE - bottomNotchShape.nh }
            PathArc {
                x: bottomNotchShape.nx + bottomNotchShape.nw
                y: bottomNotchShape.yE - bottomNotchShape.nh + bottomNotchShape.nr
                radiusX: bottomNotchShape.nr
                radiusY: bottomNotchShape.nr
            }
            PathLine { x: bottomNotchShape.nx + bottomNotchShape.nw; y: bottomNotchShape.yE - bottomNotchShape.nr }
            PathArc {
                x: bottomNotchShape.nx + bottomNotchShape.nw + bottomNotchShape.nr
                y: bottomNotchShape.yE
                radiusX: bottomNotchShape.nr
                radiusY: bottomNotchShape.nr
                direction: PathArc.Counterclockwise
            }
            PathLine { x: bottomNotchShape.nx + bottomNotchShape.nw + bottomNotchShape.nr; y: bottomNotchShape.yE + 1 }
            PathLine { x: bottomNotchShape.nx - bottomNotchShape.nr; y: bottomNotchShape.yE + 1 }
        }
    }

    HyprlandFocusGrab {
        active: panel.themeActive && activity.pinned
        windows: [panel]
        onCleared: activity.dismiss()
    }

    // One continuous hover area joins the frame edge and the notch header.
    MouseArea {
        id: notchHitArea
        readonly property real notchPart: Math.max(
            activity.height * panel.notchReveal,
            panel.notchShown ? activity.collapsedHeight : 0)
        x: panel.notchX
        y: panel.fromBottom ? panel.edgeY - notchPart : (panel.gapless ? 0 : panel.bezel)
        width: activity.width
        height: panel.fromBottom ? notchPart : (panel.gapless ? panel.bezel : 0) + notchPart
        z: 1
        hoverEnabled: panel.gapless && !activity.pinned
        acceptedButtons: Qt.NoButton

        onEntered: {
            hideNotch.stop();
            panel.peek = true;
        }
        onExited: hideNotch.restart()
    }

    Item {
        id: notchViewport
        visible: panel.notchReveal > 0
        x: panel.notchX - panel.frameRadius
        y: panel.fromBottom ? panel.edgeY - activity.height : panel.bezel
        width: activity.width + 2 * panel.frameRadius
        height: activity.height
        clip: true

        TopPanelContent {
            id: activity
            anchors.horizontalCenter: parent.horizontalCenter
            y: (panel.fromBottom ? 1 : -1) * height * (1 - panel.notchReveal)
            opacity: Math.min(1, panel.notchReveal * 1.4)
            width: Math.min(implicitWidth, Math.max(0, panel.width - 48))
            height: implicitHeight
            themePalette: panel.themePalette
            curveRadius: panel.frameRadius
            motionEnabled: panel.motionEnabled
            workspaceEntries: panel.workspaceEntries
            timeLabel: panel.timeLabel
            barAdapter: panel.barAdapter
            triggerMode: panel.triggerMode
            hiddenWidgetIds: panel.hiddenWidgetIds
            edge: panel.edge
            availableHeight: panel.fromBottom ? panel.edgeY : panel.height - panel.bezel
        }
    }
}
