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
    property int currentBlurSize: 8
    property int currentBlurPasses: 3
    property int currentFontSize: Math.round(12 * Commons.Style.fontScale)
    property var wallpapers: []
    property string currentWallpaper: ""

    readonly property var tabs: [
        { label: "Appearance", glyph: "󰏘", subtitle: "Choose the color palette and accent shades used across Carbon surfaces." },
        { label: "Wallpaper", glyph: "󰸉", subtitle: "Browse and apply Carbon wallpapers or add your own." },
        { label: "Transparency", glyph: "󰂵", subtitle: "Control frame opacity and frosted-glass blur across all layers." },
        { label: "Dock", glyph: "󰀻", subtitle: "Position and visibility for Carbon's extended Omarchy dock bar." },
        { label: "Shell", glyph: "󰒓", subtitle: "Typography scale and quick shell actions for Carbon." }
    ]

    readonly property var swatchesByPreset: ({
        carbon: [
            { label: "Blue", hex: "#98b5d3" },
            { label: "Mauve", hex: "#b8a3cb" },
            { label: "Green", hex: "#a0bf9d" },
            { label: "Peach", hex: "#d5a479" },
            { label: "Rose", hex: "#db9191" },
            { label: "Cyan", hex: "#8dbfba" },
            { label: "Mono", hex: "#d6d6d6" }
        ],
        nord: [
            { label: "Frost Cyan", hex: "#88c0d0" },
            { label: "Frost Blue", hex: "#81a1c1" },
            { label: "Deep Frost", hex: "#5e81ac" },
            { label: "Aurora Green", hex: "#a3be8c" },
            { label: "Aurora Yellow", hex: "#ebcb8b" },
            { label: "Aurora Red", hex: "#bf616a" },
            { label: "Aurora Purple", hex: "#b48ead" }
        ],
        dracula: [
            { label: "Purple", hex: "#bd93f9" },
            { label: "Pink", hex: "#ff79c6" },
            { label: "Cyan", hex: "#8be9fd" },
            { label: "Green", hex: "#50fa7b" },
            { label: "Orange", hex: "#ffb86c" },
            { label: "Red", hex: "#ff5555" },
            { label: "Light", hex: "#f8f8f2" }
        ],
        catppuccin: [
            { label: "Blue", hex: "#89b4fa" },
            { label: "Mauve", hex: "#cba6f7" },
            { label: "Green", hex: "#a6e3a1" },
            { label: "Peach", hex: "#fab387" },
            { label: "Red", hex: "#f38ba8" },
            { label: "Teal", hex: "#94e2d5" },
            { label: "Text", hex: "#cdd6f4" }
        ]
    })
    readonly property var accentSwatches: swatchesByPreset[currentPreset] || swatchesByPreset.carbon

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
            "  sec_pat = rf'(\\[{sec}\\][^\\[]*)'",
            "  m = re.search(sec_pat, t, flags=re.M | re.S)",
            "  if not m: return",
            "  block = m.group(1)",
            "  key_pat = rf'^({key}\\s*=\\s*)([^\\n]+)'",
            "  if re.search(key_pat, block, flags=re.M):",
            "    block = re.sub(key_pat, rf'\\g<1>{val}', block, count=1, flags=re.M)",
            "  else:",
            "    block = block.rstrip() + f'\\n{key} = {val}\\n'",
            "  t = t[:m.start(1)] + block + t[m.end(1):]",
            "rep('bar', 'background', f'\"{frame}\"')",
            "rep('bar', 'background-alpha', alpha)",
            "rep('bar', 'text', f'\"{ink}\"')",
            "rep('popups', 'background', f'\"{frame}\"')",
            "rep('popups', 'background-alpha', alpha)",
            "rep('popups', 'text', f'\"{ink}\"')",
            "rep('popups', 'border', f'\"{track}\"')",
            "rep('tooltip', 'background-alpha', alpha)",
            "rep('menu', 'background', f'\"{frame}\"')",
            "rep('menu', 'background-alpha', alpha)",
            "rep('menu', 'text', f'\"{ink}\"')",
            "rep('menu', 'selected-background', f'\"{hover}\"')",
            "rep('menu', 'selected-text', f'\"{acc}\"')",
            "rep('launcher', 'background', f'\"{frame}\"')",
            "rep('launcher', 'background-alpha', alpha)",
            "rep('launcher', 'text', f'\"{ink}\"')",
            "rep('launcher', 'selected-background', f'\"{hover}\"')",
            "rep('launcher', 'selected-text', f'\"{acc}\"')",
            "rep('notifications', 'background', f'\"{frame}\"')",
            "rep('notifications', 'background-alpha', alpha)",
            "rep('notifications', 'text', f'\"{ink}\"')",
            "rep('notifications', 'countdown', f'\"{acc}\"')",
            "rep('polkit', 'background-alpha', alpha)",
            "p.write_text(t)"
        ].join("\n");
        tomlSyncProc.command = ["python3", "-c", script, pal.frame, pal.tile, pal.hover, pal.track, pal.ink, pal.muted, acc, String(currentFrameAlpha)];
        tomlSyncProc.running = true;
    }

    function writeCarbonPrefs(updates, syncToml) {
        const script = [
            "import json, pathlib, sys",
            "p = pathlib.Path.home() / '.config/omarchy/hypershell-carbon.json'",
            "d = json.loads(p.read_text()) if p.exists() else {}",
            "d.update(json.loads(sys.argv[1]))",
            "p.parent.mkdir(parents=True, exist_ok=True)",
            "p.write_text(json.dumps(d, indent=2) + '\\n')"
        ].join("\n");
        saveProc.command = ["python3", "-c", script, JSON.stringify(updates)];
        saveProc.running = true;
        if (syncToml)
            syncOmarchyShellToml();
    }

    function applyPalette(presetName) {
        currentPreset = presetName;
        currentAccent = "";
        writeCarbonPrefs({ preset: presetName, accent: "" }, true);
        const pal = presets[presetName] || presets.carbon;
        const bare = String(pal.accent).replace(/^#/, "");
        if (/^[0-9a-fA-F]{6}$/.test(bare))
            Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", "rgb(" + bare + ")"]);
    }

    function applyAccent(hex) {
        currentAccent = hex;
        writeCarbonPrefs({ accent: hex }, true);
        const bare = String(hex).replace(/^#/, "");
        if (/^[0-9a-fA-F]{6}$/.test(bare))
            Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", "rgb(" + bare + ")"]);
    }

    Timer {
        id: hyprReloadTimer
        interval: 150
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }

    function applyFrameAlpha(alpha, syncDock) {
        currentFrameAlpha = Math.max(0.0, Math.min(1.0, Math.round(alpha * 20) / 20));
        writeCarbonPrefs({ frameAlpha: currentFrameAlpha }, true);
        if (syncDock) {
            const bg = currentFrameAlpha >= 0.92 ? "auto" : currentFrameAlpha <= 0.25 ? "none" : "glassy";
            Quickshell.execDetached(["omarchy", "dock", "background", bg]);
        }
        hyprReloadTimer.restart();
    }

    function applyBlur(enabled, size, passes) {
        currentBlur = !!enabled;
        currentBlurSize = size;
        currentBlurPasses = passes;
        writeCarbonPrefs({ blur: currentBlur, blurSize: size, blurPasses: passes }, false);
        hyprReloadTimer.restart();
    }

    function toggleTransparentApp(cls) {
        const list = currentTransparentApps.slice();
        const idx = list.indexOf(cls);
        if (idx >= 0) list.splice(idx, 1);
        else list.push(cls);
        currentTransparentApps = list;
        writeCarbonPrefs({ transparentApps: list }, false);
        hyprReloadTimer.restart();
    }

    function resetDefaults() {
        currentPreset = "carbon";
        currentAccent = "";
        currentFrameAlpha = 1.0;
        currentBlur = true;
        currentBlurSize = 8;
        currentBlurPasses = 3;
        writeCarbonPrefs({ preset: "carbon", accent: "", frameAlpha: 1.0, blur: true, blurSize: 8, blurPasses: 3 }, true);
        Quickshell.execDetached(["omarchy", "dock", "background", "auto"]);
        Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", "rgb(666666)"]);
        Qt.callLater(() => Quickshell.execDetached(["hyprctl", "reload"]));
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

    function refreshWallpapers() {
        if (!wallpaperProbe.running)
            wallpaperProbe.running = true;
    }

    Component.onCompleted: refreshWallpapers()
    onVisibleChanged: if (visible) refreshWallpapers()

    Process { id: saveProc }
    Process { id: tomlSyncProc }

    Process {
        id: wallpaperProbe
        command: [
            "python3", "-c",
            [
                "import json, pathlib",
                "home = pathlib.Path.home()",
                "cur_link = home / '.local/state/omarchy/current/background'",
                "cur = str(cur_link.resolve()) if cur_link.exists() else ''",
                "dirs = [home / '.config/omarchy/backgrounds/carbon', home / '.config/omarchy/themes/carbon/backgrounds', home / '.local/state/omarchy/current/theme/backgrounds']",
                "seen, items = set(), []",
                "exts = {'.png', '.jpg', '.jpeg', '.webp'}",
                "for d in dirs:",
                "  if d.is_dir():",
                "    for f in sorted(d.iterdir()):",
                "      if f.is_file() and f.suffix.lower() in exts:",
                "        rp = str(f.resolve())",
                "        if rp not in seen:",
                "          seen.add(rp)",
                "          items.append({'path': str(f), 'resolved': rp, 'name': f.stem})",
                "print(json.dumps({'current': cur, 'items': items}))"
            ].join("\n")
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    panel.currentWallpaper = String(data.current || "");
                    panel.wallpapers = Array.isArray(data.items) ? data.items : [];
                } catch (_) {}
            }
        }
    }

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
                panel.currentBlurSize = Number(cfg?.blurSize) || 8;
                if (Array.isArray(cfg?.transparentApps))
                    panel.currentTransparentApps = cfg.transparentApps.map(String);
                panel.currentBlurPasses = Number(cfg?.blurPasses) || 3;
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
                    descText: "Switch Carbon's surface palette and curated accent shades across the shell."

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8
                        ChoiceChip { labelText: "Carbon"; active: panel.currentPreset === "carbon"; onClicked: panel.applyPalette("carbon") }
                        ChoiceChip { labelText: "Nord"; active: panel.currentPreset === "nord"; onClicked: panel.applyPalette("nord") }
                        ChoiceChip { labelText: "Dracula"; active: panel.currentPreset === "dracula"; onClicked: panel.applyPalette("dracula") }
                        ChoiceChip { labelText: "Catppuccin"; active: panel.currentPreset === "catppuccin"; onClicked: panel.applyPalette("catppuccin") }
                    }
                }

                SettingCard {
                    titleText: "Accent Shades"
                    descText: "Palette-matched shades for active window borders, workspace marks, and controls."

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
            }

            // Tab 1: Wallpaper
            ColumnLayout {
                visible: panel.activeTab === 1
                Layout.fillWidth: true
                spacing: 12

                SettingCard {
                    titleText: "Carbon Wallpapers"
                    descText: "Click a wallpaper to apply it. Add more images to ~/.config/omarchy/backgrounds/carbon/."

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: panel.wallpapers
                            delegate: Controls.Button {
                                id: wpCard
                                required property var modelData
                                readonly property bool isActive: panel.currentWallpaper !== "" && panel.currentWallpaper === modelData.resolved
                                Layout.fillWidth: true
                                implicitHeight: 108
                                padding: 0
                                hoverEnabled: true
                                onClicked: {
                                    panel.currentWallpaper = wpCard.modelData.resolved;
                                    Quickshell.execDetached(["omarchy-theme-bg-set", wpCard.modelData.path]);
                                }
                                background: Rectangle {
                                    radius: 8
                                    color: panel.themePalette.frame
                                    border.width: wpCard.isActive ? 2 : 1
                                    border.color: wpCard.isActive ? panel.themePalette.accent
                                        : wpCard.hovered ? panel.themePalette.ink : panel.themePalette.track
                                }
                                contentItem: Item {
                                    anchors.fill: parent
                                    anchors.margins: 3

                                    Rectangle {
                                        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: wpLabel.top }
                                        anchors.bottomMargin: 4
                                        radius: 6
                                        clip: true
                                        color: panel.themePalette.tile
                                        Image {
                                            anchors.fill: parent
                                            source: "file://" + wpCard.modelData.path
                                            sourceSize: Qt.size(320, 180)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }
                                    }

                                    Text {
                                        id: wpLabel
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                        anchors.leftMargin: 4
                                        anchors.rightMargin: 4
                                        text: wpCard.modelData.name
                                        color: wpCard.isActive ? panel.themePalette.accent : panel.themePalette.ink
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: Math.round(10 * Commons.Style.fontScale)
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip {
                            labelText: "Next Wallpaper"
                            onClicked: {
                                Quickshell.execDetached(["omarchy-theme-bg-next"]);
                                Qt.callLater(panel.refreshWallpapers);
                            }
                        }
                        ChoiceChip {
                            labelText: "Open Wallpapers Folder"
                            onClicked: Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/omarchy/backgrounds/carbon\" && xdg-open \"$HOME/.config/omarchy/backgrounds/carbon\""])
                        }
                    }
                }
            }

            // Tab 2: Transparency & Blur
            ColumnLayout {
                visible: panel.activeTab === 2
                Layout.fillWidth: true
                spacing: 12

                SettingCard {
                    titleText: "Frame & Dock Opacity"
                    descText: "Applies consistently across the desktop frame, top notch, corners, and extended dock."

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip { labelText: "Solid"; active: panel.currentFrameAlpha >= 0.92; onClicked: panel.applyFrameAlpha(1.0, true) }
                        ChoiceChip { labelText: "Glassy"; active: panel.currentFrameAlpha > 0.25 && panel.currentFrameAlpha < 0.92; onClicked: panel.applyFrameAlpha(0.55, true) }
                        ChoiceChip { labelText: "Clear"; active: panel.currentFrameAlpha <= 0.25; onClicked: panel.applyFrameAlpha(0.18, true) }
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
                    descText: "Blur wallpaper and windows behind translucent Carbon frame, notch, and dock layers."
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ChoiceChip { labelText: "Subtle"; active: panel.currentBlur && panel.currentBlurSize <= 5; onClicked: panel.applyBlur(true, 4, 2) }
                        ChoiceChip { labelText: "Standard"; active: panel.currentBlur && panel.currentBlurSize > 5 && panel.currentBlurSize <= 10; onClicked: panel.applyBlur(true, 8, 3) }
                        ChoiceChip { labelText: "Strong"; active: panel.currentBlur && panel.currentBlurSize > 10; onClicked: panel.applyBlur(true, 12, 4) }
                        ChoiceChip { labelText: "Off"; active: !panel.currentBlur; onClicked: panel.applyBlur(false, panel.currentBlurSize, panel.currentBlurPasses) }
                    }
                }

                SettingCard {
                    titleText: "Transparent Windows"
                    descText: "Choose which terminals and editors inherit frosted translucency (browsers stay opaque)."
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 8
                        rowSpacing: 8
                        Repeater {
                            model: panel.knownTransparentApps
                            delegate: ChoiceChip {
                                required property var modelData
                                labelText: modelData.label
                                active: panel.currentTransparentApps.includes(modelData.cls)
                                onClicked: panel.toggleTransparentApp(modelData.cls)
                            }
                        }
                    }
                }
            }

            // Tab 3: Dock
            ColumnLayout {
                visible: panel.activeTab === 3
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

            // Tab 4: Shell
            ColumnLayout {
                visible: panel.activeTab === 4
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
