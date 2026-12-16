import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Notifications for the notification corner. While it is active, Omarchy's
// own Do Not Disturb is held on, so its toasts stay away and each new
// notification goes straight to Omarchy's history marked "silenced". The hub
// watches that history and hands every new one to the corner, which slides
// it out of the frame's top-right corner. The user's own Do Not Disturb lives here
// (userDnd): with it on, nothing slides out of the corner either.
//
// There is still one notification server, Omarchy's. The hold is written to
// ~/.local/state/hypershell/notifications.json, so a shell restart in the
// middle, or switching to a theme without the island, gives Omarchy back the
// user's own setting.
//
// Omarchy's own action toasts (app "omarchy-action", such as "Process
// crashed") and critical `notify-send` alerts get through Do Not Disturb.
// While the hub holds it, each one Omarchy puts on screen (live.json lists
// them) is dismissed again at once through Omarchy's own IPC
// (`omarchy-shell notifications dismiss <summary>`; plugins get no handle on
// a single toast), and the hub takes it from the history like the rest, so it
// slides out of the corner.
// A sticky one (a progress toast) is left to Omarchy. A click on such a row
// in the corner runs its --exec command, as a click on Omarchy's toast does.
//
// Limit: under Do Not Disturb Omarchy keeps no record of transient
// notifications or bare non-critical `notify-send` ones, so those are not
// shown at all while the hub is active.
Item {
  id: hub

  property var shell: null
  property bool active: false

  readonly property string storeDir: Commons.Color.stateHome + "/omarchy/notifications"
  readonly property string ownPath: Commons.Color.stateHome + "/hypershell/notifications.json"
  readonly property string oldCornerPath: Commons.Color.stateHome + "/hypershell/notification-corner.json"

  readonly property var service: shell && typeof shell.firstPartyServiceFor === "function"
    ? shell.firstPartyServiceFor("omarchy.notifications") : null
  readonly property bool serviceDnd: !!service && service.doNotDisturb === true

  // ------------------------------------------------------------ the hold
  property bool held: false
  property bool userDnd: false
  readonly property bool doNotDisturb: held ? userDnd : serviceDnd

  function setServiceDnd(value) {
    if (service && typeof service.setDoNotDisturb === "function") service.setDoNotDisturb(value)
  }
  function hold() {
    if (held || !service) return
    userDnd = serviceDnd
    held = true
    seenTs = Date.now() / 1000
    saveOwn()
    setServiceDnd(true)
  }
  function release() {
    if (!held) return
    held = false
    saveOwn()
    setServiceDnd(userDnd)
    current = null
    queue = []
  }
  function toggleDnd() {
    if (held) {
      userDnd = !userDnd
      saveOwn()
      if (userDnd) { current = null; queue = [] }
      return
    }
    setServiceDnd(!serviceDnd)
  }

  function sync() {
    if (active && service) hold()
    else release()
  }
  onActiveChanged: sync()
  onServiceChanged: { liftStaleHold(); sync() }
  // Turned off from Omarchy itself (its menu or `omarchy-shell`) while held:
  // take it back on, and count that as the user wanting notifications.
  onServiceDndChanged: if (held && !serviceDnd) { userDnd = false; saveOwn(); setServiceDnd(true) }
  Component.onCompleted: { liftStaleHold(); sync() }
  Component.onDestruction: release()

  // A hold left by a shell that stopped in the middle (or by the old
  // notification corner) is lifted before anything else.
  function liftStaleHold() {
    if (!service || held) return
    var stale = own.held === true ? own : oldCorner.dndHeld === true ? { userDnd: oldCorner.userDnd } : null
    if (!stale) return
    setServiceDnd(stale.userDnd === true)
    saveOwn()
    if (oldCorner.dndHeld === true) oldCornerFile.setText(JSON.stringify({ dndHeld: false }))
  }

  FileView { id: ownFile; path: hub.ownPath; printErrors: false; atomicWrites: true; blockLoading: true }
  FileView { id: oldCornerFile; path: hub.oldCornerPath; printErrors: false; blockLoading: true }
  readonly property var own: parseObject(ownFile.text())
  readonly property var oldCorner: parseObject(oldCornerFile.text())
  function parseObject(text) {
    try {
      var value = JSON.parse(String(text || "{}"))
      return value && typeof value === "object" && !Array.isArray(value) ? value : {}
    } catch (e) { return {} }
  }
  function saveOwn() {
    ownFile.setText(JSON.stringify({ held: hub.held, userDnd: hub.userDnd, clearedAt: hub.clearedAt,
      hidden: hub.hiddenKeys.slice(-200) }))
  }

  // ------------------------------------------------------------ arrivals
  property real seenTs: 0
  property var current: null
  property var queue: []
  signal arrived()

  FileView {
    id: historyFile
    path: hub.storeDir + "/history.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onTextChanged: hub.collect()
  }
  FileView {
    id: liveFile
    path: hub.storeDir + "/live.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onTextChanged: hub.takeOver()
  }

  // Toasts that got past the hold come to the corner instead.
  property var takenKeys: []
  function takeOver() {
    if (!held || userDnd) return
    var rows = parseRows(liveFile.text())
    for (var i = 0; i < rows.length; i++) {
      var row = rows[i]
      if (!validRow(row) || row.sticky === true || row.closed_reason) continue
      var app = String(row.app || "")
      if (app !== "omarchy-action" && !(app === "notify-send" && Number(row.urgency) === 2)) continue
      var key = String(row.key)
      if (takenKeys.indexOf(key) !== -1) continue
      takenKeys = takenKeys.concat([key]).slice(-50)
      var summary = String(row.summary || "").slice(0, 200)
      if (summary !== "") Quickshell.execDetached(["omarchy-shell", "notifications", "dismiss", summary])
    }
  }

  // The command an Omarchy action toast runs when clicked (its --exec), held
  // to the rules Omarchy's own Security.parseExecArgv applies: a JSON array
  // of at most 32 strings, no NUL, not starting with a dash.
  function actionOf(row) {
    if (!row || String(row.app || "") !== "omarchy-action") return null
    var argv
    try { argv = JSON.parse(String(row.execArgv || "")) } catch (e) { return null }
    if (!Array.isArray(argv) || argv.length === 0 || argv.length > 32) return null
    for (var i = 0; i < argv.length; i++)
      if (typeof argv[i] !== "string" || argv[i].length > 4096 || argv[i].indexOf("\u0000") >= 0) return null
    return argv[0] && argv[0].charAt(0) !== "-" ? argv : null
  }
  function runAction(row) {
    var argv = actionOf(row)
    if (!argv) return false
    Quickshell.execDetached(argv)
    hide(String(row.key))
    return true
  }

  function parseRows(text) {
    try {
      var value = JSON.parse(String(text || "[]"))
      return Array.isArray(value) ? value : []
    } catch (e) { return [] }
  }
  function validRow(row) {
    return !!row && typeof row === "object" && /^[A-Za-z0-9_-]{1,120}$/.test(String(row.key || ""))
      && Number(row.ts) > 0
  }

  function collect() {
    if (!held) return
    var rows = parseRows(historyFile.text())
    var fresh = []
    var newest = seenTs
    for (var i = 0; i < rows.length; i++) {
      var row = rows[i]
      var taken = takenKeys.indexOf(String(row.key)) !== -1
      if (!validRow(row) || (row.closed_reason !== "silenced" && !taken) || Number(row.ts) <= seenTs) continue
      fresh.push(row)
      newest = Math.max(newest, Number(row.ts))
    }
    seenTs = newest
    if (fresh.length === 0 || userDnd) return
    fresh.sort(function(a, b) { return Number(a.ts) - Number(b.ts) })
    queue = queue.concat(fresh).slice(-10)
    if (!current) next()
  }
  function next() {
    if (queue.length === 0) { current = null; return }
    current = queue[0]
    queue = queue.slice(1)
    arrived()
  }
  function dismissCurrent() { next() }
  function dismissAll() { current = null; queue = [] }

  // How long a card stays: what the app asked for, 6 s when it did not say,
  // never under 2 s or over 30 s.
  function durationOf(row) {
    // Critical ones stay out longer; they stay in the list until dismissed.
    if (row && Number(row.urgency) === 2) return 15000
    var asked = row ? Number(row.expireTimeout) : -1
    return asked > 0 ? Math.max(2000, Math.min(30000, asked)) : 6000
  }

  // ------------------------------------------------------------ the list
  property real clearedAt: Number(own.clearedAt) || 0
  property var hiddenKeys: Array.isArray(own.hidden) ? own.hidden.slice(0) : []
  function hide(key) {
    if (hiddenKeys.indexOf(key) !== -1) return
    hiddenKeys = hiddenKeys.concat([key])
    saveOwn()
  }
  readonly property var rows: {
    var seen = {}
    var out = []
    var all = parseRows(liveFile.text()).concat(parseRows(historyFile.text()))
    for (var i = 0; i < all.length; i++) {
      var row = all[i]
      if (!validRow(row) || seen[row.key]) continue
      seen[row.key] = true
      if (Number(row.ts) <= clearedAt || hiddenKeys.indexOf(row.key) !== -1) continue
      out.push(row)
    }
    out.sort(function(a, b) { return Number(b.ts) - Number(a.ts) })
    return out.slice(0, 50)
  }
  function clearAll() {
    clearedAt = Date.now() / 1000
    hiddenKeys = []
    saveOwn()
    current = null
    queue = []
  }
  function refresh() { historyFile.reload(); liveFile.reload() }

  function plain(text) {
    return String(text || "").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
      .replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim().slice(0, 600)
  }
  function timeOf(ts) { return Qt.formatTime(new Date(Number(ts) * 1000), "HH:mm") }
  function iconOf(row) {
    var name = row ? String(row.appIcon || "") : ""
    if (name === "") return ""
    if (name.indexOf("/") === 0) return "file://" + name
    if (name.indexOf("file://") === 0) return name
    return Quickshell.iconPath(name, true)
  }
}
