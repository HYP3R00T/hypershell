import QtQuick
import Quickshell

CarbonShell {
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
    readonly property string position: "bottom"
    readonly property int barSize: dockHeight
    readonly property bool barHidden: barHiddenByToggle || dockHeight === 0
    readonly property string fontFamily: barAdapter.fontFamily
    readonly property var screenBarSizes: targetScreen ? ({ [targetScreen.name]: barSize }) : ({})

    hostShell: shell
    hostBarWidgetRegistry: barWidgetRegistry
    hostBarConfig: barConfig

    function summonBarWidget(pluginId) {
        if (String(pluginId || "") === "omarchy.clock") {
            toggleBottomCalendar();
            return true;
        }
        return barAdapter.summonBarWidget(pluginId);
    }

    function hideBarWidget(pluginId) {
        if (String(pluginId || "") === "omarchy.clock") {
            setBottomCalendarOpen(false);
            return true;
        }
        return barAdapter.hideBarWidget(pluginId);
    }

    function isBarWidgetOpen(pluginId) {
        if (String(pluginId || "") === "omarchy.clock")
            return isBottomCalendarOpen();
        return barAdapter.isBarWidgetOpen(pluginId);
    }

    function panelWidgetIdAt(region, index) {
        return barAdapter.panelWidgetIdAt(region, index);
    }
}
