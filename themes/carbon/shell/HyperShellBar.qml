import QtQuick
import Quickshell

CarbonShell {
    colorsPath: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"

    // Omarchy uses these properties to place its own popups.
    readonly property string position: "bottom"
    readonly property int barSize: dockHeight
    readonly property bool barHidden: dockHeight === 0
    readonly property var screenBarSizes: targetScreen ? ({ [targetScreen.name]: barSize }) : ({})
}
