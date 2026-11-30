import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Item {
    id: shell

    property string colorsPath: decodeURIComponent(Qt.resolvedUrl("../colors.toml").toString().replace(/^file:\/\//, ""))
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
    readonly property ShellScreen targetScreen: Quickshell.screens[0] ?? null

    Behavior on bottomFrameRadius {
        enabled: shell.motionEnabled && shell.gapModeReady
        NumberAnimation { duration: shell.gapTransitionMs; easing.type: Easing.InOutSine }
    }

    CarbonPalette {
        id: carbonPalette
        path: shell.colorsPath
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

    BottomDock {
        id: bottomPanel
        targetScreen: shell.targetScreen
        themeActive: shell.themeActive
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
        frameCornerRadius: shell.bottomFrameRadius
        today: clock.date
    }

    NotificationCorner {
        targetScreen: shell.targetScreen
        enabledForTheme: shell.themeActive
        blockedByFullscreen: bottomPanel.underFullscreen
        motionEnabled: shell.motionEnabled
        themePalette: carbonPalette
        bezel: shell.bezel
        curveRadius: shell.frameRadius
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

    TopPanel {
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
    }
}
