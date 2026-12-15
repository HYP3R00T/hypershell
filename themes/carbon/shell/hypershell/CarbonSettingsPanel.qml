pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// Quick Carbon theme and extended-dock settings hosted inside the bottom-left
// CornerZoneWindow drawer.
ColumnLayout {
    id: panel

    required property CarbonPalette themePalette
    signal dismissRequested()

    property string dockPosition: "bottom"
    property string dockBackground: "auto"
    property string dockVisibility: "always"
    property bool gapless: false

    spacing: 10
    implicitWidth: 260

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

    Process {
        id: gaplessProbe
        running: true
        command: ["test", "-f", Quickshell.env("HOME") + "/.local/state/omarchy/toggles/hypr/window-no-gaps.lua"]
        onExited: code => panel.gapless = (code === 0)
    }

    component ChoiceChip: Controls.Button {
        id: chip
        property bool active: false
        property string labelText: ""
        Layout.fillWidth: true
        implicitHeight: 28
        padding: 0
        hoverEnabled: true
        background: Rectangle {
            radius: 6
            color: chip.active ? panel.themePalette.accent
                : chip.hovered ? panel.themePalette.hover : panel.themePalette.tile
            border.width: 1
            border.color: chip.active ? panel.themePalette.accent : panel.themePalette.track
        }
        contentItem: Text {
            text: chip.labelText
            textFormat: Text.PlainText
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Math.round(11 * Commons.Style.fontScale)
            font.weight: chip.active ? Font.DemiBold : Font.Normal
            color: chip.active ? panel.themePalette.frame : panel.themePalette.ink
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        Text {
            text: "Dock Position"
            color: panel.themePalette.muted
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Math.round(11 * Commons.Style.fontScale)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            ChoiceChip { labelText: "Bottom"; active: panel.dockPosition === "bottom"; onClicked: Quickshell.execDetached(["omarchy", "dock", "position", "bottom"]) }
            ChoiceChip { labelText: "Left"; active: panel.dockPosition === "left"; onClicked: Quickshell.execDetached(["omarchy", "dock", "position", "left"]) }
            ChoiceChip { labelText: "Right"; active: panel.dockPosition === "right"; onClicked: Quickshell.execDetached(["omarchy", "dock", "position", "right"]) }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        Text {
            text: "Dock Background"
            color: panel.themePalette.muted
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Math.round(11 * Commons.Style.fontScale)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            ChoiceChip { labelText: "Auto"; active: panel.dockBackground === "auto"; onClicked: Quickshell.execDetached(["omarchy", "dock", "background", "auto"]) }
            ChoiceChip { labelText: "Glassy"; active: panel.dockBackground === "glassy"; onClicked: Quickshell.execDetached(["omarchy", "dock", "background", "glassy"]) }
            ChoiceChip { labelText: "Clear"; active: panel.dockBackground === "none"; onClicked: Quickshell.execDetached(["omarchy", "dock", "background", "none"]) }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        Text {
            text: "Dock Visibility"
            color: panel.themePalette.muted
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Math.round(11 * Commons.Style.fontScale)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            ChoiceChip { labelText: "Always"; active: panel.dockVisibility === "always"; onClicked: Quickshell.execDetached(["omarchy", "dock", "visibility", "always"]) }
            ChoiceChip { labelText: "First App"; active: panel.dockVisibility === "first-app"; onClicked: Quickshell.execDetached(["omarchy", "dock", "visibility", "first-app"]) }
            ChoiceChip { labelText: "Hidden"; active: panel.dockVisibility === "hidden"; onClicked: Quickshell.execDetached(["omarchy", "dock", "visibility", "hidden"]) }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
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
    }
}
