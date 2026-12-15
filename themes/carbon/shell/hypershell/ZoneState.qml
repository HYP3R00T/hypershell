import QtQuick

// Shared 3-state (collapsed -> hovered -> expanded) and inward-direction
// helper for Carbon's six screen hot zones.
QtObject {
    id: state

    // One of: "topLeft", "topCenter", "topRight", "bottomLeft", "bottomCenter", "bottomRight"
    property string zoneId: "topCenter"
    // One of: "hover", "click", "both"
    property string triggerMode: "both"
    property bool motionEnabled: true
    property bool hovered: false
    property bool expanded: false

    readonly property bool isTop: zoneId.startsWith("top")
    readonly property bool isBottom: zoneId.startsWith("bottom")
    readonly property bool isLeft: zoneId.endsWith("Left")
    readonly property bool isRight: zoneId.endsWith("Right")
    readonly property bool isCenter: zoneId.endsWith("Center")

    readonly property bool allowsHover: triggerMode === "hover" || triggerMode === "both"
    readonly property bool allowsClick: triggerMode === "click" || triggerMode === "both"

    readonly property bool hoverActive: allowsHover && hovered && !expanded
    readonly property bool expandActive: allowsClick ? expanded : (allowsHover && hovered)
    // Visual stage: "expanded" | "hovered" | "collapsed"
    readonly property string stage: expandActive ? "expanded" : (hoverActive ? "hovered" : "collapsed")
    readonly property bool open: stage !== "collapsed"

    readonly property PanelReveal hoverReveal: PanelReveal {
        open: state.hoverActive || state.expandActive
        motionEnabled: state.motionEnabled
        openDuration: 190
        closeDuration: 140
    }

    readonly property PanelReveal expandReveal: PanelReveal {
        open: state.expandActive
        motionEnabled: state.motionEnabled
        openDuration: 220
        closeDuration: 150
    }

    readonly property real hoverProgress: hoverReveal.progress
    readonly property real expandProgress: expandReveal.progress

    function setHovered(active) {
        hovered = !!active;
    }

    function toggleExpanded() {
        if (!allowsClick) return;
        expanded = !expanded;
    }

    function openExpanded() {
        if (!allowsClick) return;
        expanded = true;
    }

    function dismiss() {
        expanded = false;
        hovered = false;
    }
}
