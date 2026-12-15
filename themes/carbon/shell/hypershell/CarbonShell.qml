import "../omarchy/plugins/bar"
import QtQuick
import "top-panel" as TopPanelComponents
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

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
        enabledForTheme: shell.themeActive && zoneMap.topLeft.module !== "notifications"
        blockedByFullscreen: shell.underFullscreen
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        zoneId: "topLeft"
        triggerMode: zoneMap.topLeft.triggerMode
        title: zoneMap.topLeft.title
        widgetIds: zoneMap.topLeft.widgetIds
        barAdapter: omarchyBarAdapter
    }

    CornerZoneWindow {
        id: bottomLeftCorner
        targetScreen: shell.targetScreen
        enabledForTheme: false
        blockedByFullscreen: shell.underFullscreen
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        zoneId: "bottomLeft"
        moduleName: zoneMap.bottomLeft.module
        bottomInset: (shell.dockBarActive && !shell.barHiddenByToggle && shell.dockPosition === "bottom") ? (shell.bottomBarHeight - shell.bezel) : 0
        triggerMode: zoneMap.bottomLeft.triggerMode
        title: zoneMap.bottomLeft.title
        widgetIds: zoneMap.bottomLeft.widgetIds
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
        triggerMode: zoneMap.topCenter.triggerMode
        configuredWidgetIds: zoneMap.topCenter.widgetIds
    }
}
