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

// Carbon extended-dock extras: system tray drawer and date/calendar trigger
// embedded directly inside DockWindow's extended bar strip.
Item {
    id: extras

    required property var dockWindow
    required property string position
    required property bool vertical
    required property int barThickness

    property bool carbonActive: false
    property bool trayExpanded: false
    property bool calendarOpen: false

    readonly property var trayItems: SystemTray.items.values.filter(item => item.status !== Status.Passive)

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
                ? Commons.Color.alpha(Commons.Color.foreground, 0.16)
                : btn.hovered || btn.visualFocus
                    ? Commons.Color.alpha(Commons.Color.foreground, 0.08)
                    : "transparent"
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
            visible: extras.trayItems.length > 0
            height: 32
            width: hChevron.width + hTrayList.width
            anchors.verticalCenter: parent.verticalCenter

            ExtraButton {
                id: hChevron
                width: 26
                height: 32
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: extras.trayExpanded ? "Hide system tray" : "Show system tray"
                onClicked: extras.trayExpanded = !extras.trayExpanded
                contentItem: Item {
                    Shape {
                        anchors.centerIn: parent
                        width: 10
                        height: 10
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: hChevron.hovered ? Commons.Color.foreground : Commons.Color.alpha(Commons.Color.foreground, 0.65)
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
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                readonly property int extent: 28
                width: extras.trayExpanded ? extras.trayItems.length * extent : 0
                height: extent
                clip: true
                orientation: ListView.Horizontal
                layoutDirection: Qt.RightToLeft
                interactive: false
                model: extras.trayItems
                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                delegate: ExtraButton {
                    id: hItem
                    required property var modelData
                    width: hTrayList.extent
                    height: hTrayList.extent
                    Accessible.name: modelData.title || modelData.id || "Tray icon"
                    contentItem: Item {
                        Image {
                            readonly property int px: Math.round(width * Screen.devicePixelRatio)
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            sourceSize: Qt.size(px, px)
                            source: hItem.modelData.icon
                            fillMode: Image.PreserveAspectFit
                        }
                    }
                    onClicked: {
                        if (modelData.onlyMenu && modelData.menu) {
                            trayMenuAnchor.menu = modelData.menu;
                            trayMenuAnchor.anchor.item = hItem;
                            trayMenuAnchor.open();
                        } else {
                            modelData.activate();
                        }
                    }
                    TapHandler {
                        acceptedButtons: Qt.RightButton | Qt.MiddleButton
                        onTapped: (_, button) => {
                            if (button === Qt.MiddleButton) {
                                hItem.modelData.secondaryActivate();
                            } else if (hItem.modelData.menu) {
                                trayMenuAnchor.menu = hItem.modelData.menu;
                                trayMenuAnchor.anchor.item = hItem;
                                trayMenuAnchor.open();
                            }
                        }
                    }
                }
            }
        }

        ExtraButton {
            id: hDateBtn
            width: hDateText.implicitWidth + 16
            height: 32
            selected: extras.calendarOpen
            anchors.verticalCenter: parent.verticalCenter
            Accessible.name: "Toggle calendar"
            contentItem: Text {
                id: hDateText
                renderType: Text.CurveRendering
                text: Qt.locale().toString(clock.date, "ddd d MMM")
                textFormat: Text.PlainText
                color: Commons.Color.foreground
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: extras.calendarOpen = !extras.calendarOpen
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
            visible: extras.trayItems.length > 0
            width: 32
            height: vChevron.height + vTrayList.height
            anchors.horizontalCenter: parent.horizontalCenter

            ExtraButton {
                id: vChevron
                width: 32
                height: 26
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                Accessible.name: extras.trayExpanded ? "Hide system tray" : "Show system tray"
                onClicked: extras.trayExpanded = !extras.trayExpanded
                contentItem: Item {
                    Shape {
                        anchors.centerIn: parent
                        width: 10
                        height: 10
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: vChevron.hovered ? Commons.Color.foreground : Commons.Color.alpha(Commons.Color.foreground, 0.65)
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
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property int extent: 28
                width: extent
                height: extras.trayExpanded ? extras.trayItems.length * extent : 0
                clip: true
                orientation: ListView.Vertical
                interactive: false
                model: extras.trayItems
                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                delegate: ExtraButton {
                    id: vItem
                    required property var modelData
                    width: vTrayList.extent
                    height: vTrayList.extent
                    Accessible.name: modelData.title || modelData.id || "Tray icon"
                    contentItem: Item {
                        Image {
                            readonly property int px: Math.round(width * Screen.devicePixelRatio)
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            sourceSize: Qt.size(px, px)
                            source: vItem.modelData.icon
                            fillMode: Image.PreserveAspectFit
                        }
                    }
                    onClicked: {
                        if (modelData.onlyMenu && modelData.menu) {
                            trayMenuAnchor.menu = modelData.menu;
                            trayMenuAnchor.anchor.item = vItem;
                            trayMenuAnchor.open();
                        } else {
                            modelData.activate();
                        }
                    }
                    TapHandler {
                        acceptedButtons: Qt.RightButton | Qt.MiddleButton
                        onTapped: (_, button) => {
                            if (button === Qt.MiddleButton) {
                                vItem.modelData.secondaryActivate();
                            } else if (vItem.modelData.menu) {
                                trayMenuAnchor.menu = vItem.modelData.menu;
                                trayMenuAnchor.anchor.item = vItem;
                                trayMenuAnchor.open();
                            }
                        }
                    }
                }
            }
        }

        ExtraButton {
            id: vDateBtn
            width: 36
            height: 36
            selected: extras.calendarOpen
            anchors.horizontalCenter: parent.horizontalCenter
            Accessible.name: "Toggle calendar"
            contentItem: Text {
                renderType: Text.CurveRendering
                text: Qt.locale().toString(clock.date, "dd\nMMM")
                textFormat: Text.PlainText
                color: Commons.Color.foreground
                font.pixelSize: 10
                lineHeight: 0.95
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: extras.calendarOpen = !extras.calendarOpen
        }
    }

    QsMenuAnchor {
        id: trayMenuAnchor
        anchor.window: extras.dockWindow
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
                        contentItem: Text { text: "‹"; color: Commons.Color.foreground; font.pixelSize: 15; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        onClicked: calendarPopup.month = new Date(calendarPopup.month.getFullYear(), calendarPopup.month.getMonth() - 1, 1)
                    }
                    Text {
                        Layout.fillWidth: true
                        text: Qt.locale().toString(calendarPopup.month, "MMMM yyyy")
                        color: Commons.Color.foreground
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignHCenter
                    }
                    ExtraButton {
                        width: 28; height: 28
                        contentItem: Text { text: "›"; color: Commons.Color.foreground; font.pixelSize: 15; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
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
                            color: Commons.Color.alpha(Commons.Color.foreground, 0.55)
                            font.pixelSize: 11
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
                                font.pixelSize: 12
                                color: modelData.today ? Commons.Color.bar.background
                                    : modelData.muted ? Commons.Color.alpha(Commons.Color.foreground, 0.4)
                                    : Commons.Color.foreground
                            }
                        }
                    }
                }
            }
        }
    }
}
