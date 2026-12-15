import QtQuick

// Where Carbon's surfaces sit. Which widgets they show comes from Omarchy's
// bar.layout in ~/.config/omarchy/shell.json, not from here:
//
// - The notch shows the bar.layout widgets. Its zone is bar.carbon.notch
//   ("topCenter" unless set). It hugs that zone's edge and opens toward the
//   middle of the screen.
// - A widget entry with a "zone" key ("topLeft" or "bottomLeft") moves into
//   that corner's drawer instead: omarchy bar set omarchy.weather zone topLeft
// - A zone with nothing assigned draws and opens nothing.
QtObject {
    id: zoneMap

    // Every zone, with the edge it hugs, where along that edge it sits, and
    // how it opens ("hover" | "click" | "both" | "none").
    readonly property var zones: ({
        topLeft: { edge: "top", align: "start", triggerMode: "hover" },
        topCenter: { edge: "top", align: "center", triggerMode: "both" },
        topRight: { edge: "top", align: "end", triggerMode: "hover", module: "notifications" },
        bottomLeft: { edge: "bottom", align: "start", triggerMode: "hover" },
        bottomCenter: { edge: "bottom", align: "center", triggerMode: "none", module: "omarchy-dock" },
        bottomRight: { edge: "bottom", align: "end", triggerMode: "none" }
    })

    // Corner drawers that can host widgets moved out of the notch.
    readonly property var cornerZones: ["topLeft", "bottomLeft"]

    function configFor(zoneId) {
        return zones[String(zoneId || "")] || { edge: "top", align: "center", triggerMode: "none" };
    }

    function zoneForModule(moduleName) {
        const target = String(moduleName || "");
        for (const id in zones) {
            if (zones[id].module === target)
                return id;
        }
        return "";
    }

    // The notch's zone from bar.carbon.notch, falling back to the top centre.
    function notchZone(barConfig) {
        const wanted = String(barConfig?.carbon?.notch || "topCenter");
        return zones[wanted] ? wanted : "topCenter";
    }

    // The widget ids bar.layout assigns to a corner drawer with "zone".
    function widgetsForZone(barConfig, zoneId) {
        const layout = barConfig?.layout || ({});
        const out = [];
        for (const section of ["left", "centerBegin", "center", "centerEnd", "right"]) {
            const entries = layout[section];
            if (!Array.isArray(entries)) continue;
            for (const entry of entries) {
                if (entry && entry.id && String(entry.zone || "") === zoneId)
                    out.push(String(entry.id));
            }
        }
        return out;
    }
}
