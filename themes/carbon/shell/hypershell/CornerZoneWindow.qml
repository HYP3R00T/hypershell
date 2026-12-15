pragma ComponentBehavior: Bound
import "../omarchy/plugins/bar"

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Generic 3-state corner zone window (topLeft, topRight, bottomLeft, bottomRight)
// that stays invisible until hovered/clicked and expands inward toward screen center.
PanelWindow { // qmllint disable uncreatable-type
    id: corner

    required property ShellScreen targetScreen
    required property CarbonPalette themePalette
    required property bool enabledForTheme
    required property bool blockedByFullscreen
    required property bool motionEnabled
    required property int bezel
    required property int curveRadius
    property string zoneId: "topLeft"
    property string moduleName: "placeholder"
    property string triggerMode: "both"
    property string title: "Corner"
    property int bottomInset: 0
    property var widgetIds: []
    property OmarchyBarAdapter barAdapter: null
    property bool externalHovered: false

    readonly property bool useOmarchyWidgets: !!(barAdapter && barAdapter.barWidgetRegistry
        && Object.keys(barAdapter.barWidgetRegistry.widgets || {}).length > 0)
    readonly property bool isTop: zoneState.isTop
    readonly property bool isRight: zoneState.isRight

    ZoneState {
        id: zoneState
        zoneId: corner.zoneId
        triggerMode: corner.triggerMode
        motionEnabled: corner.motionEnabled
    }

    function setExternalHover(active) {
        if (!zoneState.allowsHover) return;
        if (active) {
            hoverLeaveDelay.stop();
            zoneState.setHovered(true);
        } else {
            hoverLeaveDelay.restart();
        }
    }

    function toggleExternalExpanded() {
        if (!zoneState.allowsClick) return;
        if (zoneState.expandActive) {
            zoneState.dismiss();
        } else {
            zoneState.openExpanded();
            pane.forceActiveFocus();
        }
    }

    screen: targetScreen
    visible: enabledForTheme && !!targetScreen && !blockedByFullscreen
    onVisibleChanged: if (!visible) zoneState.dismiss()
    anchors { top: corner.isTop; bottom: !corner.isTop; left: !corner.isRight; right: corner.isRight }
    implicitWidth: Math.min(340 + bezel + curveRadius, targetScreen?.width ?? 340)
    implicitHeight: Math.min(340 + bezel + bottomInset + curveRadius, targetScreen?.height ?? 340)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "linear-carbon-corner-" + zoneId
    WlrLayershell.keyboardFocus: zoneState.expandActive ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region {
        item: hotCorner
        Region { item: zoneState.open ? drawer : null }
    }

    HyprlandFocusGrab {
        active: corner.visible && zoneState.expandActive
        windows: [corner]
        onCleared: zoneState.dismiss()
    }

    Timer {
        id: hoverLeaveDelay
        interval: 150
        onTriggered: {
            if (!pointer.hovered && !corner.externalHovered)
                zoneState.setHovered(false);
        }
    }

    FocusScope {
        id: pane
        anchors.fill: parent
        Keys.onEscapePressed: zoneState.dismiss()

        TapHandler {
            enabled: zoneState.allowsClick
            onTapped: eventPoint => {
                const triggerPoint = hotCorner.mapFromItem(pane, eventPoint.position);
                if (zoneState.expandActive && hotCorner.contains(triggerPoint)) {
                    zoneState.dismiss();
                } else {
                    zoneState.openExpanded();
                    pane.forceActiveFocus();
                }
            }
        }

        HoverHandler {
            id: pointer
            enabled: zoneState.allowsHover
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onHoveredChanged: {
                if (hovered) {
                    hoverLeaveDelay.stop();
                    zoneState.setHovered(true);
                } else {
                    hoverLeaveDelay.restart();
                }
            }
        }

        Shape {
            id: silhouette
            anchors.fill: parent
            visible: drawer.visible
            preferredRendererType: Shape.CurveRenderer
            transform: Scale {
                origin.x: silhouette.width / 2
                origin.y: silhouette.height / 2
                xScale: corner.isRight ? 1 : -1
                yScale: corner.isTop ? 1 : -1
            }

            readonly property real leftEdge: corner.isRight ? drawer.x : (width - (drawer.x + drawer.width))
            readonly property real rightEdge: width - corner.bezel
            readonly property real topEdge: corner.isTop ? corner.bezel : (corner.bezel + corner.bottomInset)
            readonly property real bottomEdge: corner.isTop ? (drawer.y + drawer.height) : (height - drawer.y)
            readonly property real curve: Math.max(0, Math.min(corner.curveRadius,
                (rightEdge - leftEdge) / 2, (bottomEdge - topEdge) / 2))

            // Keep both curves tangent to the visible bezel and overlap it by one pixel.
            ShapePath {
                fillColor: corner.themePalette.frame
                strokeWidth: -1
                startX: silhouette.leftEdge - silhouette.curve
                startY: silhouette.topEdge - 1

                PathLine { x: silhouette.leftEdge - silhouette.curve; y: silhouette.topEdge }
                PathArc {
                    x: silhouette.leftEdge
                    y: silhouette.topEdge + silhouette.curve
                    radiusX: silhouette.curve
                    radiusY: silhouette.curve
                }
                PathLine { x: silhouette.leftEdge; y: silhouette.bottomEdge - silhouette.curve }
                PathArc {
                    x: silhouette.leftEdge + silhouette.curve
                    y: silhouette.bottomEdge
                    radiusX: silhouette.curve
                    radiusY: silhouette.curve
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: silhouette.rightEdge - silhouette.curve; y: silhouette.bottomEdge }
                PathArc {
                    x: silhouette.rightEdge
                    y: silhouette.bottomEdge + silhouette.curve
                    radiusX: silhouette.curve
                    radiusY: silhouette.curve
                }
                PathLine { x: silhouette.rightEdge + 1; y: silhouette.bottomEdge + silhouette.curve }
                PathLine { x: silhouette.rightEdge + 1; y: silhouette.topEdge - 1 }
                PathLine { x: silhouette.leftEdge - silhouette.curve; y: silhouette.topEdge - 1 }
            }
        }

        Item {
            id: drawer
            readonly property real targetWidth: zoneState.expandActive
                ? Math.max(220, contentCol.implicitWidth + 24)
                : Math.max(150, hoverRow.implicitWidth + 24)
            readonly property real targetHeight: zoneState.expandActive
                ? Math.max(64, contentCol.implicitHeight + 20)
                : Math.max(38, hoverRow.implicitHeight + 16)
            readonly property real progress: zoneState.expandActive
                ? Math.max(zoneState.hoverProgress, zoneState.expandProgress)
                : zoneState.hoverProgress

            visible: width > 1 && height > 1
            clip: true
            anchors {
                top: corner.isTop ? parent.top : undefined
                bottom: !corner.isTop ? parent.bottom : undefined
                left: !corner.isRight ? parent.left : undefined
                right: corner.isRight ? parent.right : undefined
            }
            anchors.topMargin: corner.isTop ? Math.max(0, corner.bezel - 1) : 0
            anchors.bottomMargin: !corner.isTop ? Math.max(0, corner.bezel + corner.bottomInset - 1) : 0
            anchors.leftMargin: !corner.isRight ? Math.max(0, corner.bezel - 1) : 0
            anchors.rightMargin: corner.isRight ? Math.max(0, corner.bezel - 1) : 0
            width: targetWidth * progress
            height: targetHeight * progress

            Row {
                id: hoverRow
                visible: !zoneState.expandActive && zoneState.hoverProgress > 0.1
                anchors.centerIn: parent
                spacing: 8

                Label {
                    text: corner.title
                    textFormat: Text.PlainText
                    color: corner.themePalette.ink
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
                Label {
                    text: zoneState.allowsClick ? "· click" : ""
                    textFormat: Text.PlainText
                    color: corner.themePalette.muted
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                }
            }

            Column {
                id: contentCol
                visible: zoneState.expandActive
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                Label {
                    text: corner.title
                    textFormat: Text.PlainText
                    color: corner.themePalette.ink
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Flow {
                    width: Math.max(196, contentCol.width)
                    spacing: 6
                    visible: corner.useOmarchyWidgets && corner.widgetIds.length > 0

                    Repeater {
                        model: corner.useOmarchyWidgets ? corner.widgetIds : []
                        delegate: OmarchyWidgetHost {
                            required property var modelData
                            required property int index
                            adapter: corner.barAdapter
                            entry: ({ id: String(modelData || "") })
                            region: corner.zoneId
                            orderIndex: index
                            fixedEdge: corner.isRight ? "end" : "start"
                        }
                    }
                }

                CarbonSettingsPanel {
                    id: settingsPanel
                    visible: corner.moduleName === "carbon-settings"
                    themePalette: corner.themePalette
                    onDismissRequested: zoneState.dismiss()
                }

                Label {
                    visible: corner.moduleName !== "carbon-settings" && (!corner.useOmarchyWidgets || corner.widgetIds.length === 0)
                    text: "Empty zone · assign widgetIds in CarbonZoneMap.qml"
                    textFormat: Text.PlainText
                    color: corner.themePalette.muted
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    width: Math.max(196, contentCol.width)
                }
            }
        }

        Item {
            id: hotCorner
            anchors {
                top: corner.isTop ? parent.top : undefined
                bottom: !corner.isTop ? parent.bottom : undefined
                left: !corner.isRight ? parent.left : undefined
                right: corner.isRight ? parent.right : undefined
            }
            width: !corner.isTop && corner.bottomInset > 0 ? 48 : 28
            height: !corner.isTop && corner.bottomInset > 0 ? Math.max(36, corner.bottomInset + corner.bezel) : 28
        }
    }
}
