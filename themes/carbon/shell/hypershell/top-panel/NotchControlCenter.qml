pragma ComponentBehavior: Bound
import "../../omarchy/plugins/bar"

import QtQuick
import ".."
import QtQuick.Controls.Basic as Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// Redesigned expanded Top Notch control center:
// Top row of true ON/OFF Quick Toggles + Carbon left side-navigation that
// hosts Omarchy's actual panel content inline inside the notch.
FocusScope {
    id: center

    required property bool active
    required property CarbonPalette themePalette
    property OmarchyBarAdapter barAdapter: null
    property var indicatorSlot: ({ entry: ({}), region: "right", index: 0 })
    signal dismissRequested()

    readonly property bool useOmarchyPanels: !!(barAdapter && barAdapter.barWidgetRegistry
        && Object.keys(barAdapter.barWidgetRegistry.widgets || {}).length > 0)

    property bool nightLight: false
    property bool stayAwake: false
    property bool doNotDisturb: false
    property string selectedModule: "omarchy.agents"
    property var openPanelItem: null
    property var currentPanelItem: null
    property var currentKeyboardPanel: null
    property var indicatorTooltipTarget: null
    property string indicatorTooltipText: ""

    readonly property var allSections: [
        { key: "omarchy.agents", label: "Agents", icon: "bot", glyph: "" },
        { key: "omarchy.audio", label: "Audio", icon: "audio-lines", glyph: "" },
        { key: "omarchy.monitor", label: "Display", icon: "monitor", glyph: "" },
        { key: "omarchy.network", label: "Network", icon: "ethernet-port", glyph: "" },
        { key: "omarchy.bluetooth", label: "Bluetooth", icon: "", glyph: "󰂯" },
        { key: "omarchy.power", label: "Power", icon: "battery-medium", glyph: "" },
        { key: "omarchy.weather", label: "Weather", icon: "cloud-sun", glyph: "" },
        { key: "omarchy.elsewhen", label: "World Clock", icon: "", glyph: "󰥔" },
        { key: "omarchy.mv7plus", label: "MV7+ Mic", icon: "", glyph: "󰍬" }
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
    readonly property real sixTabMinHeight: 6 * 32 + 5 * 3 + 16
    readonly property real minBodyHeight: Math.max(sixTabMinHeight, railCol.implicitHeight + 16)
    readonly property real panelBodyHeight: minBodyHeight

    implicitHeight: togglesRow.implicitHeight + 10 + panelBodyHeight

    onActiveChanged: {
        if (active) {
            hostedPanelRetry.attempts = 0;
            refresh();
            syncHostedPanel();
        } else {
            indicatorTooltipTarget = null;
            closeHostedPanel();
        }
        if (barAdapter) {
            barAdapter.notchOpen = active;
            barAdapter.activeNotchModule = active ? selectedModule : "";
        }
    }

    onSelectedModuleChanged: {
        if (active) {
            hostedPanelRetry.attempts = 0;
            syncHostedPanel();
        }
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
            if (center.active && center.currentKeyboardPanel === kp)
                hostedPanelRetry.restart();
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
            if (active && useOmarchyPanels)
                hostedPanelRetry.restart();
            return;
        }
        if (!kp) {
            hostedPanelRetry.restart();
            return;
        }
        if (barAdapter)
            barAdapter.suppressFloatingPopup(target);
        attachLoadedContent(kp);
        if (typeof target.open === "function")
            target.open();
        openPanelItem = target;
    }

    // Lazy Omarchy widgets can finish loading after the notch opens. Retry for
    // a bounded period instead of spinning the event loop indefinitely.
    Timer {
        id: hostedPanelRetry
        property int attempts: 0
        interval: 75
        repeat: false
        onTriggered: {
            if (!center.active || attempts++ >= 40) return;
            center.syncHostedPanel();
        }
    }

    Connections {
        target: center.barAdapter
        function onShuttingDown() { center.closeHostedPanel(); }
        function onTooltipRequested(target, text) {
            let item = target;
            while (item && item !== indicatorTiles) item = item.parent;
            if (item !== indicatorTiles) return;
            center.indicatorTooltipTarget = target;
            center.indicatorTooltipText = text;
        }
        function onTooltipHidden(target) {
            if (center.indicatorTooltipTarget === target)
                center.indicatorTooltipTarget = null;
        }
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
                font.pixelSize: Math.round(13 * Commons.Style.fontScale)
                color: tile.checkedState ? center.themePalette.frame : center.themePalette.ink
            }

            Controls.Label {
                anchors.verticalCenter: parent.verticalCenter
                text: tile.labelText
                textFormat: Text.PlainText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(11 * Commons.Style.fontScale)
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

        RowLayout {
            id: indicatorTiles
            visible: !!center.indicatorSlot.entry?.id
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: 56
            spacing: 6

            // Keep Omarchy's widget as the shared service and refresh host, but
            // load its individual indicators into Carbon's equal-width tiles.
            readonly property var entries: {
                const widget = indicatorWidget.activeItem;
                if (!widget) return [];
                return widget.indicatorEntriesFromSettings(center.indicatorSlot.entry || {});
            }

            Repeater {
                model: indicatorTiles.entries
                delegate: Rectangle {
                    id: indicatorTile
                    required property var modelData
                    readonly property string indicatorId: indicatorWidget.activeItem
                        ? indicatorWidget.activeItem.entryId(modelData) : ""
                    readonly property bool active: !!indicatorSource.item && indicatorSource.item.active === true
                    visible: !!indicatorSource.item && (active || indicatorSource.item.revealWhenInactive)
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 46
                    radius: 8
                    color: active ? center.themePalette.hover : center.themePalette.tile
                    border.width: 1
                    border.color: active ? center.themePalette.accent : center.themePalette.track

                    Loader {
                        id: indicatorSource
                        anchors.fill: parent
                        readonly property var indicatorHost: indicatorWidget.activeItem
                        source: indicatorHost && indicatorWidget.registryMetadata?.sourceDir
                            && /^[A-Za-z0-9_-]+$/.test(indicatorTile.indicatorId)
                            ? "file://" + indicatorWidget.registryMetadata.sourceDir + "/../indicators/" + indicatorTile.indicatorId + ".qml"
                            : ""
                        onLoaded: injectProps()
                        onIndicatorHostChanged: injectProps()

                        function injectProps() {
                            const target = item;
                            const host = indicatorHost;
                            if (!target || !host) return;
                            if ("bar" in target) target.bar = indicatorWidget.barApi;
                            if ("moduleName" in target) target.moduleName = indicatorTile.indicatorId;
                            if ("settings" in target) target.settings = host.entrySettings(indicatorTile.modelData);
                            if ("indicatorBlock" in target) target.indicatorBlock = "single";
                            if ("indicatorHost" in target) target.indicatorHost = host;
                        }
                    }
                }
            }
        }

        OmarchyWidgetHost {
            id: indicatorWidget
            adapter: center.barAdapter
            entry: Object.assign({}, center.indicatorSlot.entry, { alwaysShow: true, items: [""] })
            region: center.indicatorSlot.region
            orderIndex: center.indicatorSlot.index
            fixedEdge: "start"
            visible: false
            Layout.preferredWidth: 0
            Layout.preferredHeight: 0
        }

        QuickToggle {
            visible: !center.indicatorSlot.entry?.id
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            iconGlyph: "󰖔"
            labelText: "Night"
            checkedState: center.nightLight
            onClicked: center.runCmd(["omarchy-toggle-nightlight"])
        }

        QuickToggle {
            visible: !center.indicatorSlot.entry?.id
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            iconGlyph: "󰅶"
            labelText: "Awake"
            checkedState: center.stayAwake
            onClicked: center.runCmd(["omarchy-toggle-idle"])
        }

        QuickToggle {
            visible: !center.indicatorSlot.entry?.id
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            iconGlyph: center.doNotDisturb ? "󰂛" : "󰂚"
            labelText: "DND"
            checkedState: center.doNotDisturb
            onClicked: center.runCmd(["omarchy-shell", "notifications", "toggleDnd"])
        }
    }

    Rectangle {
        id: indicatorTooltip
        z: 10
        visible: center.active && !!center.indicatorTooltipTarget && center.indicatorTooltipText !== ""
        readonly property point targetPosition: visible
            ? center.indicatorTooltipTarget.mapToItem(center, center.indicatorTooltipTarget.width / 2, 0)
            : Qt.point(0, 0)
        x: Math.max(0, Math.min(center.width - width, targetPosition.x - width / 2))
        y: togglesRow.y + togglesRow.height + 4
        width: tooltipLabel.implicitWidth + 16
        height: tooltipLabel.implicitHeight + 10
        radius: 6
        color: center.themePalette.tile
        border.width: 1
        border.color: center.themePalette.track

        Controls.Label {
            id: tooltipLabel
            anchors.centerIn: parent
            text: center.indicatorTooltipText
            textFormat: Text.PlainText
            color: center.themePalette.ink
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Math.round(11 * Commons.Style.fontScale)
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
            clip: true

            Flickable {
                id: railFlick
                anchors.fill: parent
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                contentWidth: width
                contentHeight: railCol.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: railCol
                    anchors.horizontalCenter: parent.horizontalCenter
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
                        Controls.ToolTip {
                            visible: tab.hovered
                            delay: 250
                            text: tab.modelData.label
                            contentItem: Controls.Label {
                                text: tab.modelData.label
                                textFormat: Text.PlainText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: Math.round(11 * Commons.Style.fontScale)
                                color: center.themePalette.ink
                            }
                            background: Rectangle {
                                radius: 6
                                color: center.themePalette.frame
                                border.width: 1
                                border.color: center.themePalette.track
                            }
                        }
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
                                source: tab.modelData.icon ? Qt.resolvedUrl("../icons/" + tab.modelData.icon + ".svg") : ""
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
                                font.pixelSize: Math.round(15 * Commons.Style.fontScale)
                                color: tab.chosen ? center.themePalette.accent : center.themePalette.muted
                            }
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
