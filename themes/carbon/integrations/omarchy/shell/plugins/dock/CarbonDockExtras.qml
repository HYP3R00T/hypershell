pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import qs.Commons as Commons
import "/usr/share/omarchy/shell/plugins/panels/clock/Model.js" as ClockModel

// Carbon extended-dock extras: system tray drawer (with Pin/Hide management),
// and date/calendar trigger (with format cycling and timezone picker) embedded
// directly inside DockWindow's extended bar strip.
Item {
    id: extras

    required property var dockWindow
    required property string position
    required property bool vertical
    required property int barThickness

    property bool carbonActive: false
    property bool trayExpanded: false
    property bool trayManageOpen: false
    property bool calendarOpen: false
    property bool settingsOpen: false

    IpcHandler {
        target: "carbon-settings"
        function toggle(): void {
            extras.calendarOpen = false;
            extras.trayManageOpen = false;
            extras.settingsOpen = !extras.settingsOpen;
        }
    }

    property string carbonPreset: "carbon"
    property string carbonAccentOverride: ""
    property real carbonFrameAlpha: 1.0
    readonly property var carbonPresets: ({
        carbon: ({ frame: "#090909", ink: "#ececec", accent: "#98b5d3" }),
        nord: ({ frame: "#242933", ink: "#eceff4", accent: "#88c0d0" }),
        dracula: ({ frame: "#1e1f29", ink: "#f8f8f2", accent: "#bd93f9" }),
        catppuccin: ({ frame: "#11111b", ink: "#cdd6f4", accent: "#89b4fa" })
    })
    readonly property color carbonBaseFrame: (carbonPresets[carbonPreset] || carbonPresets.carbon).frame
    readonly property color carbonFrameColor: Qt.rgba(carbonBaseFrame.r, carbonBaseFrame.g, carbonBaseFrame.b, carbonFrameAlpha)
    readonly property color carbonInk: (carbonPresets[carbonPreset] || carbonPresets.carbon).ink
    readonly property color carbonAccent: carbonAccentOverride || (carbonPresets[carbonPreset] || carbonPresets.carbon).accent

    property var pinnedTrayIds: []
    property var hiddenTrayIds: []
    property int formatIndex: 0
    readonly property var horizontalFormats: ["ddd d MMM", "d MMMM 'W'ww yyyy", "yyyy-MM-dd", "ddd HH:mm"]
    readonly property var verticalFormats: ["dd\nMMM", "HH\n—\nmm", "'W'ww\ndd"]

    function trayKey(item) {
        return String(item?.id || item?.title || "");
    }

    function formattedDate(date, fmt) {
        const week = ClockModel.isoWeekLiteral(date.getFullYear(), date.getMonth(), date.getDate());
        return Qt.locale().toString(date, String(fmt).replace(/ww/g, week));
    }

    readonly property var allTrayItems: SystemTray.items.values.filter(item => item.status !== Status.Passive)
    readonly property var pinnedItems: allTrayItems.filter(item => pinnedTrayIds.includes(trayKey(item)))
    readonly property var drawerItems: allTrayItems.filter(item => {
        const k = trayKey(item);
        return !pinnedTrayIds.includes(k) && !hiddenTrayIds.includes(k);
    })

    function setTrayPref(key, mode) {
        let pinned = pinnedTrayIds.filter(x => x !== key);
        let hidden = hiddenTrayIds.filter(x => x !== key);
        if (mode === "pin" && !pinnedTrayIds.includes(key)) pinned.push(key);
        else if (mode === "hide" && !hiddenTrayIds.includes(key)) hidden.push(key);
        pinnedTrayIds = pinned;
        hiddenTrayIds = hidden;
        const script = [
            "import json, pathlib, sys",
            "p = pathlib.Path.home() / '.config/omarchy/shell.json'",
            "d = json.loads(p.read_text())",
            "pinned, hidden = json.loads(sys.argv[1]), json.loads(sys.argv[2])",
            "for r in d.get('bar', {}).get('layout', {}).values():",
            "  if isinstance(r, list):",
            "    for e in r:",
            "      if isinstance(e, dict) and e.get('id') == 'omarchy.tray':",
            "        e['pinned'] = pinned",
            "        e['hidden'] = hidden",
            "p.write_text(json.dumps(d, indent=2) + '\\n')"
        ].join("\n");
        traySaveProc.command = ["python3", "-c", script, JSON.stringify(pinned), JSON.stringify(hidden)];
        traySaveProc.running = true;
    }

    Process { id: traySaveProc }

    FileView {
        path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const cfg = JSON.parse(text());
                const layout = cfg?.bar?.layout || ({});
                for (const region of Object.values(layout)) {
                    if (!Array.isArray(region)) continue;
                    const tray = region.find(e => e && e.id === "omarchy.tray");
                    if (tray) {
                        extras.pinnedTrayIds = Array.isArray(tray.pinned) ? tray.pinned.map(String) : [];
                        extras.hiddenTrayIds = Array.isArray(tray.hidden) ? tray.hidden.map(String) : [];
                        break;
                    }
                }
            } catch (_) {}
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
                extras.carbonPreset = String(cfg?.preset || "carbon");
                extras.carbonAccentOverride = String(cfg?.accent || "");
                const alpha = Number(cfg?.frameAlpha);
                extras.carbonFrameAlpha = isNaN(alpha) ? 1.0 : Math.max(0.0, Math.min(1.0, alpha));
            } catch (_) {}
        }
        onLoadFailed: {
            extras.carbonPreset = "carbon";
            extras.carbonAccentOverride = "";
            extras.carbonFrameAlpha = 1.0;
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme.name"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: extras.carbonActive = ["carbon", "linear-carbon"].includes(text().trim())
        onLoadFailed: extras.carbonActive = false
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    visible: carbonActive
    implicitWidth: vertical ? barThickness : horizontalRow.implicitWidth + 8
    implicitHeight: vertical ? verticalCol.implicitHeight + 8 : barThickness

    component ExtraButton: Controls.Button {
        id: btn
        property bool selected: false
        implicitWidth: 32
        implicitHeight: 32
        padding: 0
        hoverEnabled: true
        background: Rectangle {
            radius: 7
            color: btn.down || btn.selected
                ? Commons.Util.alpha(Commons.Color.foreground, 0.16)
                : btn.hovered || btn.visualFocus
                    ? Commons.Util.alpha(Commons.Color.foreground, 0.08)
                    : "transparent"
        }
    }

    component TrayIconButton: ExtraButton {
        id: iconBtn
        required property var modelData
        width: 28
        height: 28
        Accessible.name: modelData.title || modelData.id || "Tray icon"
        contentItem: Item {
            Image {
                readonly property int px: Math.round(width * Screen.devicePixelRatio)
                anchors.centerIn: parent
                width: 16
                height: 16
                sourceSize: Qt.size(px, px)
                source: iconBtn.modelData.icon
                fillMode: Image.PreserveAspectFit
            }
        }
        onClicked: {
            if (modelData.onlyMenu && modelData.menu) {
                trayMenuAnchor.menu = modelData.menu;
                trayMenuAnchor.anchor.item = iconBtn;
                trayMenuAnchor.open();
            } else {
                modelData.activate();
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton | Qt.MiddleButton
            onTapped: (_, button) => {
                if (button === Qt.MiddleButton) {
                    iconBtn.modelData.secondaryActivate();
                } else if (iconBtn.modelData.menu) {
                    trayMenuAnchor.menu = iconBtn.modelData.menu;
                    trayMenuAnchor.anchor.item = iconBtn;
                    trayMenuAnchor.open();
                }
            }
        }
    }

    // Bottom-left / top-left icon-only Carbon Settings trigger
    ExtraButton {
        id: settingsTriggerBtn
        visible: extras.carbonActive
        width: 32
        height: 32
        selected: extras.settingsOpen
        x: extras.vertical ? Math.round((parent.width - width) / 2) : 8
        y: extras.vertical ? 8 : Math.round((parent.height - height) / 2)
        Accessible.name: "Carbon Settings"
        contentItem: Item {
            anchors.fill: parent
            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -0.5
                renderType: Text.CurveRendering
                text: "󰒓"
                textFormat: Text.PlainText
                color: extras.settingsOpen ? extras.carbonAccent : extras.carbonInk
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(15 * Commons.Style.fontScale)
            }
        }
        onClicked: {
            extras.calendarOpen = false;
            extras.trayManageOpen = false;
            extras.settingsOpen = !extras.settingsOpen;
        }
    }

    // Horizontal layout (bottom / top)
    Row {
        id: horizontalRow
        visible: !extras.vertical
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Item {
            id: hTrayBox
            visible: extras.allTrayItems.length > 0
            height: 32
            width: hChevron.width + hTrayList.width + hPinnedList.width
            anchors.verticalCenter: parent.verticalCenter

            ExtraButton {
                id: hChevron
                width: 26
                height: 32
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: extras.trayExpanded ? "Hide system tray" : "Show system tray"
                onClicked: if (extras.drawerItems.length > 0) extras.trayExpanded = !extras.trayExpanded
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        extras.calendarOpen = false;
                        extras.trayManageOpen = !extras.trayManageOpen;
                    }
                }
                contentItem: Item {
                    Shape {
                        anchors.centerIn: parent
                        width: 10
                        height: 10
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: hChevron.hovered ? Commons.Color.foreground : Commons.Util.alpha(Commons.Color.foreground, 0.65)
                            strokeWidth: 1.5
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            startX: extras.trayExpanded ? 3 : 7
                            startY: 1.5
                            PathLine { x: extras.trayExpanded ? 7 : 3; y: 5 }
                            PathLine { x: extras.trayExpanded ? 3 : 7; y: 8.5 }
                        }
                    }
                }
            }

            ListView {
                id: hTrayList
                anchors.right: hPinnedList.left
                anchors.verticalCenter: parent.verticalCenter
                readonly property int extent: 28
                width: extras.trayExpanded ? extras.drawerItems.length * extent : 0
                height: extent
                clip: true
                orientation: ListView.Horizontal
                layoutDirection: Qt.RightToLeft
                interactive: false
                model: extras.drawerItems
                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                delegate: TrayIconButton {}
            }

            Row {
                id: hPinnedList
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: extras.pinnedItems
                    delegate: TrayIconButton {}
                }
            }
        }

        ExtraButton {
            id: hDateBtn
            width: hDateText.implicitWidth + 16
            height: 32
            selected: extras.calendarOpen
            anchors.verticalCenter: parent.verticalCenter
            Accessible.name: "Toggle calendar (right-click format, middle-click timezone)"
            contentItem: Text {
                id: hDateText
                renderType: Text.CurveRendering
                text: extras.formattedDate(clock.date, extras.horizontalFormats[extras.formatIndex % extras.horizontalFormats.length])
                textFormat: Text.PlainText
                color: Commons.Color.foreground
                font.pixelSize: Math.round(12 * Commons.Style.fontScale)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: {
                extras.trayManageOpen = false;
                extras.calendarOpen = !extras.calendarOpen;
            }
            TapHandler {
                acceptedButtons: Qt.RightButton | Qt.MiddleButton
                onTapped: (_, button) => {
                    if (button === Qt.RightButton)
                        extras.formatIndex = (extras.formatIndex + 1) % extras.horizontalFormats.length;
                    else
                        Quickshell.execDetached(["omarchy-menu-timezone"]);
                }
            }
        }
    }

    // Vertical layout (left / right)
    Column {
        id: verticalCol
        visible: extras.vertical
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        Item {
            id: vTrayBox
            visible: extras.allTrayItems.length > 0
            width: 32
            height: vChevron.height + vTrayList.height + vPinnedList.height
            anchors.horizontalCenter: parent.horizontalCenter

            ExtraButton {
                id: vChevron
                width: 32
                height: 26
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                Accessible.name: extras.trayExpanded ? "Hide system tray" : "Show system tray"
                onClicked: if (extras.drawerItems.length > 0) extras.trayExpanded = !extras.trayExpanded
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        extras.calendarOpen = false;
                        extras.trayManageOpen = !extras.trayManageOpen;
                    }
                }
                contentItem: Item {
                    Shape {
                        anchors.centerIn: parent
                        width: 10
                        height: 10
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: vChevron.hovered ? Commons.Color.foreground : Commons.Util.alpha(Commons.Color.foreground, 0.65)
                            strokeWidth: 1.5
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            startX: 1.5
                            startY: extras.trayExpanded ? 3 : 7
                            PathLine { x: 5; y: extras.trayExpanded ? 7 : 3 }
                            PathLine { x: 8.5; y: extras.trayExpanded ? 3 : 7 }
                        }
                    }
                }
            }

            ListView {
                id: vTrayList
                anchors.bottom: vPinnedList.top
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property int extent: 28
                width: extent
                height: extras.trayExpanded ? extras.drawerItems.length * extent : 0
                clip: true
                orientation: ListView.Vertical
                interactive: false
                model: extras.drawerItems
                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                delegate: TrayIconButton {}
            }

            Column {
                id: vPinnedList
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                Repeater {
                    model: extras.pinnedItems
                    delegate: TrayIconButton {}
                }
            }
        }

        ExtraButton {
            id: vDateBtn
            width: 36
            height: 36
            selected: extras.calendarOpen
            anchors.horizontalCenter: parent.horizontalCenter
            Accessible.name: "Toggle calendar (right-click format, middle-click timezone)"
            contentItem: Text {
                renderType: Text.CurveRendering
                text: extras.formattedDate(clock.date, extras.verticalFormats[extras.formatIndex % extras.verticalFormats.length])
                textFormat: Text.PlainText
                color: Commons.Color.foreground
                font.pixelSize: Math.round(10 * Commons.Style.fontScale)
                lineHeight: 0.95
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: {
                extras.trayManageOpen = false;
                extras.calendarOpen = !extras.calendarOpen;
            }
            TapHandler {
                acceptedButtons: Qt.RightButton | Qt.MiddleButton
                onTapped: (_, button) => {
                    if (button === Qt.RightButton)
                        extras.formatIndex = (extras.formatIndex + 1) % extras.verticalFormats.length;
                    else
                        Quickshell.execDetached(["omarchy-menu-timezone"]);
                }
            }
        }
    }

    QsMenuAnchor {
        id: trayMenuAnchor
        anchor.window: extras.dockWindow
    }

    // Tray Pin/Hide management popup
    PanelWindow { // qmllint disable uncreatable-type
        id: trayManagePopup
        screen: extras.dockWindow ? extras.dockWindow.screen : null
        visible: extras.trayManageOpen && extras.carbonActive
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hypershell-dock-tray-manage"
        WlrLayershell.keyboardFocus: extras.trayManageOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region {
            width: trayManagePopup.visible ? trayManagePopup.width : 0
            height: trayManagePopup.visible ? trayManagePopup.height : 0
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => {
                const pt = mapToItem(manageCard, mouse.x, mouse.y);
                if (pt.x < 0 || pt.y < 0 || pt.x > manageCard.width || pt.y > manageCard.height)
                    extras.trayManageOpen = false;
            }
        }

        Rectangle {
            id: manageCard
            focus: true
            Keys.onEscapePressed: extras.trayManageOpen = false
            width: 240
            height: Math.min(320, manageCol.implicitHeight + 20)
            radius: 10
            color: Commons.Color.popups.background
            border.width: 1
            border.color: Commons.Color.popups.border
            x: extras.position === "left" ? extras.barThickness + 8
                : extras.position === "right" ? parent.width - extras.barThickness - width - 8
                : parent.width - width - 12
            y: extras.position === "top" ? extras.barThickness + 8
                : parent.height - (extras.vertical ? 12 : extras.barThickness + 8) - height

            ColumnLayout {
                id: manageCol
                anchors { left: parent.left; right: parent.right; top: parent.top }
                anchors.margins: 12
                spacing: 8

                Text {
                    text: "System Tray"
                    color: Commons.Color.foreground
                    font.pixelSize: Math.round(13 * Commons.Style.fontScale)
                    font.weight: Font.Medium
                }

                Repeater {
                    model: extras.allTrayItems
                    delegate: RowLayout {
                        id: trayRow
                        required property var modelData
                        readonly property string key: extras.trayKey(modelData)
                        readonly property bool isPinned: extras.pinnedTrayIds.includes(key)
                        readonly property bool isHidden: extras.hiddenTrayIds.includes(key)
                        Layout.fillWidth: true
                        spacing: 6

                        Image {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            Layout.maximumWidth: 16
                            Layout.maximumHeight: 16
                            sourceSize: Qt.size(32, 32)
                            source: trayRow.modelData.icon
                            fillMode: Image.PreserveAspectFit
                        }
                        Text {
                            Layout.fillWidth: true
                            text: trayRow.modelData.title || trayRow.modelData.id || "App"
                            color: Commons.Color.foreground
                            font.pixelSize: Math.round(12 * Commons.Style.fontScale)
                            elide: Text.ElideRight
                        }
                        ExtraButton {
                            width: 44; height: 24
                            selected: trayRow.isPinned
                            contentItem: Text {
                                text: trayRow.isPinned ? "Pinned" : "Pin"
                                font.pixelSize: Math.round(11 * Commons.Style.fontScale)
                                color: trayRow.isPinned ? Commons.Color.accent : Commons.Color.foreground
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: extras.setTrayPref(trayRow.key, trayRow.isPinned ? "normal" : "pin")
                        }
                        ExtraButton {
                            width: 44; height: 24
                            selected: trayRow.isHidden
                            contentItem: Text {
                                text: trayRow.isHidden ? "Hidden" : "Hide"
                                font.pixelSize: Math.round(11 * Commons.Style.fontScale)
                                color: trayRow.isHidden ? Commons.Color.accent : Commons.Color.foreground
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: extras.setTrayPref(trayRow.key, trayRow.isHidden ? "normal" : "hide")
                        }
                    }
                }
            }
        }
    }

    // Centered Frameshell-style Carbon Settings modal
    PanelWindow { // qmllint disable uncreatable-type
        id: settingsPopup
        screen: extras.dockWindow ? extras.dockWindow.screen : null
        visible: extras.settingsOpen && extras.carbonActive
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        // Below the 0.25 blur threshold: only the Settings card is blurred.
        color: Qt.rgba(0, 0, 0, 0.20)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hypershell-carbon-settings"
        WlrLayershell.keyboardFocus: extras.settingsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region {
            width: settingsPopup.visible ? settingsPopup.width : 0
            height: settingsPopup.visible ? settingsPopup.height : 0
        }

        onVisibleChanged: if (visible) settingsCard.forceActiveFocus()

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => {
                const pt = mapToItem(settingsCard, mouse.x, mouse.y);
                if (pt.x < 0 || pt.y < 0 || pt.x > settingsCard.width || pt.y > settingsCard.height)
                    extras.settingsOpen = false;
            }
        }

        Rectangle {
            id: settingsCard
            focus: true
            Keys.onEscapePressed: extras.settingsOpen = false
            anchors.centerIn: parent
            width: Math.min(772, Math.max(420, parent.width - 64))
            height: Math.min(532, Math.max(360, parent.height - 120))
            radius: 14
            color: extras.carbonFrameColor
            border.width: 1
            border.color: Commons.Color.popups.border

            CarbonSettingsPanel {
                id: settingsPanel
                anchors.fill: parent
                anchors.margins: 16
                onDismissRequested: extras.settingsOpen = false
            }
        }
    }

    // Calendar popup anchored to whichever edge the extended dock sits on.
    PanelWindow { // qmllint disable uncreatable-type
        id: calendarPopup
        screen: extras.dockWindow ? extras.dockWindow.screen : null
        visible: extras.calendarOpen && extras.carbonActive
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hypershell-dock-calendar"
        WlrLayershell.keyboardFocus: extras.calendarOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region {
            width: calendarPopup.visible ? calendarPopup.width : 0
            height: calendarPopup.visible ? calendarPopup.height : 0
        }

        property date month: new Date(clock.date.getFullYear(), clock.date.getMonth(), 1)
        onVisibleChanged: if (visible) {
            month = new Date(clock.date.getFullYear(), clock.date.getMonth(), 1);
            calCard.forceActiveFocus();
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => {
                const pt = mapToItem(calCard, mouse.x, mouse.y);
                if (pt.x < 0 || pt.y < 0 || pt.x > calCard.width || pt.y > calCard.height)
                    extras.calendarOpen = false;
            }
        }

        Rectangle {
            id: calCard
            focus: true
            Keys.onEscapePressed: extras.calendarOpen = false
            width: 300
            height: calCol.implicitHeight + 24
            radius: 10
            color: Commons.Color.popups.background
            border.width: 1
            border.color: Commons.Color.popups.border
            x: extras.position === "left" ? extras.barThickness + 8
                : extras.position === "right" ? parent.width - extras.barThickness - width - 8
                : parent.width - width - 12
            y: extras.position === "top" ? extras.barThickness + 8
                : parent.height - (extras.vertical ? 12 : extras.barThickness + 8) - height

            readonly property int weekStart: Qt.locale().firstDayOfWeek
            readonly property var headers: ["Wk"].concat(ClockModel.weekdayOrder(weekStart)
                .map(day => Qt.locale().standaloneDayName(day || 7, Locale.ShortFormat)))
            readonly property var cells: {
                const todayKey = ClockModel.dateKey(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate());
                const result = [];
                for (const row of ClockModel.monthGrid(calendarPopup.month.getFullYear(), calendarPopup.month.getMonth(), weekStart, todayKey)) {
                    result.push({ text: row.week, muted: true, today: false });
                    for (const day of row.days)
                        result.push({ text: day.day, muted: !day.inMonth, today: day.today });
                }
                return result;
            }

            ColumnLayout {
                id: calCol
                anchors { left: parent.left; right: parent.right; top: parent.top }
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    ExtraButton {
                        width: 28; height: 28
                        contentItem: Text { text: "‹"; color: Commons.Color.foreground; font.pixelSize: Math.round(15 * Commons.Style.fontScale); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        onClicked: calendarPopup.month = new Date(calendarPopup.month.getFullYear(), calendarPopup.month.getMonth() - 1, 1)
                    }
                    Text {
                        Layout.fillWidth: true
                        text: Qt.locale().toString(calendarPopup.month, "MMMM yyyy")
                        color: Commons.Color.foreground
                        font.pixelSize: Math.round(13 * Commons.Style.fontScale)
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignHCenter
                    }
                    ExtraButton {
                        width: 28; height: 28
                        contentItem: Text { text: "›"; color: Commons.Color.foreground; font.pixelSize: Math.round(15 * Commons.Style.fontScale); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        onClicked: calendarPopup.month = new Date(calendarPopup.month.getFullYear(), calendarPopup.month.getMonth() + 1, 1)
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 8
                    columnSpacing: 2
                    rowSpacing: 4

                    Repeater {
                        model: calCard.headers
                        delegate: Text {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData
                            color: Commons.Util.alpha(Commons.Color.foreground, 0.55)
                            font.pixelSize: Math.round(11 * Commons.Style.fontScale)
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }

                    Repeater {
                        model: calCard.cells
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 26
                            radius: 6
                            color: modelData.today ? Commons.Color.accent : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: modelData.text
                                font.pixelSize: Math.round(12 * Commons.Style.fontScale)
                                color: modelData.today ? Commons.Color.bar.background
                                    : modelData.muted ? Commons.Util.alpha(Commons.Color.foreground, 0.4)
                                    : Commons.Color.foreground
                            }
                        }
                    }
                }
            }
        }
    }
}
