import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: palette
    required property string path
    property var colors: ({})
    property bool refreshPending: false

    property string preset: "carbon"
    property string accentOverride: ""
    property real frameAlpha: 1.0

    readonly property var presets: ({
        carbon: ({
            frame: "#090909",
            tile: "#101010",
            hover: "#191919",
            track: "#262626",
            ink: "#ececec",
            muted: "#adadad",
            accent: "#98b5d3",
            selection: "#3d3d3d"
        }),
        nord: ({
            frame: "#242933",
            tile: "#2e3440",
            hover: "#3b4252",
            track: "#434c5e",
            ink: "#eceff4",
            muted: "#a5b1c2",
            accent: "#88c0d0",
            selection: "#4c566a"
        }),
        dracula: ({
            frame: "#1e1f29",
            tile: "#282a36",
            hover: "#343746",
            track: "#44475a",
            ink: "#f8f8f2",
            muted: "#b4b7cf",
            accent: "#bd93f9",
            selection: "#44475a"
        }),
        catppuccin: ({
            frame: "#11111b",
            tile: "#181825",
            hover: "#1e1e2e",
            track: "#313244",
            ink: "#cdd6f4",
            muted: "#a6adc8",
            accent: "#89b4fa",
            selection: "#45475a"
        })
    })

    readonly property var activePreset: presets[preset] || null
    readonly property color baseFrame: activePreset ? activePreset.frame : (colors.darker_background ?? "#090909")
    readonly property color frame: Qt.rgba(baseFrame.r, baseFrame.g, baseFrame.b, Math.max(0.0, Math.min(1.0, frameAlpha)))
    readonly property color ink: activePreset ? activePreset.ink : (colors.foreground ?? "#ececec")
    readonly property color muted: activePreset ? activePreset.muted : (colors.light_foreground ?? "#adadad")
    readonly property color accent: accentOverride ? accentOverride : (activePreset ? activePreset.accent : (colors.accent ?? "#d6d6d6"))
    // Solid Carbon keeps its stepped greys. A see-through frame lifts tiles,
    // hover, tracks, and selection with a light ink wash instead, so they stay
    // as see-through as the panel they sit on rather than reading as solid
    // black blocks.
    readonly property bool translucent: frameAlpha < 0.98
    readonly property color solidTile: activePreset ? activePreset.tile : (colors.dark_background ?? "#101010")
    readonly property color solidHover: activePreset ? activePreset.hover : (colors.background ?? "#191919")
    readonly property color solidTrack: activePreset ? activePreset.track : (colors.lighter_background ?? "#262626")
    readonly property color selectionTint: activePreset ? activePreset.selection : (colors.selection ?? "#3d3d3d")
    readonly property color tile: translucent ? Qt.rgba(ink.r, ink.g, ink.b, 0.06) : solidTile
    readonly property color hover: translucent ? Qt.rgba(ink.r, ink.g, ink.b, 0.10) : solidHover
    readonly property color track: translucent ? Qt.rgba(ink.r, ink.g, ink.b, 0.16) : solidTrack
    readonly property color selection: translucent ? Qt.rgba(ink.r, ink.g, ink.b, 0.14)
        : Qt.tint(solidTile, Qt.rgba(selectionTint.r, selectionTint.g, selectionTint.b, 0.4))

    function refresh() {
        if (reader.running) refreshPending = true;
        else reader.running = true;
    }

    Component.onCompleted: refresh()

    FileView {
        path: Quickshell.env("HOME") + "/.config/omarchy/hypershell-carbon.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const cfg = JSON.parse(text());
                palette.preset = String(cfg?.preset || "carbon");
                palette.accentOverride = String(cfg?.accent || "");
                const alpha = Number(cfg?.frameAlpha);
                palette.frameAlpha = isNaN(alpha) ? 1.0 : Math.max(0.0, Math.min(1.0, alpha));
            } catch (_) {}
        }
        onLoadFailed: {
            palette.preset = "carbon";
            palette.accentOverride = "";
            palette.frameAlpha = 1.0;
        }
    }

    FileView {
        path: palette.path
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload();
            palette.refresh();
        }
    }

    Process {
        id: reader
        command: ["python3", decodeURIComponent(Qt.resolvedUrl("notch-data.py").toString().replace(/^file:\/\//, "")), "palette", palette.path]
        stdout: StdioCollector { id: result }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try { palette.colors = JSON.parse(result.text); } catch (_) {}
            }
            if (palette.refreshPending) {
                palette.refreshPending = false;
                Qt.callLater(palette.refresh);
            }
        }
    }
}
