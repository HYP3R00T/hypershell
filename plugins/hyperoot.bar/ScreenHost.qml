import QtQuick

// Per-screen bar state the hosted widgets coordinate through: one open panel
// at a time, the click targets a panel's overlay forwards presses to, the
// last card a panel reported, and the widgets in layout order.
QtObject {
  id: host

  required property var root
  property string screenName: ""
  property string position: "top"
  property int slotSize: 26
  // Where panels hang from on this screen (see BarFacade.barSizeFor).
  property real strip: 26
  // Panels opened from the notch's tab rail hang beside it: their widgets get
  // a facade on the "left" edge whose strip ends at the rail (see WidgetSlot).
  property real railStrip: 0
  // Each panel's last card height, so the notch can place a rail panel's
  // hidden anchor where its card lands below the quick toggles.
  property var cardHeights: ({})
  property var layoutConfig: ({})

  property var activePopout: null
  property var clickTargets: []
  property var lastCard: null
  property var slots: []

  signal popoutOpened(var owner)
  signal panelRequested(var slot)
  signal hideRequested(var slot)

  // A hotkey or `omarchy-shell shell summon` asked for this widget's panel.
  function showPanel(slot) { host.panelRequested(slot) }
  // `omarchy-shell shell hide` asked for this widget's panel to close.
  function hidePanel(slot) { host.hideRequested(slot) }

  // The bottom strip's height, for panels that hang above it.
  property real bottomStrip: 0
  function stripFor(name, edge) {
    return edge === "left" ? host.railStrip : edge === "bottom" ? host.bottomStrip : host.strip
  }

  function registerClickTarget(target) {
    if (!target || clickTargets.indexOf(target) !== -1) return
    clickTargets = clickTargets.concat([target])
  }
  function unregisterClickTarget(target) {
    var i = clickTargets.indexOf(target)
    if (i === -1) return
    var next = clickTargets.slice()
    next.splice(i, 1)
    clickTargets = next
  }

  function requestPopout(owner) {
    if (activePopout === owner) return
    var previous = activePopout
    activePopout = owner
    if (previous) {
      if ("closeForPopoutSwitch" in previous) previous.closeForPopoutSwitch()
      else if ("close" in previous) previous.close()
    }
    host.popoutOpened(owner)
  }
  function releasePopout(owner) {
    if (activePopout === owner) activePopout = null
  }
  function notePopoutCard(card, moduleName) {
    if (card && moduleName && Number(card.height) > 0 && cardHeights[moduleName] !== Number(card.height)) {
      var next = Object.assign({}, cardHeights)
      next[moduleName] = Number(card.height)
      cardHeights = next
    }
    lastCard = card ? { screen: String(card.screen || ""), x: Number(card.x) || 0, y: Number(card.y) || 0,
      width: Number(card.width) || 0, height: Number(card.height) || 0 } : null
  }
  // Panels on one bar share a place, so a switch morphs the last card.
  function popoutCardFor(owner) {
    var c = lastCard
    return c ? { screen: c.screen, x: c.x, y: c.y, width: c.width, height: c.height } : null
  }

  function addSlot(slot) {
    if (slots.indexOf(slot) === -1) slots = slots.concat([slot])
  }
  function removeSlot(slot) {
    var i = slots.indexOf(slot)
    if (i === -1) return
    var next = slots.slice()
    next.splice(i, 1)
    slots = next
  }

  // Slots in on-screen order, left to right.
  function orderedSlots() {
    var list = slots.filter(function(s) { return s && s.visible !== false && s.item })
    list.sort(function(a, b) {
      var pa = a.mapToItem(null, 0, 0), pb = b.mapToItem(null, 0, 0)
      return pa.x !== pb.x ? pa.x - pb.x : (a.order || 0) - (b.order || 0)
    })
    return list
  }
  function panelSlots() {
    return orderedSlots().filter(function(s) { return s.hasPanel })
  }
  function slotFor(moduleName) {
    for (var i = 0; i < slots.length; i++) if (slots[i] && slots[i].moduleName === moduleName) return slots[i]
    return null
  }
  function slotOf(item) {
    for (var i = 0; i < slots.length; i++) if (slots[i] && slots[i].item === item) return slots[i]
    return null
  }

  function switchPanelFrom(owner, direction) {
    var list = panelSlots()
    if (list.length < 2) return false
    var current = slotOf(owner)
    var index = list.indexOf(current)
    if (index === -1) return false
    var next = list[(index + (direction < 0 ? -1 : 1) + list.length) % list.length]
    next.item.open()
    return true
  }

  function moduleWidgets(id) { return root.moduleWidgets(id) }
}
