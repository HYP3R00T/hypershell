import "../omarchy/plugins/bar"
import QtQuick
import "top-panel" as TopPanelComponents
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Item {
    id: shell

    property string colorsPath: decodeURIComponent(Qt.resolvedUrl("../../colors.toml").toString().replace(/^file:\/\//, ""))
    property var hostShell: null
    property var hostBarWidgetRegistry: null
    property var hostBarConfig: ({})
    property bool barHiddenByToggle: false
    readonly property alias barAdapter: omarchyBarAdapter
    // Omarchy owns the dock as a separate service; fullscreen checks still
    // protect corner surfaces.
    readonly property HyprlandMonitor monitor: targetScreen ? Hyprland.monitorFor(targetScreen) : null
    readonly property int workspaceId: monitor?.activeWorkspace?.id ?? -1
    readonly property bool underFullscreen: Hyprland.toplevels.values.some(window =>
        window.workspace?.id === workspaceId && ((Number(window.lastIpcObject?.fullscreen) & 2) !== 0
            || window.wayland?.fullscreen === true))
    readonly property color frameColor: carbonPalette.frame
    readonly property int bezel: 5
    readonly property int frameRadius: 8
    readonly property int bottomBarHeight: 42
    property string dockPosition: "bottom"
    property bool dockBarActive: true
    property bool motionEnabled: false
    property bool gapless: false
    property bool gapModeReady: false
    property real bottomFrameRadius: gapless ? 0 : frameRadius
    readonly property int gapTransitionMs: 340
    property bool themeActive: false
    onThemeActiveChanged: {
        if (!themeActive) {
            omarchyBarAdapter.shuttingDown();
            // Closing a built-in panel can queue service updates. Let those
            // callbacks run before destroying its widget instance.
            Qt.callLater(() => {
                if (!shell.themeActive)
                    omarchyBarAdapter.widgetsEnabled = false;
            });
        } else {
            omarchyBarAdapter.widgetsEnabled = true;
        }
    }
    readonly property ShellScreen targetScreen: Quickshell.screens[0] ?? null

    Behavior on bottomFrameRadius {
        enabled: shell.motionEnabled && shell.gapModeReady
        NumberAnimation { duration: shell.gapTransitionMs; easing.type: Easing.InOutSine }
    }

    CarbonPalette {
        id: carbonPalette
        path: shell.colorsPath
    }

    CarbonZoneMap {
        id: zoneMap
    }

    // The notch's zone (bar.carbon.notch in shell.json) and the widgets that
    // bar.layout moves into corner drawers with a "zone" key.
    readonly property string notchZone: zoneMap.notchZone(shell.hostBarConfig)
    readonly property var notchPlacement: zoneMap.configFor(notchZone)
    readonly property var topLeftWidgets: notchZone === "topLeft" ? [] : zoneMap.widgetsForZone(shell.hostBarConfig, "topLeft")
    readonly property var bottomLeftWidgets: notchZone === "bottomLeft" ? [] : zoneMap.widgetsForZone(shell.hostBarConfig, "bottomLeft")

    OmarchyBarAdapter {
        id: omarchyBarAdapter
        hostShell: shell.hostShell
        barWidgetRegistry: shell.hostBarWidgetRegistry
        barConfig: shell.hostBarConfig
        themePalette: carbonPalette
        position: "top"
        barSize: shell.bezel + 30
        barHidden: shell.barHiddenByToggle
    }

    Process {
        id: barHiddenProbe
        running: true
        command: ["test", "-f", Quickshell.env("HOME") + "/.local/state/omarchy/toggles/bar-off"]
        onExited: exitCode => {
            shell.barHiddenByToggle = exitCode === 0;
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/omarchy/toggles"
        watchChanges: true
        printErrors: false
        onFileChanged: barHiddenProbe.running = true
    }

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme.name"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: shell.themeActive = ["carbon", "linear-carbon"].includes(text().trim())
        onLoadFailed: shell.themeActive = false
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    NotificationCorner {
        id: notificationCorner
        readonly property string noticeZone: zoneMap.zoneForModule("notifications") || "topRight"
        targetScreen: shell.targetScreen
        enabledForTheme: shell.themeActive
        blockedByFullscreen: shell.underFullscreen
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        zoneId: noticeZone
        triggerMode: zoneMap.configFor(noticeZone).triggerMode
    }

    CornerZoneWindow {
        id: topLeftCorner
        targetScreen: shell.targetScreen
        // An unassigned zone draws and opens nothing.
        enabledForTheme: shell.themeActive && shell.topLeftWidgets.length > 0
        blockedByFullscreen: shell.underFullscreen
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        zoneId: "topLeft"
        triggerMode: zoneMap.configFor("topLeft").triggerMode
        widgetIds: shell.topLeftWidgets
        barAdapter: omarchyBarAdapter
    }

    CornerZoneWindow {
        id: bottomLeftCorner
        targetScreen: shell.targetScreen
        enabledForTheme: shell.themeActive && shell.bottomLeftWidgets.length > 0
        blockedByFullscreen: shell.underFullscreen
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        zoneId: "bottomLeft"
        bottomInset: (shell.dockBarActive && !shell.barHiddenByToggle && shell.dockPosition === "bottom") ? (shell.bottomBarHeight - shell.bezel) : 0
        triggerMode: zoneMap.configFor("bottomLeft").triggerMode
        widgetIds: shell.bottomLeftWidgets
        barAdapter: omarchyBarAdapter
    }

    Process {
        id: checkMotion
        command: ["hyprctl", "-j", "getoption", "animations:enabled"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    shell.motionEnabled = JSON.parse(text).bool === true;
                } catch (_) {
                    shell.motionEnabled = false;
                }
            }
        }
    }

    Process {
        id: checkGapless
        command: ["test", "-f", Quickshell.env("HOME") + "/.local/state/omarchy/toggles/hypr/window-no-gaps.lua"]
        running: true
        onExited: exitCode => {
            shell.gapless = exitCode === 0;
            shell.gapModeReady = true;
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                checkMotion.running = true;
                checkGapless.running = true;
            }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const cfg = JSON.parse(text());
                const pos = String(cfg?.dock?.position || "bottom");
                const vis = String(cfg?.dock?.visibility || "always");
                shell.dockPosition = ["bottom", "left", "right", "top"].includes(pos) ? pos : "bottom";
                shell.dockBarActive = vis !== "off" && vis !== "hidden";
            } catch (_) {}
        }
    }

    DesktopFrame {
        targetScreen: shell.targetScreen
        themeActive: shell.themeActive
        frameColor: shell.frameColor
        bezel: shell.bezel
        frameRadius: shell.frameRadius
        bottomFrameRadius: shell.bottomFrameRadius
        dockPosition: shell.dockPosition
        dockBarActive: shell.dockBarActive && !shell.barHiddenByToggle
        dockBarThickness: shell.bottomBarHeight
        notifCutH: notificationCorner.bezelCutHeight
    }

    TopPanelComponents.TopPanel {
        targetScreen: shell.targetScreen
        themeActive: shell.themeActive
        motionEnabled: shell.motionEnabled
        gapless: shell.gapless
        gapModeReady: shell.gapModeReady
        gapTransitionMs: shell.gapTransitionMs
        bezel: shell.bezel
        frameRadius: shell.frameRadius
        bottomFrameRadius: shell.bottomFrameRadius
        dockPosition: shell.dockPosition
        dockBarActive: shell.dockBarActive && !shell.barHiddenByToggle
        dockBarThickness: shell.bottomBarHeight
        notifCutW: notificationCorner.bezelCutWidth
        themePalette: carbonPalette
        timeLabel: Qt.formatTime(clock.date, "HH:mm")
        barAdapter: omarchyBarAdapter
        edge: shell.notchPlacement.edge
        align: shell.notchPlacement.align
        triggerMode: zoneMap.configFor("topCenter").triggerMode
        hiddenWidgetIds: shell.topLeftWidgets.concat(shell.bottomLeftWidgets)
    }

    // The top bezel, drawn here while the notch sits on another edge.
    TopPanelComponents.TopBezel {
        targetScreen: shell.targetScreen
        themeActive: shell.themeActive && shell.notchPlacement.edge !== "top"
        themePalette: carbonPalette
        bezel: shell.bezel
        frameRadius: shell.frameRadius
        dockPosition: shell.dockPosition
        dockBarActive: shell.dockBarActive && !shell.barHiddenByToggle
        dockBarThickness: shell.bottomBarHeight
        notifCutW: notificationCorner.bezelCutWidth
    }

    // Keeps windows clear of a notch on the bottom edge.
    PanelWindow {
        screen: shell.targetScreen
        visible: shell.themeActive && shell.notchPlacement.edge === "bottom" && !shell.gapless
        anchors { left: true; right: true; bottom: true }
        implicitHeight: 1
        color: "transparent"
        exclusiveZone: 30
        // Overlay, so Hyprland places it after the dock: a reserve placed
        // first would push the dock up by its own height.
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "carbon-notch-reserve"
        mask: Region {}
    }
}
