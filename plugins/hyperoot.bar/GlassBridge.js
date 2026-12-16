.pragma library
// Shared by every plugin that imports this file by the same URL: the bar's
// notch windows register here, and another plugin (the menu) hands them the
// outline of a surface that should join the glass ring. See GlassBridge.qml.
var sinks = []

function register(sink) { if (sinks.indexOf(sink) === -1) sinks.push(sink) }
function unregister(sink) { var i = sinks.indexOf(sink); if (i !== -1) sinks.splice(i, 1) }

// Gives every sink on the named screen the path under key; returns whether a
// sink with the glass ring on took it, so the caller can skip its own fill.
function publish(key, screenName, path) {
  var taken = false
  for (var i = sinks.length - 1; i >= 0; i--) {
    var sink = sinks[i]
    try {
      if (screenName && sink.screenName && sink.screenName !== screenName) continue
      sink.setPath(key, path)
      if (sink.ringOn) taken = true
    } catch (e) {
      sinks.splice(i, 1)
    }
  }
  return taken
}
