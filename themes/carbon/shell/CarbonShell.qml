import QtQuick
import "top-panel" as TopPanelComponents
import "dock" as DockComponents
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Item {
    id: shell

    property string colorsPath: decodeURIComponent(Qt.resolvedUrl("../colors.toml").toString().replace(/^file:\/\//, ""))
    property var hostShell: null
    property var hostBarWidgetRegistry: null
    property var hostBarConfig: ({})
    property bool barHiddenByToggle: false
    readonly property alias barAdapter: omarchyBarAdapter
    readonly property int dockHeight: bottomPanel.visible ? bottomPanel.rowHeight : 0
    readonly property color frameColor: carbonPalette.frame
    readonly property int bezel: 5
    readonly property int frameRadius: 8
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

    function toggleBottomCalendar() {
        bottomPanel.calendarOpen = !bottomPanel.calendarOpen;
    }

    function setBottomCalendarOpen(open) {
        bottomPanel.calendarOpen = !!open;
    }

    function isBottomCalendarOpen() {
        return bottomPanel.calendarOpen;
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
        barHidden: shell.barHiddenByToggle || shell.dockHeight === 0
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

    DockComponents.BottomDock {
        id: bottomPanel
        targetScreen: shell.targetScreen
        themeActive: shell.themeActive
        barHiddenByToggle: shell.barHiddenByToggle
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        frameCornerRadius: shell.bottomFrameRadius
        today: clock.date
        barAdapter: omarchyBarAdapter
        leftWidgetIds: zoneMap.bottomLeft.widgetIds
        bottomLeftZone: bottomLeftCorner
    }

    NotificationCorner {
        readonly property string noticeZone: zoneMap.zoneForModule("notifications") || "topRight"
        targetScreen: shell.targetScreen
        enabledForTheme: shell.themeActive
        blockedByFullscreen: bottomPanel.underFullscreen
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
        blockedByFullscreen: bottomPanel.underFullscreen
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
        enabledForTheme: shell.themeActive && zoneMap.bottomLeft.module !== "notifications"
        blockedByFullscreen: bottomPanel.underFullscreen
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        bottomInset: shell.dockHeight > 0 ? (shell.dockHeight - shell.bezel) : 0
        zoneId: "bottomLeft"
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

    DesktopFrame {
        targetScreen: shell.targetScreen
        themeActive: shell.themeActive
        frameColor: shell.frameColor
        bezel: shell.bezel
        frameRadius: shell.frameRadius
        bottomFrameRadius: shell.bottomFrameRadius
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
        themePalette: carbonPalette
        timeLabel: Qt.formatTime(clock.date, "HH:mm")
        barAdapter: omarchyBarAdapter
        triggerMode: zoneMap.topCenter.triggerMode
        configuredWidgetIds: zoneMap.topCenter.widgetIds
    }
}
