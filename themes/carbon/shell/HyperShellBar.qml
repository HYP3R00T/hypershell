import QtQuick
import Quickshell
import "hypershell" as Carbon

Carbon.CarbonShell {
    colorsPath: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"

    // Injected by omarchy-shell's configureBar().
    property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
    property var shell: null
    property var manifest: null
    property var barWidgetRegistry: null
    property var pluginRegistry: null
    property var barConfig: ({})

    // Omarchy uses these properties and methods to place popups and route
    // Super+Ctrl+* / Super+Ctrl+1..9 widget hotkeys.
    readonly property string position: "top"
    readonly property int barSize: bezel + 30
    readonly property bool barHidden: barHiddenByToggle
    readonly property string fontFamily: barAdapter.fontFamily
    readonly property var screenBarSizes: targetScreen ? ({ [targetScreen.name]: barSize }) : ({})

    hostShell: shell
    hostBarWidgetRegistry: barWidgetRegistry
    hostBarConfig: barConfig

    function summonBarWidget(pluginId) {
        return barAdapter.summonBarWidget(pluginId);
    }

    function hideBarWidget(pluginId) {
        return barAdapter.hideBarWidget(pluginId);
    }

    function isBarWidgetOpen(pluginId) {
        return barAdapter.isBarWidgetOpen(pluginId);
    }

    function panelWidgetIdAt(region, index) {
        return barAdapter.panelWidgetIdAt(region, index);
    }
}
