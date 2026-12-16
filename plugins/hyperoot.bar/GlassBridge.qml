import QtQuick
import "GlassBridge.js" as Bridge

// Lets another plugin hand an outline (SVG path data, screen coordinates) to
// the bar's glass ring, so its surface is painted and blurred as part of the
// ring. A plugin loads this file with a Loader by its path beside the bar
// plugin; if the bar is not installed the Loader simply stays empty.
QtObject {
  function publish(key, screenName, path) { return Bridge.publish(key, screenName, path) }
}
