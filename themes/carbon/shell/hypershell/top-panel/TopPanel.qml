import "../../omarchy/plugins/bar"
import QtQuick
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
    required property CarbonPalette themePalette
    required property string timeLabel
    property OmarchyBarAdapter barAdapter: null
    property string triggerMode: "both"
    property var configuredWidgetIds: []

    screen: panel.targetScreen
    visible: panel.themeActive
    color: "transparent"
    anchors { left: true; top: true; right: true }
    implicitHeight: Math.min(580, screen?.height ?? 580)
    exclusiveZone: panel.bezel + (panel.gapless ? 0 : activity.collapsedHeight)
    WlrLayershell.namespace: "omarchy-top-preview"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: activity.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region {
        item: notchHitArea
        bottomLeftRadius: panel.notchReveal > 0 ? activity.curveRadius : 0
        bottomRightRadius: bottomLeftRadius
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

    Rectangle {
        width: parent.width
        height: panel.bezel
        color: panel.themePalette.frame
    }

    HyprlandFocusGrab {
        active: panel.themeActive && activity.pinned
        windows: [panel]
        onCleared: activity.dismiss()
    }

    // One continuous hover area joins the frame edge and the notch header.
    MouseArea {
        id: notchHitArea
        anchors.horizontalCenter: parent.horizontalCenter
        y: panel.gapless ? 0 : panel.bezel
        width: activity.width
        height: (panel.gapless ? panel.bezel : 0) + Math.max(
            activity.height * panel.notchReveal,
            panel.notchShown ? activity.collapsedHeight : 0)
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
        anchors.horizontalCenter: parent.horizontalCenter
        y: panel.bezel
        width: activity.width + 2 * panel.frameRadius
        height: activity.height
        clip: true

        TopPanelContent {
            id: activity
            anchors.horizontalCenter: parent.horizontalCenter
            y: -height * (1 - panel.notchReveal)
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
            configuredWidgetIds: panel.configuredWidgetIds
            availableHeight: panel.height - panel.bezel
        }
    }
}
