import QtQuick

// Declarative 6-zone layout map for Carbon.
// Move modules or change triggerMode ("hover" | "click" | "both") here
// without touching individual zone windows or positioning code.
QtObject {
    id: zoneMap

    // Top row: invisible edge/corner triggers (except topCenter's collapsed notch pill).
    property var topLeft: ({
        triggerMode: "both",
        module: "placeholder",
        title: "Top Left",
        widgetIds: []
    })

    property var topCenter: ({
        triggerMode: "both",
        module: "notch",
        title: "Control Notch",
        hoverWidgetIds: ["omarchy.indicators", "omarchy.weather"],
        widgetIds: [
            "omarchy.weather",
            "omarchy.agents",
            "omarchy.elsewhen",
            "omarchy.keyboard-layout",
            "omarchy.camera",
            "omarchy.mv7plus",
            "omarchy.audio",
            "omarchy.monitor",
            "omarchy.bluetooth",
            "omarchy.network",
            "omarchy.power",
            "omarchy.indicators",
            "omarchy.system-update"
        ]
    })

    property var topRight: ({
        triggerMode: "hover",
        module: "notifications",
        title: "Notifications",
        widgetIds: []
    })

    // Bottom row: Omarchy's dock owns the bottom center; left corner remains available.
    property var bottomLeft: ({
        triggerMode: "click",
        module: "carbon-settings",
        title: "Carbon Settings",
        widgetIds: []
    })

    property var bottomCenter: ({
        triggerMode: "none",
        module: "omarchy-dock",
        title: "Apps",
        widgetIds: []
    })

    property var bottomRight: ({
        triggerMode: "none",
        module: "placeholder",
        title: "Bottom Right",
        widgetIds: []
    })

    function configFor(zoneId) {
        switch (String(zoneId || "")) {
        case "topLeft": return topLeft;
        case "topCenter": return topCenter;
        case "topRight": return topRight;
        case "bottomLeft": return bottomLeft;
        case "bottomCenter": return bottomCenter;
        case "bottomRight": return bottomRight;
        default: return ({ triggerMode: "both", module: "placeholder", widgetIds: [] });
        }
    }

    function zoneForModule(moduleName) {
        const target = String(moduleName || "");
        const ids = ["topLeft", "topCenter", "topRight", "bottomLeft", "bottomCenter", "bottomRight"];
        for (let i = 0; i < ids.length; i++) {
            const cfg = configFor(ids[i]);
            if (cfg && cfg.module === target)
                return ids[i];
        }
        return "";
    }
}
