import "../../../hypershell"
import QtQuick
import Quickshell

// Adapts Omarchy's bar-widget contract (PluginBarApi + Bar widget routing)
// to Carbon's shell surfaces so official bar widgets and Super+Ctrl+*
// keybindings work natively inside HyperShell.
QtObject {
    id: adapter

    property var hostShell: null
    property var barWidgetRegistry: null
    property var barConfig: ({})
    required property CarbonPalette themePalette

    property string position: "bottom"
    property bool vertical: false
    property int barSize: 42
    property bool barHidden: false
    property string fontFamily: "JetBrainsMono Nerd Font"
    property bool transparent: false
    property bool foregroundAnimationEnabled: true
    property bool centerSectionRevealHeld: false
    property bool centerHoverRevealSuppressed: false
    property bool traySectionDragActive: false
    property bool traySectionPopoutOpen: false

    readonly property color foreground: themePalette.ink
    readonly property color barForeground: themePalette.ink
    readonly property color background: themePalette.frame
    readonly property color urgent: "#db9191"
    readonly property var layoutConfig: barConfig && typeof barConfig.layout === "object" && barConfig.layout !== null
        ? barConfig.layout
        : ({})

    property var activePopout: null
    property var clickTargets: []
    property var lastPopoutCard: null
    property var slots: []
    signal slotUpdated(var slot)
    signal shuttingDown()
    property bool widgetsEnabled: false
    readonly property var _widgetShellCache: ({})

    signal tooltipRequested(var target, string text)
    signal tooltipHidden(var target)
    signal notchSummonRequested(string pluginId)
    signal notchHideRequested(string pluginId)

    property string activeNotchModule: ""
    property bool notchOpen: false

    function barSizeFor(_screenName) {
        return barSize;
    }

    function setCenterHoverRevealSuppressed(value) {
        centerHoverRevealSuppressed = !!value;
    }

    function showTooltip(target, text) {
        tooltipRequested(target, String(text || ""));
    }

    function hideTooltip(target) {
        tooltipHidden(target);
    }

    function registerClickTarget(target) {
        if (!target || clickTargets.indexOf(target) !== -1) return;
        const next = clickTargets.slice();
        next.push(target);
        clickTargets = next;
    }

    function unregisterClickTarget(target) {
        const index = clickTargets.indexOf(target);
        if (index === -1) return;
        const next = clickTargets.slice();
        next.splice(index, 1);
        clickTargets = next;
    }

    function requestPopout(owner) {
        if (!owner) return;
        if (activePopout && activePopout !== owner) {
            const previous = activePopout;
            if (typeof previous.closeForPopoutSwitch === "function")
                previous.closeForPopoutSwitch();
            else if (typeof previous.close === "function")
                previous.close();
        }
        activePopout = owner;
    }

    function releasePopout(owner) {
        if (activePopout === owner)
            activePopout = null;
    }

    function notePopoutCard(card) {
        lastPopoutCard = card || null;
    }

    function popoutCardFor(_owner) {
        return lastPopoutCard;
    }

    function targetBelongsToWindow(target, window) {
        if (!target || !window) return false;
        return !!(target.QsWindow && target.QsWindow.window === window);
    }

    function run(command) {
        const cmd = String(command || "");
        if (cmd)
            Quickshell.execDetached(["bash", "-c", cmd]);
    }

    function registerSlot(slot) {
        if (!slot || slots.indexOf(slot) !== -1) return;
        const next = slots.slice();
        next.push(slot);
        slots = next;
        slotUpdated(slot);
    }

    function unregisterSlot(slot) {
        const index = slots.indexOf(slot);
        if (index === -1) return;
        const next = slots.slice();
        next.splice(index, 1);
        slots = next;
    }

    function moduleWidgets(pluginId) {
        const id = String(pluginId || "");
        const items = [];
        if (!id) return items;
        for (let i = 0; i < slots.length; i++) {
            const slot = slots[i];
            if (!slot || !slot.activeItem || slot.moduleName !== id) continue;
            items.push(slot.activeItem);
        }
        return items;
    }

    function isPanelCapable(item) {
        return !!item
            && typeof item.open === "function"
            && typeof item.close === "function"
            && item.opened !== undefined;
    }

    function findPanelWidget(pluginId) {
        const id = String(pluginId || "");
        if (!id) return null;
        for (let i = 0; i < slots.length; i++) {
            const slot = slots[i];
            if (!slot || slot.moduleName !== id) continue;
            if (isPanelCapable(slot.activeItem))
                return slot.activeItem;
        }
        return null;
    }

    function findKeyboardPanel(item, depth, visited) {
        if (!item) return null;
        const level = depth === undefined ? 0 : depth;
        const seen = visited || [];
        if (level > 12 || seen.indexOf(item) !== -1) return null;
        seen.push(item);
        if (item.content !== undefined && item.contentWidth !== undefined
                && item.open !== undefined && item.loadedContent !== undefined)
            return item;

        // Omarchy's weather and clock widgets put the panel inside a Loader.
        // Loader.item is not reliably present in its data/children lists.
        if (item.item) {
            const loaded = findKeyboardPanel(item.item, level + 1, seen);
            if (loaded) return loaded;
        }
        const list = item.data || item.children || [];
        for (let i = 0; i < list.length; i++) {
            const nested = findKeyboardPanel(list[i], level + 1, seen);
            if (nested) return nested;
        }
        return null;
    }

    function suppressFloatingPopup(item) {
        const kp = findKeyboardPanel(item);
        if (kp)
            kp.open = false;
    }

    readonly property var notchHostedModules: [
        "omarchy.agents",
        "omarchy.audio",
        "omarchy.monitor",
        "omarchy.network",
        "omarchy.bluetooth",
        "omarchy.power",
        "omarchy.weather",
        "omarchy.elsewhen",
        "omarchy.camera",
        "omarchy.mv7plus",
        "omarchy.keyboard-layout",
        "omarchy.system-update"
    ]

    function isNotchHosted(pluginId) {
        return notchHostedModules.indexOf(String(pluginId || "")) !== -1;
    }

    function summonBarWidget(pluginId) {
        const id = String(pluginId || "");
        if (isNotchHosted(id)) {
            notchSummonRequested(id);
            return true;
        }
        const item = findPanelWidget(id);
        if (!item) return false;
        item.open();
        return true;
    }

    function hideBarWidget(pluginId) {
        const id = String(pluginId || "");
        if (isNotchHosted(id)) {
            notchHideRequested(id);
            return true;
        }
        const item = findPanelWidget(id);
        if (!item) return false;
        item.close();
        return true;
    }

    function isBarWidgetOpen(pluginId) {
        const id = String(pluginId || "");
        if (isNotchHosted(id))
            return notchOpen && activeNotchModule === id;
        const item = findPanelWidget(id);
        return !!item && item.opened === true;
    }

    function panelSlotsForRegion(region) {
        const targetRegion = String(region || "");
        const matching = [];
        for (let i = 0; i < slots.length; i++) {
            const slot = slots[i];
            if (!slot || slot.region !== targetRegion) continue;
            const item = slot.activeItem;
            if (!item || !item.visible || !isPanelCapable(item)) continue;
            matching.push(slot);
        }
        matching.sort((a, b) => a.orderIndex - b.orderIndex);
        return matching;
    }

    function panelWidgetIdAt(region, index) {
        const matching = panelSlotsForRegion(region);
        const slot = matching[Math.round(Number(index)) - 1];
        return slot ? String(slot.moduleName || "") : "";
    }

    function switchPanelFrom(owner, direction) {
        if (!owner) return false;
        let currentSlot = null;
        for (let i = 0; i < slots.length; i++) {
            if (slots[i] && slots[i].activeItem === owner) {
                currentSlot = slots[i];
                break;
            }
        }
        if (!currentSlot) return false;
        const matching = panelSlotsForRegion(currentSlot.region);
        if (matching.length < 2) return false;
        const currentIndex = matching.indexOf(currentSlot);
        if (currentIndex < 0) return false;
        const step = direction < 0 ? -1 : 1;
        const nextSlot = matching[(currentIndex + step + matching.length) % matching.length];
        if (!nextSlot || !nextSlot.activeItem || nextSlot.activeItem === owner) return false;
        nextSlot.activeItem.open();
        return true;
    }

    // Combines the bar's firstPartyServiceFor capability with the entry's
    // scoped shell facade so both media/indicator services and per-entry
    // summon/settings calls work for hosted widgets.
    function shellForWidget(ownerId, moduleName) {
        const key = String(ownerId || "") + "::" + String(moduleName || "");
        if (_widgetShellCache[key]) return _widgetShellCache[key];

        const entryShell = hostShell && typeof hostShell.pluginShellForBarEntry === "function"
            ? hostShell.pluginShellForBarEntry(String(ownerId || ""), String(moduleName || ""))
            : null;
        const facade = widgetShellComponent.createObject(adapter, {
            hostShell: Qt.binding(() => adapter.hostShell),
            entryShell: entryShell,
            pluginId: String(moduleName || ""),
            barConfig: Qt.binding(() => adapter.barConfig)
        });
        _widgetShellCache[key] = facade;
        return facade;
    }

    readonly property Component widgetShellComponent: Component {
        QtObject {
            property var hostShell: null
            property var entryShell: null
            property string pluginId: ""
            property var barConfig: ({})

            function firstPartyServiceFor(id) {
                return hostShell && typeof hostShell.firstPartyServiceFor === "function"
                    ? hostShell.firstPartyServiceFor(String(id || ""))
                    : null;
            }

            function summon(id, payloadJson) {
                return entryShell && typeof entryShell.summon === "function"
                    ? entryShell.summon(String(id || ""), String(payloadJson || ""))
                    : false;
            }

            function hide(id) {
                return entryShell && typeof entryShell.hide === "function"
                    ? entryShell.hide(String(id || ""))
                    : false;
            }

            function toggle(id, payloadJson) {
                return entryShell && typeof entryShell.toggle === "function"
                    ? entryShell.toggle(String(id || ""), String(payloadJson || ""))
                    : false;
            }

            function isPluginOpen(id) {
                return entryShell && typeof entryShell.isPluginOpen === "function"
                    ? entryShell.isPluginOpen(String(id || ""))
                    : false;
            }

            function updateEntryInline(id, settings) {
                return entryShell && typeof entryShell.updateEntryInline === "function"
                    ? entryShell.updateEntryInline(String(id || ""), settings)
                    : false;
            }
        }
    }
}
