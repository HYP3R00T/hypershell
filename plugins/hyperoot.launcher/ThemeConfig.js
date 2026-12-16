.pragma library

// Reads the small subset of TOML that a theme's hypershell.toml uses:
// [section] headers and `key = value` lines whose value is a number, a
// boolean, or a quoted string. Anything else is ignored, so a malformed line
// never stops the rest of the file from applying.
function parse(text) {
  var out = {}
  var section = out
  var lines = String(text || "").split(/\r?\n/)
  if (lines.length > 2000) lines = lines.slice(0, 2000)
  for (var i = 0; i < lines.length; i++) {
    var line = stripComment(lines[i]).trim()
    if (line === "") continue
    var header = /^\[([A-Za-z0-9_-]{1,64})\]$/.exec(line)
    if (header) {
      section = out[header[1]] = out[header[1]] || {}
      continue
    }
    var pair = /^([A-Za-z0-9_-]{1,64})\s*=\s*(.+)$/.exec(line)
    if (!pair) continue
    var value = parseValue(pair[2].trim())
    if (value !== undefined) section[pair[1]] = value
  }
  return out
}

function stripComment(line) {
  var quoted = false
  for (var i = 0; i < line.length; i++) {
    var c = line[i]
    if (c === "\"" && line[i - 1] !== "\\") quoted = !quoted
    else if (c === "#" && !quoted) return line.slice(0, i)
  }
  return line
}

function parseValue(raw) {
  if (raw === "true") return true
  if (raw === "false") return false
  if (/^-?\d+(\.\d+)?$/.test(raw)) return Number(raw)
  var str = /^"([^"\\]{0,256})"$/.exec(raw)
  if (str) return str[1]
  return undefined
}

function section(config, name) {
  var value = config && config[name]
  return value && typeof value === "object" ? value : null
}

function number(sectionObj, key, fallback, min, max) {
  var n = sectionObj ? Number(sectionObj[key]) : NaN
  if (!isFinite(n)) return fallback
  return Math.max(min, Math.min(max, n))
}

// A section is on only when the file has it and does not turn it off.
function enabled(sectionObj) {
  return !!sectionObj && sectionObj.enabled !== false
}

if (typeof module !== "undefined") {
  module.exports = { parse: parse, section: section, number: number, enabled: enabled }
}
