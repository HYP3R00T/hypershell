pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// Frameshell-inspired two-column Carbon Theme & Shell Settings panel:
// left category sidebar + right scrollable pane with section headers and
// grouped dark setting cards.
RowLayout {
    id: panel

    signal dismissRequested()

    property int activeTab: 0
    property string dockPosition: "bottom"
    property string dockBackground: "auto"
    property string dockVisibility: "always"
    property string currentPreset: "carbon"
    property string currentAccent: ""
    property real currentFrameAlpha: 1.0
    property bool currentBlur: true
    property int currentFontSize: Math.round(12 * Commons.Style.fontScale)

    readonly property var tabs: [
        { label: "Appearance", glyph: "󰏘", subtitle: "Choose the color palette and accent used across Carbon surfaces." },
        { label: "Transparency", glyph: "󰂵", subtitle: "Control frame and dock opacity across the desktop border and bars." },
        { label: "Dock", glyph: "󰀻", subtitle: "Position and visibility for Carbon's extended Omarchy dock bar." },
        { label: "Shell", glyph: "󰒓", subtitle: "Typography scale and quick shell actions for Carbon." }
    ]

    readonly property var accentSwatches: [
        { label: "Blue", hex: "#98b5d3" },
        { label: "Mauve", hex: "#b8a3cb" },
        { label: "Green", hex: "#a0bf9d" },
        { label: "Peach", hex: "#d5a479" },
        { label: "Rose", hex: "#db9191" },
        { label: "Cyan", hex: "#8dbfba" },
        { label: "Mono", hex: "#d6d6d6" }
    ]

    readonly property var presets: ({
        carbon: ({ frame: "#090909", tile: "#101010", hover: "#191919", track: "#262626", ink: "#ececec", muted: "#adadad", accent: "#98b5d3", selection: "#3d3d3d" }),
        nord: ({ frame: "#242933", tile: "#2e3440", hover: "#3b4252", track: "#434c5e", ink: "#eceff4", muted: "#a5b1c2", accent: "#88c0d0", selection: "#4c566a" }),
        dracula: ({ frame: "#1e1f29", tile: "#282a36", hover: "#343746", track: "#44475a", ink: "#f8f8f2", muted: "#b4b7cf", accent: "#bd93f9", selection: "#44475a" }),
        catppuccin: ({ frame: "#11111b", tile: "#181825", hover: "#1e1e2e", track: "#313244", ink: "#cdd6f4", muted: "#a6adc8", accent: "#89b4fa", selection: "#45475a" })
    })
    readonly property var activePal: presets[currentPreset] || presets.carbon
    readonly property var themePalette: ({
        frame: activePal.frame,
        tile: activePal.tile,
        hover: activePal.hover,
        track: activePal.track,
        ink: activePal.ink,
        muted: activePal.muted,
        accent: currentAccent || activePal.accent,
        selection: activePal.selection
    })

    spacing: 16
    implicitWidth: 740
    implicitHeight: 500

    function syncOmarchyShellToml() {
        const pal = presets[currentPreset] || presets.carbon;
        const acc = currentAccent || pal.accent;
        const script = [
            "import pathlib, re, sys",
            "p = pathlib.Path.home() / '.local/state/omarchy/current/theme/shell.toml'",
            "if not p.exists(): sys.exit(0)",
            "t = p.read_text()",
            "frame, tile, hover, track, ink, muted, acc, alpha = sys.argv[1:9]",
            "def rep(sec, key, val):",
            "  nonlocal t",
            "  pat = rf'(\\[{sec}\\][^\\[]*?^{key}\\s*=\\s*)([^\\n]+)'",
            "  t = re.sub(pat, rf'\\g<1>{val}', t, count=1, flags=re.M | re.S)",
            "rep('bar', 'background', f'\"{frame}\"')",
            "rep('bar', 'background-alpha', alpha)",
            "rep('bar', 'text', f'\"{ink}\"')",
            "rep('popups', 'background', f'\"{tile}\"')",
            "rep('popups', 'text', f'\"{ink}\"')",
            "rep('popups', 'border', f'\"{track}\"')",
            "rep('menu', 'background', f'\"{frame}\"')",
            "rep('menu', 'text', f'\"{ink}\"')",
            "rep('menu', 'selected-background', f'\"{hover}\"')",
            "rep('menu', 'selected-text', f'\"{acc}\"')",
            "rep('launcher', 'background', f'\"{tile}\"')",
            "rep('launcher', 'text', f'\"{ink}\"')",
            "rep('launcher', 'selected-background', f'\"{hover}\"')",
            "rep('launcher', 'selected-text', f'\"{acc}\"')",
            "rep('notifications', 'background', f'\"{tile}\"')",
            "rep('notifications', 'text', f'\"{ink}\"')",
            "rep('notifications', 'countdown', f'\"{acc}\"')",
            "p.write_text(t)"
        ].join("\n");
        tomlSyncProc.command = ["python3", "-c", script, pal.frame, pal.tile, pal.hover, pal.track, pal.ink, pal.muted, acc, String(currentFrameAlpha)];
        tomlSyncProc.running = true;
    }

    function saveCarbonPref(key, value) {
        const script = [
            "import json, pathlib, sys",
            "p = pathlib.Path.home() / '.config/omarchy/hypershell-carbon.json'",
            "d = json.loads(p.read_text()) if p.exists() else {}",
            "d[sys.argv[1]] = json.loads(sys.argv[2])",
            "p.parent.mkdir(parents=True, exist_ok=True)",
            "p.write_text(json.dumps(d, indent=2) + '\\n')"
        ].join("\n");
        saveProc.command = ["python3", "-c", script, key, JSON.stringify(value)];
        saveProc.running = true;
        if (key === "preset" || key === "accent" || key === "frameAlpha")
            syncOmarchyShellToml();
    }

    function applyFrameAlpha(alpha, syncDock) {
        currentFrameAlpha = Math.max(0.0, Math.min(1.0, Math.round(alpha * 20) / 20));
        saveCarbonPref("frameAlpha", currentFrameAlpha);
        if (syncDock) {
            const bg = currentFrameAlpha >= 0.92 ? "auto" : currentFrameAlpha <= 0.08 ? "none" : "glassy";
            Quickshell.execDetached(["omarchy", "dock", "background", bg]);
        }
    }

    function applyAccent(hex) {
        currentAccent = hex;
        saveCarbonPref("accent", hex);
        const bare = String(hex).replace(/^#/, "");
        if (/^[0-9a-fA-F]{6}$/.test(bare))
            Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", "rgb(" + bare + ")"]);
    }

    function applyBlur(enabled) {
        currentBlur = !!enabled;
        saveCarbonPref("blur", currentBlur);
        Quickshell.execDetached(["hyprctl", "reload"]);
    }

    function resetDefaults() {
        currentPreset = "carbon";
        currentAccent = "";
        currentFrameAlpha = 1.0;
        currentBlur = true;
        const script = [
            "import json, pathlib",
            "p = pathlib.Path.home() / '.config/omarchy/hypershell-carbon.json'",
            "p.parent.mkdir(parents=True, exist_ok=True)",
            "p.write_text(json.dumps({'preset': 'carbon', 'accent': '', 'frameAlpha': 1.0, 'blur': True}, indent=2) + '\\n')"
        ].join("\n");
        saveProc.command = ["python3", "-c", script];
        saveProc.running = true;
        syncOmarchyShellToml();
        Quickshell.execDetached(["omarchy", "dock", "background", "auto"]);
        Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", "rgb(666666)"]);
        Quickshell.execDetached(["hyprctl", "reload"]);
    }

    function setFontSize(size) {
        currentFontSize = size;
        const script = [
            "import pathlib, re, sys",
            "p = pathlib.Path.home() / '.config/omarchy/shell.toml'",
            "text = p.read_text() if p.exists() else ''",
            "sz = sys.argv[1]",
            "if '[font]' in text:",
            "  if re.search(r'^base-size\\s*=.*$', text, re.M):",
            "    text = re.sub(r'^base-size\\s*=.*$', f'base-size = {sz}', text, count=1, flags=re.M)",
            "  else:",
            "    text = text.replace('[font]', f'[font]\\nbase-size = {sz}', 1)",
            "else:",
            "  text = text.rstrip() + f'\\n\\n[font]\\nbase-size = {sz}\\n'",
            "p.parent.mkdir(parents=True, exist_ok=True)",
            "p.write_text(text)"
        ].join("\n");
        saveProc.command = ["python3", "-c", script, String(size)];
        saveProc.running = true;
    }

    Process { id: saveProc }
    Process { id: tomlSyncProc }

    FileView {
        path: Quickshell.env("HOME") + "/.config/omarchy/hypershell-carbon.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const cfg = JSON.parse(text());
                panel.currentPreset = String(cfg?.preset || "carbon");
                panel.currentAccent = String(cfg?.accent || "");
                const alpha = Number(cfg?.frameAlpha);
                panel.currentFrameAlpha = isNaN(alpha) ? 1.0 : Math.max(0.0, Math.min(1.0, alpha));
                panel.currentBlur = cfg?.blur !== false;
            } catch (_) {}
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
                panel.dockPosition = String(cfg?.dock?.position || "bottom");
                panel.dockBackground = String(cfg?.dock?.background || "auto");
                panel.dockVisibility = String(cfg?.dock?.visibility || "always");
            } catch (_) {}
        }
    }

    component ChoiceChip: Controls.Button {
        id: chip
        property bool active: false
        property string labelText: ""
        Layout.fillWidth: true
        implicitHeight: 34
        padding: 0
        hoverEnabled: true
        background: Rectangle {
            radius: 7
            color: chip.active ? panel.themePalette.accent
                : chip.hovered ? panel.themePalette.hover : panel.themePalette.frame
            border.width: 1
            border.color: chip.active ? panel.themePalette.accent : panel.themePalette.track
        }
        contentItem: Text {
            text: chip.labelText
            textFormat: Text.PlainText
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Math.round(12 * Commons.Style.fontScale)
            font.weight: chip.active ? Font.DemiBold : Font.Normal
            color: chip.active ? panel.themePalette.frame : panel.themePalette.ink
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    component SettingCard: Rectangle {
        id: card
        property string titleText: ""
        property string descText: ""
        default property alias body: bodyCol.data
        Layout.fillWidth: true
        implicitHeight: cardCol.implicitHeight + 28
        radius: 10
        color: panel.themePalette.tile
        border.width: 1
        border.color: panel.themePalette.track

        ColumnLayout {
            id: cardCol
            anchors { left: parent.left; right: parent.right; top: parent.top }
            anchors.margins: 14
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: card.titleText
                    color: panel.themePalette.ink
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.round(13 * Commons.Style.fontScale)
                    font.weight: Font.DemiBold
                }
                Text {
                    visible: card.descText !== ""
                    Layout.fillWidth: true
                    text: card.descText
                    color: panel.themePalette.muted
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.round(11 * Commons.Style.fontScale)
                    wrapMode: Text.Wrap
                }
            }

            ColumnLayout {
                id: bodyCol
                Layout.fillWidth: true
                spacing: 8
            }
        }
    }

    // Left category sidebar
    Rectangle {
        Layout.preferredWidth: 185
        Layout.fillHeight: true
        radius: 10
        color: panel.themePalette.tile
        border.width: 1
        border.color: panel.themePalette.track

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            Text {
                Layout.leftMargin: 8
                Layout.topMargin: 4
                Layout.bottomMargin: 8
                text: "Carbon"
                color: panel.themePalette.ink
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(15 * Commons.Style.fontScale)
                font.weight: Font.Bold
            }

            Repeater {
                model: panel.tabs
                delegate: Controls.Button {
                    id: navBtn
                    required property var modelData
                    required property int index
                    readonly property bool selected: panel.activeTab === index
                    Layout.fillWidth: true
                    implicitHeight: 38
                    padding: 0
                    hoverEnabled: true
                    onClicked: panel.activeTab = index
                    background: Rectangle {
                        radius: 8
                        color: navBtn.selected ? panel.themePalette.selection
                            : navBtn.hovered ? panel.themePalette.hover : "transparent"
                    }
                    contentItem: RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10
                        Text {
                            text: navBtn.modelData.glyph
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.round(14 * Commons.Style.fontScale)
                            color: navBtn.selected ? panel.themePalette.accent : panel.themePalette.muted
                        }
                        Text {
                            Layout.fillWidth: true
                            text: navBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.round(12 * Commons.Style.fontScale)
                            font.weight: navBtn.selected ? Font.DemiBold : Font.Normal
                            color: navBtn.selected ? panel.themePalette.ink : panel.themePalette.muted
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    // Right settings content pane
    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: rightCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: rightCol
            width: parent.width
            spacing: 14

            // Centered section title + subtitle (Frameshell style)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                spacing: 4

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: panel.tabs[panel.activeTab].label
                    color: panel.themePalette.ink
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.round(18 * Commons.Style.fontScale)
                    font.weight: Font.Bold
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    text: panel.tabs[panel.activeTab].subtitle
                    color: panel.themePalette.muted
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.round(11 * Commons.Style.fontScale)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
            }

            // Tab 0: Appearance
            ColumnLayout {
                visible: panel.activeTab === 0
                Layout.fillWidth: true
                spacing: 12

                SettingCard {
                    titleText: "Color Palette"
                    descText: "Switch Carbon's surface palette across the frame, dock, notch, and corners."

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8
                        ChoiceChip { labelText: "Carbon"; active: panel.currentPreset === "carbon"; onClicked: { panel.currentPreset = "carbon"; panel.saveCarbonPref("preset", "carbon"); } }
                        ChoiceChip { labelText: "Nord"; active: panel.currentPreset === "nord"; onClicked: { panel.currentPreset = "nord"; panel.saveCarbonPref("preset", "nord"); } }
                        ChoiceChip { labelText: "Dracula"; active: panel.currentPreset === "dracula"; onClicked: { panel.currentPreset = "dracula"; panel.saveCarbonPref("preset", "dracula"); } }
                        ChoiceChip { labelText: "Catppuccin"; active: panel.currentPreset === "catppuccin"; onClicked: { panel.currentPreset = "catppuccin"; panel.saveCarbonPref("preset", "catppuccin"); } }
                    }
                }

                SettingCard {
                    titleText: "Accent Color"
                    descText: "Highlights active window borders, workspace indicators, and focused controls."

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: panel.accentSwatches
                            delegate: Controls.Button {
                                id: swatch
                                required property var modelData
                                readonly property bool chosen: String(panel.themePalette.accent).toLowerCase() === modelData.hex.toLowerCase()
                                Layout.fillWidth: true
                                implicitHeight: 32
                                padding: 0
                                hoverEnabled: true
                                Accessible.name: modelData.label
                                onClicked: panel.applyAccent(modelData.hex)
                                background: Rectangle {
                                    radius: 7
                                    color: swatch.modelData.hex
                                    border.width: swatch.chosen ? 2 : (swatch.hovered ? 1 : 0)
                                    border.color: panel.themePalette.ink
                                }
                            }
                        }
                    }
                }
                SettingCard {
                    titleText: "Wallpaper"
                    descText: "Cycle to the next wallpaper in the active Carbon theme."
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip {
                            labelText: "Next Wallpaper"
                            onClicked: Quickshell.execDetached(["omarchy-theme-bg-next"])
                        }
                    }
                }
            }

            // Tab 1: Transparency
            ColumnLayout {
                visible: panel.activeTab === 1
                Layout.fillWidth: true
                spacing: 12

                SettingCard {
                    titleText: "Frame & Dock Opacity"
                    descText: "Applies consistently across the desktop frame, top notch, corners, and extended dock."

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip { labelText: "Solid"; active: panel.currentFrameAlpha >= 0.92; onClicked: panel.applyFrameAlpha(1.0, true) }
                        ChoiceChip { labelText: "Glassy"; active: panel.currentFrameAlpha > 0.08 && panel.currentFrameAlpha < 0.92; onClicked: panel.applyFrameAlpha(0.65, true) }
                        ChoiceChip { labelText: "Clear"; active: panel.currentFrameAlpha <= 0.08; onClicked: panel.applyFrameAlpha(0.0, true) }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Controls.Slider {
                            id: alphaSlider
                            Layout.fillWidth: true
                            from: 0.0
                            to: 1.0
                            stepSize: 0.05
                            value: panel.currentFrameAlpha
                            onMoved: panel.applyFrameAlpha(value, true)
                            background: Rectangle {
                                x: alphaSlider.leftPadding
                                y: alphaSlider.topPadding + alphaSlider.availableHeight / 2 - height / 2
                                width: alphaSlider.availableWidth
                                height: 4
                                radius: 2
                                color: panel.themePalette.track
                                Rectangle {
                                    width: alphaSlider.visualPosition * parent.width
                                    height: parent.height
                                    radius: 2
                                    color: panel.themePalette.accent
                                }
                            }
                            handle: Rectangle {
                                x: alphaSlider.leftPadding + alphaSlider.visualPosition * (alphaSlider.availableWidth - width)
                                y: alphaSlider.topPadding + alphaSlider.availableHeight / 2 - height / 2
                                width: 16
                                height: 16
                                radius: 8
                                color: panel.themePalette.ink
                                border.width: 2
                                border.color: panel.themePalette.accent
                            }
                        }
                        Text {
                            Layout.preferredWidth: 42
                            text: Math.round(panel.currentFrameAlpha * 100) + "%"
                            color: panel.themePalette.ink
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.round(12 * Commons.Style.fontScale)
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }

                SettingCard {
                    titleText: "Frosted Blur"
                    descText: "Blur wallpaper and windows behind translucent Carbon frame and dock layers."
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip { labelText: "Enabled"; active: panel.currentBlur; onClicked: panel.applyBlur(true) }
                        ChoiceChip { labelText: "Disabled"; active: !panel.currentBlur; onClicked: panel.applyBlur(false) }
                    }
                }
            }

            // Tab 2: Dock
            ColumnLayout {
                visible: panel.activeTab === 2
                Layout.fillWidth: true
                spacing: 12

                SettingCard {
                    titleText: "Edge Position"
                    descText: "Move the extended dock bar, tray, and calendar together to any screen edge."
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip { labelText: "Bottom"; active: panel.dockPosition === "bottom"; onClicked: Quickshell.execDetached(["omarchy", "dock", "position", "bottom"]) }
                        ChoiceChip { labelText: "Left"; active: panel.dockPosition === "left"; onClicked: Quickshell.execDetached(["omarchy", "dock", "position", "left"]) }
                        ChoiceChip { labelText: "Right"; active: panel.dockPosition === "right"; onClicked: Quickshell.execDetached(["omarchy", "dock", "position", "right"]) }
                    }
                }

                SettingCard {
                    titleText: "Visibility Mode"
                    descText: "Control whether the dock stays pinned, hides when windows open, or auto-hides."
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip { labelText: "Always"; active: panel.dockVisibility === "always"; onClicked: Quickshell.execDetached(["omarchy", "dock", "visibility", "always"]) }
                        ChoiceChip { labelText: "First App"; active: panel.dockVisibility === "first-app"; onClicked: Quickshell.execDetached(["omarchy", "dock", "visibility", "first-app"]) }
                        ChoiceChip { labelText: "Hidden"; active: panel.dockVisibility === "hidden"; onClicked: Quickshell.execDetached(["omarchy", "dock", "visibility", "hidden"]) }
                    }
                }
            }

            // Tab 3: Shell
            ColumnLayout {
                visible: panel.activeTab === 3
                Layout.fillWidth: true
                spacing: 12

                SettingCard {
                    titleText: "Text Size"
                    descText: "Sets Omarchy's base font size and dynamically scales Carbon shell typography."
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip { labelText: "11px"; active: panel.currentFontSize === 11; onClicked: panel.setFontSize(11) }
                        ChoiceChip { labelText: "12px"; active: panel.currentFontSize === 12; onClicked: panel.setFontSize(12) }
                        ChoiceChip { labelText: "13px"; active: panel.currentFontSize === 13; onClicked: panel.setFontSize(13) }
                        ChoiceChip { labelText: "14px"; active: panel.currentFontSize === 14; onClicked: panel.setFontSize(14) }
                    }
                }

                SettingCard {
                    titleText: "Shell Actions"
                    descText: "Quickly open the Omarchy menu, restart the shell, or restore default Carbon colors."
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip {
                            labelText: "Omarchy Menu"
                            onClicked: {
                                panel.dismissRequested();
                                Quickshell.execDetached(["omarchy-shell", "shell", "toggle", "omarchy.menu", '{"menu":"root"}']);
                            }
                        }
                        ChoiceChip {
                            labelText: "Reload Shell"
                            onClicked: {
                                panel.dismissRequested();
                                Quickshell.execDetached(["omarchy-restart-shell"]);
                            }
                        }
                        ChoiceChip {
                            labelText: "Reset Defaults"
                            onClicked: panel.resetDefaults()
                        }
                    }
                }
            }
        }
    }
}
