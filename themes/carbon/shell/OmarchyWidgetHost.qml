pragma ComponentBehavior: Bound

import QtQuick

// Hosts a single Omarchy bar-widget plugin instance inside Carbon's bar
// surfaces and injects the Bar + PluginBarApi contract expected by it.
Item {
    id: host

    required property OmarchyBarAdapter adapter
    required property var entry
    required property string region
    required property int orderIndex
    property string fixedEdge: "center"
    property bool carbonWorkspaceStyle: false
    property bool motionEnabled: false

    readonly property string moduleName: String(entry && entry.id ? entry.id : "")
    readonly property var moduleSettings: entry && typeof entry === "object" ? entry : ({})
    readonly property var registryComponent: {
        const registry = adapter ? adapter.barWidgetRegistry : null;
        const widgets = registry ? registry.widgets : null;
        if (!widgets || !moduleName) return null;
        return widgets[moduleName] ? widgets[moduleName].component : null;
    }
    readonly property var activeItem: widgetLoader.item
    readonly property bool widgetReady: !!activeItem && activeItem.visible && (activeItem.implicitWidth > 0 || activeItem.width > 0)

    visible: true
    implicitWidth: activeItem ? Math.max(0, activeItem.implicitWidth || activeItem.width) : 0
    implicitHeight: activeItem ? Math.max(0, activeItem.implicitHeight || activeItem.height || adapter.barSize) : 0

    Component.onCompleted: {
        updateShellFacade();
        adapter.registerSlot(host);
    }
    Component.onDestruction: adapter.unregisterSlot(host)

    onAdapterChanged: updateShellFacade()
    onRegionChanged: updateShellFacade()
    onOrderIndexChanged: updateShellFacade()
    onModuleNameChanged: updateShellFacade()
    onActiveItemChanged: Qt.callLater(injectProps)
    onModuleSettingsChanged: injectProps()
    onFixedEdgeChanged: injectProps()
    onCarbonWorkspaceStyleChanged: injectProps()
    onMotionEnabledChanged: injectProps()

    function updateShellFacade() {
        barFacade.shell = adapter && moduleName
            ? adapter.shellForWidget(region + ":" + orderIndex, moduleName)
            : null;
    }

    function injectProps() {
        const target = activeItem;
        if (!target) return;
        if ("fixedEdge" in target) target.fixedEdge = fixedEdge;
        if ("bar" in target) target.bar = barFacade;
        if ("moduleName" in target) target.moduleName = moduleName;
        if ("settings" in target) target.settings = moduleSettings;
        if ("carbonStyle" in target) target.carbonStyle = carbonWorkspaceStyle;
        if ("carbonMuted" in target) target.carbonMuted = adapter.themePalette.muted;
        if ("carbonMotion" in target) target.carbonMotion = motionEnabled;
        if (adapter && adapter.isNotchHosted(moduleName))
            adapter.suppressFloatingPopup(target);
    }

    QtObject {
        id: barFacade

        property var shell: null
        readonly property color foreground: host.adapter.foreground
        readonly property color barForeground: host.adapter.barForeground
        readonly property color background: host.adapter.background
        readonly property color urgent: host.adapter.urgent
        readonly property string fontFamily: host.adapter.fontFamily
        readonly property string position: host.adapter.position
        readonly property bool vertical: host.adapter.vertical
        readonly property int barSize: host.adapter.barSize
        readonly property bool transparent: host.adapter.transparent
        readonly property bool foregroundAnimationEnabled: host.adapter.foregroundAnimationEnabled
        readonly property bool centerSectionRevealHeld: host.adapter.centerSectionRevealHeld
        readonly property bool centerHoverRevealSuppressed: host.adapter.centerHoverRevealSuppressed
        readonly property bool traySectionDragActive: host.adapter.traySectionDragActive
        readonly property bool traySectionPopoutOpen: host.adapter.traySectionPopoutOpen
        readonly property var activePopout: host.adapter.activePopout
        readonly property var clickTargets: host.adapter.clickTargets
        readonly property var layoutConfig: host.adapter.layoutConfig

        function barSizeFor(screenName) { return host && host.adapter ? host.adapter.barSizeFor(screenName) : 42; }
        function setCenterHoverRevealSuppressed(value) { if (host && host.adapter) host.adapter.setCenterHoverRevealSuppressed(value); }
        function showTooltip(target, text) { if (host && host.adapter) host.adapter.showTooltip(target, text); }
        function hideTooltip(target) { if (host && host.adapter) host.adapter.hideTooltip(target); }
        function registerClickTarget(target) { if (host && host.adapter) host.adapter.registerClickTarget(target); }
        function unregisterClickTarget(target) { if (host && host.adapter) host.adapter.unregisterClickTarget(target); }
        function requestPopout(owner) { if (host && host.adapter) host.adapter.requestPopout(owner); }
        function releasePopout(owner) { if (host && host.adapter) host.adapter.releasePopout(owner); }
        function notePopoutCard(card) { if (host && host.adapter) host.adapter.notePopoutCard(card); }
        function popoutCardFor(owner) { return host && host.adapter ? host.adapter.popoutCardFor(owner) : null; }
        function switchPanelFrom(owner, direction) { return host && host.adapter ? host.adapter.switchPanelFrom(owner, direction) : false; }
        function targetBelongsToWindow(target, window) { return host && host.adapter ? host.adapter.targetBelongsToWindow(target, window) : false; }
        function moduleWidgets(id) { return host && host.adapter ? host.adapter.moduleWidgets(id) : []; }
        function run(command) { if (host && host.adapter) host.adapter.run(command); }
    }

    Loader {
        id: widgetLoader
        anchors.centerIn: parent
        active: host.registryComponent !== null
        sourceComponent: host.registryComponent
        onLoaded: {
            host.injectProps();
            Qt.callLater(host.injectProps);
        }
    }
}
