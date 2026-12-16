.pragma library

// Reads Omarchy's menu definition, the documented JSONC files
// ($OMARCHY_PATH/default/omarchy/omarchy-menu.jsonc and the user's
// ~/.config/omarchy/extensions/omarchy-menu.jsonc), into a tree. Ids are
// object keys and a dotted id names its parent; a user entry with an existing
// id overrides that entry's fields.

// Drop // comments that are not inside a string, and trailing commas.
function stripJsonc(raw) {
  var text = String(raw || "")
  var out = ""
  var inString = false
  for (var i = 0; i < text.length; i++) {
    var c = text[i]
    if (inString) {
      out += c
      if (c === "\\" && i + 1 < text.length) { out += text[++i]; continue }
      if (c === "\"") inString = false
      continue
    }
    if (c === "\"") { inString = true; out += c; continue }
    if (c === "/" && text[i + 1] === "/") {
      while (i < text.length && text[i] !== "\n") i++
      out += "\n"
      continue
    }
    out += c
  }
  return out.replace(/,(\s*[}\]])/g, "$1")
}

function parse(raw) {
  try {
    var value = JSON.parse(stripJsonc(raw))
    return value && typeof value === "object" && !Array.isArray(value) ? value : null
  } catch (e) {
    return null
  }
}

var ID = /^[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)*$/

// Merged entries by id, in definition order.
function merge(defaults, user) {
  var entries = {}
  var order = []
  var sources = [defaults || {}, user || {}]
  for (var s = 0; s < sources.length; s++) {
    for (var id in sources[s]) {
      var row = sources[s][id]
      if (!ID.test(id) || !row || typeof row !== "object") continue
      if (!entries[id]) { entries[id] = {}; order.push(id) }
      for (var key in row) entries[id][key] = row[key]
    }
  }
  return { entries: entries, order: order }
}

function parentOf(id) {
  var at = id.lastIndexOf(".")
  return at === -1 ? "" : id.slice(0, at)
}

// Children of every id ("" is the root), in definition order.
function children(model) {
  var out = { "": [] }
  for (var i = 0; i < model.order.length; i++) {
    var id = model.order[i]
    var parent = parentOf(id)
    if (parent !== "" && !model.entries[parent]) continue
    if (!out[parent]) out[parent] = []
    out[parent].push(id)
  }
  return out
}

// One bash script that answers every `when`, `checked` and `disabled` guard
// as "<id> <w|c|d> <0|1>" lines, in a few parallel groups. The guards are
// shell conditions by definition, and are run as Omarchy's menu runs them.
function guardScript(model) {
  var lines = []
  for (var i = 0; i < model.order.length; i++) {
    var id = model.order[i]
    var row = model.entries[id]
    var kinds = [["w", row.when], ["c", row.checked], ["d", row.disabled]]
    for (var k = 0; k < kinds.length; k++) {
      var expr = kinds[k][1]
      if (typeof expr !== "string" || expr.trim() === "") continue
      lines.push("if ( " + expr + " ) >/dev/null 2>&1 </dev/null; then echo '" + id + " " + kinds[k][0]
        + " 1'; else echo '" + id + " " + kinds[k][0] + " 0'; fi\n")
    }
  }
  if (lines.length === 0) return ""
  var groups = 8
  var script = ""
  for (var g = 0; g < groups; g++) {
    var body = ""
    for (var j = g; j < lines.length; j += groups) body += lines[j]
    if (body) script += "{\n" + body + "} &\n"
  }
  return script + "wait\n"
}

function readGuards(text) {
  var out = { w: {}, c: {}, d: {} }
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var m = /^(\S+) ([wcd]) ([01])$/.exec(lines[i])
    if (m) out[m[2]][m[1]] = m[3] === "1"
  }
  return out
}

// Rows matching a query across the whole tree, best first: label, then
// aliases, then description.
function search(model, query, visible) {
  var q = String(query || "").trim().toLowerCase()
  if (!q) return []
  var scored = []
  for (var i = 0; i < model.order.length; i++) {
    var id = model.order[i]
    if (!visible(id)) continue
    var row = model.entries[id]
    var label = String(row.label || "").toLowerCase()
    var aliases = Array.isArray(row.aliases) ? row.aliases.join(" ").toLowerCase() : ""
    var description = String(row.description || "").toLowerCase()
    var score = -1
    // An exact alias names the row people mean ("theme"), so it ranks first.
    if (Array.isArray(row.aliases) && row.aliases.indexOf(q) !== -1) score = 110
    else if (label === q) score = 100
    else if (label.indexOf(q) === 0) score = 80
    else if (label.indexOf(q) !== -1) score = 60
    else if (aliases.indexOf(q) !== -1) score = 40
    else if (description.indexOf(q) !== -1) score = 20
    if (score < 0) continue
    if (row.important === true) score += 5
    scored.push({ id: id, score: score, depth: id.split(".").length })
  }
  scored.sort(function(a, b) { return b.score - a.score || a.depth - b.depth })
  return scored.slice(0, 60).map(function(r) { return r.id })
}

if (typeof module !== "undefined") {
  module.exports = { stripJsonc: stripJsonc, parse: parse, merge: merge, parentOf: parentOf,
    children: children, guardScript: guardScript, readGuards: readGuards, search: search }
}
