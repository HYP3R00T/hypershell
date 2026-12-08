pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Redesigned expanded Top Notch control center:
// Top row of true ON/OFF Quick Toggles + Carbon left side-navigation that
// hosts Omarchy's actual panel content inline inside the notch.
FocusScope {
    id: center

    required property bool active
    required property CarbonPalette themePalette
    property OmarchyBarAdapter barAdapter: null
    signal dismissRequested()

    readonly property bool useOmarchyPanels: !!(barAdapter && barAdapter.barWidgetRegistry
        && Object.keys(barAdapter.barWidgetRegistry.widgets || {}).length > 0)
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool audioMuted: !!(sink && sink.audio && sink.audio.muted)

    property bool nightLight: false
    property bool stayAwake: false
    property bool doNotDisturb: false
    property string selectedModule: "omarchy.agents"
    property var openPanelItem: null
    property var currentPanelItem: null
    property var currentKeyboardPanel: null

    readonly property var allSections: [
        { key: "omarchy.agents", label: "Agents", icon: "bot", glyph: "" },
        { key: "omarchy.audio", label: "Audio", icon: "audio-lines", glyph: "" },
        { key: "omarchy.monitor", label: "Display", icon: "monitor", glyph: "" },
        { key: "omarchy.network", label: "Network", icon: "ethernet-port", glyph: "" },
        { key: "omarchy.bluetooth", label: "Bluetooth", icon: "", glyph: "󰂯" },
        { key: "omarchy.power", label: "Power", icon: "battery-medium", glyph: "" },
        { key: "omarchy.weather", label: "Weather", icon: "cloud-sun", glyph: "" },
        { key: "omarchy.elsewhen", label: "World Clock", icon: "", glyph: "󰥔" }
    ]

    readonly property var sections: {
        if (!useOmarchyPanels || !barAdapter || !barAdapter.barWidgetRegistry)
            return allSections;
        const widgets = barAdapter.barWidgetRegistry.widgets || ({});
        const layout = barAdapter.layoutConfig || ({});
        const regions = ["left", "centerBegin", "center", "centerEnd", "right"];
        const configured = {};
        let hasLayout = false;
        for (let r = 0; r < regions.length; r++) {
            const list = layout[regions[r]];
            if (!Array.isArray(list)) continue;
            hasLayout = true;
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].id)
                    configured[String(list[i].id)] = true;
            }
        }
        return allSections.filter(s => !!widgets[s.key] && (!hasLayout || !!configured[s.key]));
    }

    property var hostedContentItem: null
    property var hostedOriginalParent: null
    readonly property Item loadedPanelItem: hostedContentItem as Item
    readonly property var loadedPanelObj: hostedContentItem
    readonly property bool hasInnerFlickable: !!(loadedPanelObj
        && ("scroller" in loadedPanelObj || "scrollArea" in loadedPanelObj || "panelFlick" in loadedPanelObj))
    readonly property real minBodyHeight: railCol.implicitHeight + 16
    readonly property real panelBodyHeight: useOmarchyPanels
        ? Math.max(minBodyHeight, Math.min(430, loadedPanelItem && loadedPanelItem.implicitHeight > 0 ? (loadedPanelItem.implicitHeight + 16) : minBodyHeight))
        : Math.max(minBodyHeight, fallbackControls.implicitHeight)

    implicitHeight: togglesRow.implicitHeight + 10 + panelBodyHeight

    PwObjectTracker {
        objects: center.sink ? [center.sink] : []
    }

    onActiveChanged: {
        if (active) {
            refresh();
            syncHostedPanel();
        } else {
            closeHostedPanel();
        }
        if (barAdapter) {
            barAdapter.notchOpen = active;
            barAdapter.activeNotchModule = active ? selectedModule : "";
        }
    }

    onSelectedModuleChanged: {
        if (active)
            syncHostedPanel();
        if (barAdapter && active)
            barAdapter.activeNotchModule = selectedModule;
    }

    function selectModule(moduleId) {
        const id = String(moduleId || "");
        if (id)
            selectedModule = id;
    }

    function closeHostedPanel() {
        detachHostedContent();
        if (openPanelItem && typeof openPanelItem.close === "function")
            openPanelItem.close();
        openPanelItem = null;
        currentPanelItem = null;
        currentKeyboardPanel = null;
    }

    Component.onDestruction: closeHostedPanel()

    function detachHostedContent() {
        if (hostedContentItem) {
            hostedContentItem.visible = false;
            hostedContentItem.anchors.fill = null;
            if (hostedOriginalParent) {
                hostedContentItem.parent = hostedOriginalParent;
                hostedContentItem.anchors.fill = hostedOriginalParent;
            }
        }
        hostedContentItem = null;
        hostedOriginalParent = null;
    }

    function attachLoadedContent(kp) {
        if (!kp) {
            detachHostedContent();
            return;
        }
        if ("contentRequested" in kp)
            kp.contentRequested = true;
        const item = kp.loadedContent;
        if (!item) {
            Qt.callLater(() => {
                if (center.active && center.currentKeyboardPanel === kp)
                    center.attachLoadedContent(kp);
            });
            return;
        }
        if (hostedContentItem !== item) {
            detachHostedContent();
            hostedOriginalParent = item.parent;
        }
        if ("contentWidth" in kp)
            kp.contentWidth = Qt.binding(() => panelHost.width);
        item.parent = panelHost;
        item.anchors.fill = panelHost;
        item.visible = true;
        hostedContentItem = item;
    }

    function syncHostedPanel() {
        const target = useOmarchyPanels && barAdapter ? barAdapter.findPanelWidget(selectedModule) : null;
        const kp = target && barAdapter ? barAdapter.findKeyboardPanel(target) : null;
        if (openPanelItem && openPanelItem !== target && typeof openPanelItem.close === "function")
            openPanelItem.close();
        currentPanelItem = target;
        currentKeyboardPanel = kp;
        if (!active || !target) {
            detachHostedContent();
            openPanelItem = null;
            return;
        }
        if (barAdapter)
            barAdapter.suppressFloatingPopup(target);
        attachLoadedContent(kp);
        if (typeof target.open === "function")
            target.open();
        openPanelItem = target;
    }

    Connections {
        target: center.barAdapter
        function onShuttingDown() { center.closeHostedPanel(); }
        function onSlotUpdated(slot) {
            if (center.active && slot && slot.moduleName === center.selectedModule
                && slot.activeItem !== center.currentPanelItem)
                Qt.callLater(center.syncHostedPanel);
        }
    }

    function refresh() {
        nightLightProbe.running = true;
        idleProbe.running = true;
        dndProbe.running = true;
    }

    function runCmd(args) {
        actionProc.command = args;
        actionProc.running = true;
    }

    Process {
        id: actionProc
        onExited: center.refresh()
    }

    Process {
        id: nightLightProbe
        command: ["omarchy-toggle-nightlight", "--status"]
        stdout: StdioCollector {
            onStreamFinished: center.nightLight = text.trim() === "on" || text.trim() === "true" || text.trim() === "1"
        }
    }

    Process {
        id: idleProbe
        command: ["test", "-f", Quickshell.env("HOME") + "/.local/state/omarchy/toggles/idle-off"]
        onExited: exitCode => {
            center.stayAwake = exitCode === 0;
        }
    }

    Process {
        id: dndProbe
        command: ["omarchy-shell", "notifications", "cornerSnapshot", "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text);
                    if (typeof parsed.dnd === "boolean")
                        center.doNotDisturb = parsed.dnd;
                } catch (_) {}
            }
        }
    }

    component QuickToggle: Controls.AbstractButton {
        id: tile
        property string iconGlyph: ""
        property string labelText: ""
        property bool checkedState: false

        implicitWidth: 0
        implicitHeight: 34
        padding: 6
        hoverEnabled: true
        background: Rectangle {
            radius: 8
            color: tile.checkedState
                ? center.themePalette.accent
                : (tile.hovered ? center.themePalette.hover : center.themePalette.tile)
            border.width: 1
            border.color: tile.checkedState ? center.themePalette.accent : center.themePalette.track
        }
        contentItem: Row {
            anchors.centerIn: parent
            spacing: 5

            Controls.Label {
                anchors.verticalCenter: parent.verticalCenter
                text: tile.iconGlyph
                textFormat: Text.PlainText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: tile.checkedState ? center.themePalette.frame : center.themePalette.ink
            }

            Controls.Label {
                anchors.verticalCenter: parent.verticalCenter
                text: tile.labelText
                textFormat: Text.PlainText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: tile.checkedState ? center.themePalette.frame : center.themePalette.ink
            }
        }
    }

    RowLayout {
        id: togglesRow
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 6

        QuickToggle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            iconGlyph: "󰖔"
            labelText: "Night"
            checkedState: center.nightLight
            onClicked: center.runCmd(["omarchy-toggle-nightlight"])
        }

        QuickToggle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            iconGlyph: "󰅶"
            labelText: "Awake"
            checkedState: center.stayAwake
            onClicked: center.runCmd(["omarchy-toggle-idle"])
        }

        QuickToggle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            iconGlyph: center.audioMuted ? "󰖁" : "󰕾"
            labelText: "Mute"
            checkedState: center.audioMuted
            onClicked: center.runCmd(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
        }

        QuickToggle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            iconGlyph: center.doNotDisturb ? "󰂛" : "󰂚"
            labelText: "DND"
            checkedState: center.doNotDisturb
            onClicked: center.runCmd(["omarchy-shell", "notifications", "toggleDnd"])
        }
    }

    Item {
        id: hostedBody
        visible: center.useOmarchyPanels
        anchors.top: togglesRow.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        Rectangle {
            id: rail
            width: 50
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            radius: 10
            color: center.themePalette.tile

            Column {
                id: railCol
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                spacing: 3

                Repeater {
                    model: center.sections
                    delegate: Controls.Button {
                        id: tab
                        required property var modelData
                        readonly property bool chosen: center.selectedModule === modelData.key
                        width: 38
                        height: 32
                        padding: 0
                        hoverEnabled: true
                        Accessible.name: modelData.label
                        onClicked: center.selectModule(modelData.key)
                        background: Rectangle {
                            radius: 6
                            color: tab.chosen ? center.themePalette.selection
                                : (tab.hovered ? center.themePalette.hover : "transparent")
                        }
                        contentItem: Item {
                            Image {
                                visible: tab.modelData.icon !== ""
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                source: tab.modelData.icon ? Qt.resolvedUrl("icons/" + tab.modelData.icon + ".svg") : ""
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    autoPaddingEnabled: false
                                    colorization: 1
                                    colorizationColor: tab.chosen ? center.themePalette.accent : center.themePalette.muted
                                }
                            }

                            Controls.Label {
                                visible: tab.modelData.glyph !== ""
                                anchors.centerIn: parent
                                text: tab.modelData.glyph
                                textFormat: Text.PlainText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15
                                color: tab.chosen ? center.themePalette.accent : center.themePalette.muted
                            }
                        }
                    }
                }
            }
        }

        Item {
            anchors.left: rail.right
            anchors.leftMargin: 8
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true

            Flickable {
                id: panelFlick
                focus: true
                anchors.fill: parent
                anchors.margins: 4
                contentWidth: width
                contentHeight: panelHost.height
                interactive: !center.hasInnerFlickable && contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    id: panelScrollBar
                    policy: !center.hasInnerFlickable && panelFlick.contentHeight > panelFlick.height
                        ? Controls.ScrollBar.AsNeeded
                        : Controls.ScrollBar.AlwaysOff
                    padding: 0
                    contentItem: Rectangle {
                        implicitWidth: 4
                        radius: 2
                        color: center.themePalette.muted
                        opacity: panelScrollBar.pressed ? 0.9 : 0.55
                    }
                    background: null
                }

                Item {
                    id: panelHost
                    focus: true
                    width: panelFlick.width - (!center.hasInnerFlickable && panelFlick.contentHeight > panelFlick.height ? 10 : 0)
                    height: center.hasInnerFlickable
                        ? panelFlick.height
                        : Math.max(panelFlick.height, center.loadedPanelItem ? center.loadedPanelItem.implicitHeight : 0)
                }
            }
        }
    }

    SystemControls {
        id: fallbackControls
        visible: !center.useOmarchyPanels
        themePalette: center.themePalette
        anchors.top: togglesRow.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        active: !center.useOmarchyPanels && center.active
        onDismissRequested: center.dismissRequested()
    }
}
